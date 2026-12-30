#!/usr/bin/env python3
"""Builds the Windows 7 skin into dist/. Usage: ./build.py [PART...]
Frames, taskbar and controls are drawn here as vectors, so that they are sharp on any screen. Icons, pointers, sounds,
wallpapers, fonts and the Start button come from assets/, which tools/extract.py takes from a Windows 7 disk."""
import json, os, shutil, sys
from concurrent.futures import ProcessPoolExecutor
ROOT = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [ROOT + "/tools", ROOT]
from vector import Svg, across, color, fill, fit, glow, light, measured, ring, shape, streaks
ID, NAME, LNF, OUT, A = "KoroSeven", "Windows 7", "org.koroui.seven.desktop", ROOT + "/dist", ROOT + "/assets/"
NONE = []


def mk(p):
    p = OUT + "/" + p
    os.makedirs(p, exist_ok=True)
    return p


def wr(p, s):
    os.makedirs(os.path.dirname(OUT + "/" + p), exist_ok=True)
    with open(OUT + "/" + p, "w") as f:
        f.write(s)


def meta(i, desc, category="", **k):
    return json.dumps({"KPlugin": {"Authors": [{"Name": "Jose"}], "Category": category, "Description": desc, "EnabledByDefault": True, "Id": i, "License": "GPL-2.0+", "Name": NAME, "Version": "1.0"}, **k}, indent=2)


def mix(a, b, t):
    a, b = ([int(c[i:i + 2], 16) for i in (1, 3, 5)] for c in (a, b))
    return "#%02x%02x%02x" % tuple(round(p + (q - p) * t) for p, q in zip(a, b))


def glass():
    """The glass color set on the Windows 7 disk; Windows' own "Sky" without it"""
    try:
        return "#%06x" % (json.load(open(A + "theme/glass.json"))["ColorizationColor"] & 0xffffff)
    except (OSError, KeyError):
        return "#74b8fc"


# The glass of window frames and of the rows below them, the way Windows mixed it: 41 % of its color over 10 % of white
CLEAR_GLASS, IDLE_GLASS, FULL_GLASS = .47, .36, .12      # opacity: in front, behind, and what a maximized window adds
def pane():
    return mix(glass(), "#ffffff", .126)


# ---- Shapes used in several places
def button(state):
    """Push button, 13x23 originally"""
    edge = {0: "#707070", 1: "#3c7fb1", 2: "#2c628b", 3: "#adb2b5", 4: "#3c7fb1"}[state]
    light = {0: "#fcfcfc", 1: "#fafdfe", 2: "#9eb0ba/0.9", 3: "#fcfcfc", 4: "#48d8fb"}[state]
    body = {2: [(1, "#cfe3ee"), (3, "#e5f4fc"), (11, "#c4e5f6"), (11, "#98d1ef"), (21, "#68b3db")], 3: "#f4f4f4"}.get(state) or [(1, "#f2f2f2"), (10.5, "#ebebeb"), (10.5, "#dddddd"), (20, "#cfcfcf")] if state in (0, 4, 2, 3) else [(1, "#eaf6fd"), (10.5, "#d9f0fc"), (10.5, "#bee6fd"), (20, "#a7d9f5")]
    return [fill(body, 1, 2), ring(light, 1, 2), ring(edge, 0, 3)]


def soft(state):
    """Light blue selection used in lists and in Explorer: hover, selected, selected without focus, selected and hover"""
    edge, inner, a, b = {"hover": ("#b8d6fb", "#fcfdff/0.9", "#fafbfd", "#ebf3fd"), "selected": ("#7da2ce", "#ebf4fd/0.95", "#dcebfc", "#c1dbfc"), "idle": ("#d9d9d9", "#fafafb/0.95", "#f8f8f8", "#e5e5e5"),
                         "both": ("#6f98c9", "#e6f1fd/0.95", "#d2e6fc", "#aed2fc"), "menu": ("#aecff7", "#fcfcff/0.8", "#eef4fc", "#dfebfb"), "off": ("#dadada", "#f3f3f3", "#f3f3f3", "#e6e6e6")}[state]
    return [fill([(1, a), (23, b)], 1, 2), ring(inner, 1, 2), ring(edge, 0, 3)]


def thumb(state, side):
    """Scroll bar handle; the gloss runs along the bar"""
    edge, light = (("#979797", "#ffffff/0.85"), ("#3c7fb1", "#fbfdfe"), ("#18598a", "#e9f7fd/0.8"))[state]
    body = (((1, "#f3f3f3"), (7, "#e9e9eb"), (7, "#d9dadc"), (14, "#c0c0c4")), ((1, "#e3f4fc"), (7, "#d6eefb"), (7, "#a9dbf6"), (14, "#9ccae3")), ((1, "#ceedfa"), (7, "#b5e4f7"), (7, "#6fcaf0"), (14, "#66badd")))[state]
    return [fill(across(*body) if side else list(body), 1, 1), ring(light, 1, 1), ring(edge, 0, 2)]


def field(state):
    top, side = (("#abadb3", "#dbdfe6"), ("#5794bf", "#b7d5ea"), ("#3d7bad", "#a4c9e3"), ("#afafaf", "#afafaf"))[state]
    return [fill("#ffffff" if state < 3 else "#f4f4f4", 1, 1), ring([(0, top), (1, top), (2, side), (24, side)], 0, 1.5)]


def flat(state):
    """Tool bar buttons on Explorer's command bar"""
    edge = "#355988/0.45"
    if state == 1:
        return [fill([(1, "#fdfefe/0.9"), (11, "#fbfcfe/0.8"), (11, "#e6eef8/0.75"), (24, "#eaf1fa/0.9")], 1, 2), ring("#ffffff/0.85", 1, 2), ring(edge, 0, 3)]
    return [fill([(1, "#355888/0.22"), (5, "#395e84/0.12"), (12, "#395e84/0.08"), (24, "#395e84/0.06")], 1, 2), ring("#355988/0.16", 1, 2), ring(edge, 0, 3)]


def task(state, w=60, h=40):
    """Taskbar button. The bright curve across it is part of the middle piece"""
    lit = {"rest": (.30, .18, .08, .55), "hover": (.50, .32, .16, .80), "front": (.66, .44, .26, .85), "press": (.20, .12, .10, .45)}.get(state)
    if state == "alert":
        return [fill([(0, "#ffeb99/0.75"), (18, "#ffd070/0.75"), (18, "#f59a35/0.78"), (h, "#f7b24a/0.8")], 1, 2), ring("#ffeba3/0.9", 1, 2), ring("#000000/0.4", 0, 3)]
    a, b, c, line = lit
    curve = "M1 1H%d V%d C%d %d %d %d 1 %d Z" % (w - 1, h * .18, w * .62, h * .22, w * .25, h * .42, h * .66)
    out = [fill([(1, "#ffffff/%.2f" % b), (h * .5, "#ffffff/%.2f" % c), (h - 1, "#ffffff/%.2f" % (c + .08))], 1, 2), shape(curve, [(0, "#ffffff/%.2f" % a), (h * .66, "#ffffff/%.2f" % (a * .28))])]
    if state == "hover":
        out.append(shape("M1 %d H%d V%d H1 Z" % (h * .45, w - 1, h - 1), [(h * .45, "#bfe6ff/0"), (h - 1, "#bfe6ff/0.55")]))
    return out + [ring([(1, "#ffffff/%.2f" % line), (h, "#ffffff/%.2f" % (line * .62))], 1, 2), ring([(0, "#000000/0.72"), (h * .4, "#000000/0.62"), (h, "#000000/0.42")], 0, 3)]


# ---- Window frame
SIDE, TITLE, PAD, R = 8, 30, 16, 7            # border, title bar, room for the shadow, corners
def aurorae():
    d, s = mk("aurorae/themes/" + ID), Svg()
    tint = glass()
    for state, a, dark, white, sh in (("", CLEAR_GLASS, "#0a182c/0.82", .62, .62), ("-inactive", IDLE_GLASS, "#0a182c/0.48", .50, .34)):
        cl, ct, cb = PAD + SIDE + 34, PAD + TITLE + 20, PAD + SIDE + 34
        cr = PAD + SIDE + 2      # narrow: the streaks cannot run on into this corner, because windows differ in width
        # The edges are tiles, as long as the streaks need to start again; so nothing else may change along them
        w, h = cl + cr + light()["width"], ct + cb + round(light()["width"] / light()["lean"])
        q, hole = (PAD,) * 4, (PAD + SIDE, PAD + TITLE, PAD + SIDE, PAD + SIDE)
        # The glass itself is an outline as thick as the frame
        body = lambda p: ("ring", p, q, (R,) * 4, (SIDE, TITLE, SIDE, SIDE))
        body_ = "%s/%.2f" % (pane(), a)
        layers = [glow(sh, 12,      # whole pixels, or the tiles leave a hairline across the title
                        (2, 6, 2, 0), q, R),
                  body(body_),
                  body(streaks(PAD, PAD)),
                  body(across((PAD, "#ffffff/%.2f" % (white * .62)), (PAD + 14, "#ffffff/%.2f" % (white * .42)), (cl, "#ffffff/0"))),
                  body([(PAD, "#ffffff/%.2f" % (white * .40)), (PAD + 11, "#ffffff/%.2f" % (white * .10)), (PAD + 15, "#ffffff/0.02"), (PAD + TITLE, "#ffffff/0")]),
                  ring("#ffffff/%.2f" % white, PAD + 1, R - 1), ring(dark, PAD, R),
                  # No line under the title: the glass runs on into the address row of Explorer and the Control Panel
                  ring("#ffffff/0.55", (hole[0] - 2, hole[1], hole[2] - 2, hole[3] - 2), (0, 0, 1.5, 1.5), (1, 0, 1, 1)), ring("#14283f/0.66" if not state else "#14283f/0.40", (hole[0] - 1, hole[1], hole[2] - 1, hole[3] - 1), (0, 0, .5, .5), (1, 0, 1, 1))]
        s.nine("decoration" + state, w, h, (cl, ct, cr, cb), layers, mid="-center")
        s.one("decoration-maximized%s-center" % state, light()["width"], 64, [fill("%s/%.2f" % (pane(), a + FULL_GLASS)), fill(streaks()), fill([(0, "#ffffff/0.22"), (11, "#ffffff/0.06"), (15, "#ffffff/0")])])
        s.hint("decoration-maximized%s-hint-tile-center" % state, 4, 4)
    s.nine("mask", 48, 48, 12, [fill("#000000", 0, R)], mid="-center")
    s.save(d + "/decoration.svg")

    # For the programs whose first row is glass, too: Explorer, the Control Panel and Kororythm. `side` and `title` are what the
    # frame takes at the left and at the top, where the streaks start
    wr("aurorae/themes/%s/glass.json" % ID, json.dumps(dict(color=pane(), active=CLEAR_GLASS, inactive=IDLE_GLASS, maximized=FULL_GLASS, side=SIDE, title=TITLE, titleMaximized=TITLE - 2, streaks={k: light()[k] for k in ("width", "lean", "rows")})))
    H, INK = 19, "#4a4d5c"
    def sign(kind, w):
        """Symbol of a window button: white with a dark rim"""
        x, y = w / 2, 9.
        box = lambda x0, y0, x1, y1: "M%g %gH%gV%gH%gZ" % (x0, y0, x1, y1, x0)
        if kind == "minimize":
            return [box(x - 6, y + .5, x + 6, y + 5)], [box(x - 5, y + 1.5, x + 5, y + 4)]
        if kind == "maximize":
            return [box(x - 6, y - 5, x + 6, y + 5) + box(x - 2, y - 1, x - 2 + 4, y + 1)], [box(x - 5, y - 4, x + 5, y + 4) + box(x - 3, y - 2, x + 3, y + 2)]
        if kind == "restore":
            return [box(x - 3, y - 6, x + 7, y + 2) , box(x - 7, y - 3, x + 3, y + 5)], [box(x - 2, y - 5, x + 6, y + 1) + box(x, y - 3, x + 4, y - 1), box(x - 6, y - 2, x + 2, y + 4) + box(x - 4, y, x, y + 2)]
        def cross(g):       # g widens the strokes
            a, b, c = 5.6 + g * .55, 2.05 + g * .72, 4. + g
            k = c * .62
            return "M%g %gL%g %gL%g %gL%g %gL%g %gL%g %gL%g %gL%g %gL%g %gL%g %gL%g %gL%g %gZ" % (x - a, y - c, x - a + 2 * b, y - c, x, y - b * .75, x + a - 2 * b, y - c, x + a, y - c, x + b * .9, y, x + a, y + c, x + a - 2 * b, y + c, x, y + b * .75, x - a + 2 * b, y + c, x - a, y + c, x - b * .9, y)
        return [cross(1)], [cross(0)]
    for kind, part, bw in (("close", "close", 47), ("minimize", "min", 28), ("maximize", "max", 26), ("restore", "max", 26)):
        b = Svg()
        first, last = kind == "minimize", kind == "close"
        rad = (0, 0, 4 if last else 0, 4 if first else 0)
        for state, m, i in (("active", part, 0), ("hover", part, 1), ("pressed", part, 2), ("deactivated", part, 3), ("inactive", part + "-inactive", 0), ("hover-inactive", part + "-inactive", 1), ("pressed-inactive", part + "-inactive", 2)):
            hot = i in (1, 2)
            idle = state == "inactive"
            body = "#ffffff/0.12" if idle else fit(measured("frame/" + m, i, 2, 18), 1, H - 1)
            edge = {"close": {0: "#5d1408/0.9", 1: "#2c0701", 2: "#1a0901"}, "min": {0: "#101014/0.62", 1: "#012a48", 2: "#021323"}}["close" if last else "min"].get(i % 3, "#000000/0.6")
            edge = "#1a2a40/0.42" if idle else edge
            r1 = tuple(max(0, v - 1) for v in rad)
            layers = [fill(body, (1, 0, 1 if last else 0, 1), r1)]
            if hot and not last:
                layers.append(shape("M1 9.5H%gV%gH1Z" % (bw, H - 1), [(9.5, "#2dd8e5/0"), (H - 1, "#5ff2fb/%.2f" % (.55 if i == 1 else .3))]))
            if hot and last:
                layers.append(shape("M1 9.5H%gV%gH1Z" % (bw - 1, H - 1), [(9.5, "#ffb050/0"), (H - 1, "#ffc060/%.2f" % (.60 if i == 1 else .3))]))
            layers += [ring("#ffffff/%.2f" % (.30 if idle else .42 if i != 2 else .2), (1, 0, 1 if last else 0, 1), r1, (1, 0, 1, 1)), ring(edge, 0, rad, (1, 0, 1 if last else 0, 1))]
            rim, white = sign(kind, bw)
            for q in range(len(rim)):
                layers += [("shape", rim[q], "%s/%s" % (INK, "0.9" if not idle else "0.6")), ("shape", white[q], [(4, "#ffffff"), (14, "#e4e6ea" if not idle else "#ffffff/0.9")])]
            # The frame engine gives the program's icon the height of these buttons and puts it in their middle. So they are as
            # high as the title, empty below what is drawn, and the icon is in the middle of the title bar
            layers = [(v[0], v[1], (*v[2][:3], v[2][3] + TITLE - 2 - H), *v[3:]) if v[0] in ("fill", "ring") else v for v in layers]
            b.one(state + "-center", bw, TITLE - 2, layers)
        b.save("%s/%s.svg" % (d, kind))
    # Holes in the symbols need the even-odd rule
    for kind in ("maximize", "restore"):
        p = "%s/%s.svg" % (d, kind)
        t = open(p).read().replace('<path transform=', '<path fill-rule="evenodd" transform=')
        open(p, "w").write(t)
    wr("aurorae/themes/%s/%src" % (ID, ID), """[General]
ActiveTextColor=0,0,0
InactiveTextColor=40,50,66
UseTextShadow=true
ActiveTextShadowColor=255,255,255,230
InactiveTextShadowColor=255,255,255,170
TextShadowOffsetX=0
TextShadowOffsetY=0
HaloActive=true
HaloInactive=true
TitleAlignment=Left
TitleVerticalAlignment=Center
LeftButtons=M
RightButtons=IAX
Shadow=true
Animation=120

[Layout]
BorderLeft=%d
BorderRight=%d
BorderBottom=%d
TitleEdgeTop=1
TitleEdgeBottom=1
TitleEdgeLeft=8
TitleEdgeRight=6
TitleBorderLeft=6
TitleBorderRight=6
TitleHeight=28
ButtonWidth=18
ButtonWidthMinimize=28
ButtonWidthMaximizeRestore=26
ButtonWidthClose=47
ButtonHeight=%d
ButtonSpacing=0
ButtonMarginTop=0
ExplicitButtonSpacer=4
PaddingTop=%d
PaddingBottom=%d
PaddingLeft=%d
PaddingRight=%d
TitleEdgeTopMaximized=0
TitleEdgeBottomMaximized=0
TitleEdgeLeftMaximized=4
TitleEdgeRightMaximized=2
""" % (SIDE, SIDE, SIDE, TITLE - 2, PAD, PAD, PAD, PAD))
    m = json.loads(meta(ID, "Glass window frames", "Plasma 6 Window Decorations", KPackageStructure="aurorae"))
    m["KPlugin"]["ServiceTypes"] = ["aurorae"]
    wr("aurorae/themes/%s/metadata.json" % ID, json.dumps(m, indent=2))
    wr("aurorae/themes/%s/metadata.desktop" % ID, "[Desktop Entry]\nName=%s\nX-KDE-PluginInfo-Name=%s\nX-KDE-PluginInfo-Version=1.0\nX-KDE-PluginInfo-License=GPL\nX-KDE-PluginInfo-EnabledByDefault=true\n" % (NAME, ID))


# ---- Taskbar, flyouts and what is in them
def plasma():
    base = "plasma/desktoptheme/" + ID
    d, w = mk(base + "/dialogs"), mk(base + "/widgets") + "/"
    tint = glass()
    def shade(s, r, reach=12, alpha=.5, c=14):
        n = 48 + 2 * reach
        s.nine("shadow", n, n, reach + c, [glow(alpha, reach * .8, (1, 4, 1, 0), reach, r)], mid="-center")
        s.margins("shadow-", *(reach,) * 4)
        s.margins("shadow-", *(reach,) * 4, kind="inset")
    # Flyouts such as the clock and the volume: white, in a glass rim
    s, g = Svg(), 7
    s.nine("", 64, 64, 12, [ring("%s/0.62" % mix(tint, "#ffffff", .5), 0, 6, g), ring("#ffffff/0.6", 1, 5), ring("#0a182c/0.78", 0, 6), ring("#14283f/0.55", g - 1, 1.5), fill("#ffffff", g, 1)], mid="center")
    s.nine("mask", 48, 48, 12, [fill("#000000", 0, 6)], mid="-center")
    s.margins("", 9, 9, 9, 9)
    shade(s, 6)
    s.save(d + "/background.svg")
    s = Svg()     # glass with more white, because small texts stand on it (the window previews of the taskbar)
    s.nine("", 40, 40, 6, [fill([(0, mix(tint, "#ffffff", .82) + "/0.86"), (40, mix(tint, "#ffffff", .62) + "/0.86")], 0, 5), ring("#ffffff/0.75", 1, 4), ring("#1c3350/0.85", 0, 5)], mid="center")
    s.nine("mask", 24, 24, 6, [fill("#000000", 0, 5)], mid="-center")
    s.nine("shadow", 48, 48, 18, [glow(.35, 7, (1, 3, 1, 0), 10, 5)], mid="-center")
    s.margins("", 8, 6, 8, 6); s.margins("shadow-", *(8,) * 4); s.margins("shadow-", *(8,) * 4, kind="inset")
    s.save(w + "tooltip.svg")
    # The taskbar
    s = Svg()
    even = mix(tint, "#3c2a3c", .68)     # measured on real taskbars: about 40 % of a dark, slightly warm grey
    for p, flip in (("", 0), ("north", 1)):
        # At the bottom of the screen the middle is a tile with the streaks, higher than any taskbar; the rest of it is cut off
        w0, h0 = (24, 40) if flip else (6 + light()["width"], 160)
        y = (lambda v: h0 - v) if flip else (lambda v: v)
        order = lambda *v: sorted(((y(a), c) for a, c in v), key=lambda q: q[0])
        line = lambda n, c: fill(c, (0, h0 - n - 1, 0, n) if flip else (0, n, 0, h0 - n - 1))
        layers = [fill(even + "/0.41"), fill(order((1, "#ffffff/0.10"), (8, "#ffffff/0.02"), (40, "#ffffff/0"))), line(0, "#0c1a2e/0.72"), line(1, "#ffffff/0.38")]
        if not flip:
            layers.append(shape("M3 3H%dV%dH3Z" % (w0 - 3, h0 - 3), streaks()))
        s.nine(p, w0, h0, (3, 3, 3, 3), layers, mid="center" if not p else "-center")
    s.hint("hint-tile-center", 4, 4)
    s.nine("mask", 24, 24, 4, [fill("#000000")], mid="-center")
    s.margins("", 0, 2, 0, 0)
    s.margins("north-", 0, 0, 0, 2)
    s.hint("hint-stretch-borders", 4, 4)
    s.save(w + "panel-background.svg")
    s = Svg()
    for p, st in (("normal", "rest"), ("hover", "hover"), ("focus", "front"), ("attention", "alert"), ("minimized", "rest"), ("launcher-hover", "hover")):
        s.nine(p, 60, 40, 4, task(st), mid="-center")
        s.margins(p + "-", 3, 2, 3, 2)
    s.nine("progress", 60, 40, 4, [fill([(1, "#a2efaf/0.7"), (18, "#5fdc7c/0.7"), (18, "#00d328/0.62"), (39, "#1ce233/0.7")], 1, 2)], mid="-center")
    s.margins("progress-", 3, 2, 3, 2)
    s.hint("hint-stretch-borders", 4, 4)
    s.save(w + "tasks.svg")
    s = Svg()
    for p in ("north", "south", "east", "west"):
        s.nine(p + "-active-tab", 60, 40, 4, task("hover"), mid="-center")
    s.hint("hint-stretch-borders", 4, 4)
    s.save(w + "tabbar.svg")
    s = Svg()
    for p, st in (("normal", 0), ("hover", 1), ("pressed", 2), ("focus", 4)):
        s.nine(p, 24, 22, 4, button(st), mid="-center")
        s.margins(p + "-", 7, 4, 7, 4)
    for p, st in (("toolbutton-hover", "hover"), ("toolbutton-pressed", "selected"), ("toolbutton-focus", "hover")):
        s.nine(p, 24, 24, 4, soft(st), mid="-center")
        s.margins(p + "-", 4, 4, 4, 4)
    s.save(w + "button.svg")
    s = Svg()
    for p, st in (("base", 0), ("hover", 1), ("focus", 2)):
        s.nine(p, 24, 24, 4, field(st), mid="-center")
        s.margins(p + "-", 4, 3, 4, 3)
    s.save(w + "lineedit.svg")
    for file, states in (("viewitem", (("normal", None), ("hover", "hover"), ("selected", "selected"), ("selected+hover", "both"))), ("listitem", (("normal", None), ("hover", "hover"), ("pressed", "selected"), ("section", None)))):
        s = Svg()
        for p, v in states:
            s.nine(p, 24, 24, 4, soft(v) if v else NONE, mid="-center")
            s.margins(p + "-", 4, 4, 4, 4)
        s.save(w + file + ".svg")
    s = Svg()
    for p, v in (("normal", None), ("hover", 1), ("pressed", 2)):
        s.nine(p, 24, 24, 4, flat(v) if v else NONE, mid="-center")
        s.margins(p + "-", 7, 3, 7, 3)
    s.save(w + "menubaritem.svg")
    s = Svg()
    for p, low in (("header", 1), ("footer", 0)):
        s.nine(p, 24, 24, 3, [fill("#f1f5fb"), fill("#ccd9ea", (0, 23, 0, 0) if low else (0, 0, 0, 23))], mid="-center")
    s.margins("", 4, 4, 4, 4)
    s.hint("hint-stretch-borders", 4, 4)
    s.save(w + "plasmoidheading.svg")
    s = Svg()
    for p, st in (("slider", 0), ("mouseover-slider", 1), ("sunken-slider", 2)):
        s.nine(p, 15, 24, 3, thumb(st, True), mid="-center")
    for p in ("background-vertical", "background-horizontal"):
        s.nine(p, 16, 16, 3, [fill("#eeeeee")], mid="-center")
    s.hint("hint-scrollbar-size", 13, 13)
    s.save(w + "scrollbar.svg")
    s = Svg()
    s.nine("groove", 12, 4, 1, [fill("#e7eaea"), ring("#b0b0b0", 0, .5)], mid="-center")
    s.nine("groove-highlight", 12, 4, 1, [fill([(0, "#78bef0"), (4, "#3c8cd7")]), ring("#3c7fb1", 0, .5)], mid="-center")
    for o in ("horizontal", "vertical"):
        for p, st in (("handle", 0), ("hover", 1), ("focus", 3)):
            s.one("%s-slider-%s" % (o, p), 11, 19, knob(st))
    s.hint("hint-handle-size", 11, 19)
    s.save(w + "slider.svg")
    s = Svg()
    s.nine("bar-inactive", 24, 14, 4, trough(), mid="-center")
    s.nine("bar-active", 24, 14, 4, green(1), mid="-center")
    s.hint("hint-bar-size", 14, 14)
    s.save(w + "bar_meter_horizontal.svg")
    wr(base + "/metadata.json", meta(ID, "Glass taskbar and flyouts", **{"X-Plasma-API": "5.0"}))
    wr(base + "/plasmarc", "[ContrastEffect]\nenabled=false\n\n[BlurBehindEffect]\nenabled=true\n\n[AdaptiveTransparency]\nenabled=false\n")
    wr(base + "/colors", COLORS)


def trough():
    return [fill([(1, "#f3f3f3"), (6, "#dedede"), (6, "#cacaca"), (13, "#d5d5d5")], 1, 2), ring("#ffffff/0.35", 1, 2), ring([(0, "#b2b2b2"), (14, "#8c8c8c")], 0, 3)]


def green(inset):
    return [fill([(1, "#cdffcd"), (3.5, "#c5fac9"), (6.8, "#9ceeac"), (6.8, "#00d328"), (11, "#10de2e"), (13, "#1ce233")], inset, 1.5)]


def knob(state):
    """Pointed slider handle"""
    edge, a, b, c = (("#707070", "#fcfcfc", "#f5f5f5", "#d6d6d6"), ("#3c7fb1", "#f9fdfe", "#eef9fe", "#c4dcec"), ("#2c628b", "#f8fcfe", "#daeef8", "#a9c5d6"), ("#3c7fb1", "#40f6fd", "#35e6fd", "#32c5eb"), ("#adb2b5", "#fcfcfc", "#f6f6f6", "#eaebec"))[state]
    outer = lambda i: "M%g %gH%gQ%g %g %g %gV%gL5.5 %gL%g %gV%gQ%g %g %g %gZ" % (1.5 + i, i, 9.5 - i, 11 - i, i, 11 - i, 1.5 + i, 13.2 - i * .4, 18.8 - i * 1.35, i, 13.2 - i * .4, 1.5 + i, i, i, 1.5 + i, i)
    inner = [(1, a), (9.5, b), (17, c)] if state != 3 else across((1, "#bde6fd"), (3, "#35e6fd"), (8, "#35e6fd"), (10, "#bde6fd"))
    return [shape(outer(0), edge), shape(outer(1), "#ffffff" if state != 3 else a), shape(outer(1.8), inner)]


# ---- Colors, from the theme's own table
SETS = {"Window": ("240,240,240", "247,250,255"), "View": ("255,255,255", "247,250,255"), "Button": ("240,240,240", "227,227,227"), "Tooltip": ("244,245,251", "228,229,240"),
        "Header": ("241,245,251", "229,236,245"), "Header][Inactive": ("241,245,251", "229,236,245"), "Complementary": ("44,72,110", "60,92,134"), "Selection": ("51,153,255", "90,170,250")}
def cset(n):
    b, a = SETS[n]
    dark = n == "Complementary"      # selected text stays black, as in Explorer
    v = dict(BackgroundNormal=b, BackgroundAlternate=a, DecorationFocus="60,127,177", DecorationHover="126,180,234", ForegroundNormal="255,255,255" if dark else "87,87,87" if n == "Tooltip" else "0,0,0",
             ForegroundInactive="205,216,230" if dark else "109,109,109", ForegroundActive="255,255,255" if dark else "0,51,153", ForegroundLink="180,215,255" if dark else "0,102,204",
             ForegroundVisited="215,195,255" if dark else "128,0,128", ForegroundNegative="255,160,150" if dark else "176,18,10", ForegroundNeutral="255,220,130" if dark else "148,88,0", ForegroundPositive="165,235,165" if dark else "0,110,18")
    return "[Colors:%s]\n" % n + "\n".join("%s=%s" % x for x in v.items()) + "\n"
COLORS = "[ColorEffects:Disabled]\nColor=120,120,120\nColorAmount=0\nColorEffect=0\nContrastAmount=0.5\nContrastEffect=1\nIntensityAmount=0.1\nIntensityEffect=2\n\n[ColorEffects:Inactive]\nChangeSelectionColor=true\nEnable=false\n\n" + "\n".join(map(cset, SETS)) + \
    "\n[General]\nColorScheme=%s\nName=%s\nshadeSortColumn=true\n\n[KDE]\ncontrast=4\n\n[WM]\nactiveBackground=185,209,234\nactiveForeground=0,0,0\ninactiveBackground=215,228,242\ninactiveForeground=67,78,84\n" % (ID, NAME)


# ---- Buttons, menus and everything else inside programs
def kvantum():
    d, s = mk("Kvantum/" + ID), Svg()
    for st, i in (("normal", 0), ("focused", 1), ("pressed", 2), ("toggled", 2), ("disabled", 3), ("default", 4)):
        s.nine("button-" + st, 24, 22, 4, button(i))
    s.one("button-default-indicator", 8, 8, NONE)
    for st, i in (("normal", 0), ("focused", 1), ("pressed", 2), ("toggled", 2)):
        s.nine("tbutton-" + st, 24, 26, 4, flat(i) if i else NONE)
    for e in ("le", "spinbox"):
        for st, i in (("normal", 0), ("focused", 2), ("disabled", 3)):
            s.nine("%s-%s" % (e, st), 24, 24, 2, field(i))
    # Check boxes and radio buttons
    def tick(st, mark):
        edge, a, b, rim = {"normal": ("#8e8f8f", "#cbcfd5", "#f6f6f6", "#aeb3b9"), "focused": ("#3c7fb1", "#b1dff5", "#eaf6fd", "#79c6f9"), "pressed": ("#2c628b", "#9ed5f0", "#d3ecf8", "#5eb6f7"), "disabled": ("#b1b1b1", "#f0f0f0", "#fafafa", "#e0e0e0")}[st]
        out = [fill("#f4f4f4", 1), fill(rim, 2), fill([(3, a), (10, b)], 3), ring(edge)]
        blue = "#31347c" if st != "disabled" else "#a0a0a8"
        if mark == "checked":
            out.append(shape("M3 6.2L4.7 5.3L5.9 7.6C6.8 5 8 3.2 10 1.9L10.5 2.6C8.700 4.4 7.5 7 6.6 10.3H5.3C4.7 8.700 4 7.4 3 6.2Z", blue))
        elif mark:
            out.append(shape("M4 4H9V9H4Z", [(4, "#6fd36f"), (9, "#2f9a37")] if st != "disabled" else "#b0b0b0"))
        return out
    disc = lambda r: "M%g 6.5A%g %g 0 1 1 %g 6.5A%g %g 0 1 1 %g 6.5Z" % (6.5 - r, r, r, 6.5 + r, r, r, 6.5 - r)
    def dot(st, mark):
        edge, a, b, rim = {"normal": ("#8e8f8f", "#c2c7cd", "#f6f6f6", "#e6e8ea"), "focused": ("#3c7fb1", "#a5dbf5", "#eaf6fd", "#d5effb"), "pressed": ("#2c628b", "#8ccbea", "#d3ecf8", "#b8e0f2"), "disabled": ("#b1b1b1", "#f0f0f0", "#fafafa", "#f4f4f4")}[st]
        out = [shape(disc(6), edge), shape(disc(5), rim), shape(disc(4), [(2.5, a), (10.5, b)])]
        if mark:
            out += [shape(disc(3), "#123b52" if st != "disabled" else "#a8a8a8"), shape(disc(2.4), [(4, "#8fe3fb"), (6.5, "#2fa5d5"), (9, "#0f6c9e")] if st != "disabled" else "#c4c4c4"), shape("M5 5.6A1.6 1.3 0 0 1 7.6 5.2A3 3 0 0 0 5 5.6Z", "#ffffff/0.85")]
        return out
    for st in ("normal", "focused", "pressed", "disabled"):
        for mark, name in (("", ""), ("checked", "checked-"), ("mixed", "tristate-")):
            s.one("checkbox-%s%s" % (name, st), 13, 13, tick(st, mark))
            if mark != "mixed":
                s.one("item-checkbox-%s%s" % (name, st), 13, 13, tick(st, mark))
                s.one("radio-%s%s" % (name, st), 13, 13, dot(st, mark))
    for st in ("normal", "focused", "toggled", "disabled"):
        ink = "#0c12a1" if st != "disabled" else "#a0a0a0"
        s.one("menu-checkbox-checked-" + st, 14, 14, [shape("M3 7.2L4.900 6.3L6.2 8.900C7.4 6 8.900 4 11 2.500L11.500 3.200C9.500 5.300 8.100 8 7 11.600H5.600C5 9.900 4.200 8.500 3 7.200Z", ink)])
        s.one("menu-radio-checked-" + st, 14, 14, [shape("M4 7A3 3 0 1 1 10 7A3 3 0 1 1 4 7Z", ink)])
        for e in ("checkbox", "radio"):
            s.one("menu-%s-%s" % (e, st), 14, 14, NONE)
    for st, i in (("normal", 0), ("focused", 1), ("pressed", 2), ("disabled", 0)):
        s.nine("scrollbarslider-" + st, 15, 24, 3, thumb(i, True))
    s.nine("scrollbargroove-normal", 17, 17, 3, [fill(across((0, "#e3e3e3"), (5, "#efefef"), (13, "#f2f2f2"), (17, "#eaeaea")))])
    s.one("grip-normal", 9, 9, [shape("M1 1H8V2H1ZM1 4H8V5H1ZM1 7H8V8H1Z", across((1, "#5a5a5a"), (8, "#9a9a9a"))), shape("M1 2H8V3H1ZM1 5H8V6H1ZM1 8H8V9H1Z", "#ffffff/0.8")])
    for st in ("normal", "toggled"):
        s.nine("slider-" + st, 12, 4, 1, [fill("#e7eaea"), ring("#b0b0b0", 0, .5)])
    for st, i in (("normal", 0), ("focused", 1), ("pressed", 2), ("disabled", 4)):
        s.one("slidercursor-" + st, 11, 19, knob(i))
    s.nine("progress-normal", 24, 15, 5, trough())
    for st in ("normal", "normal-inactive"):
        s.nine("progress-pattern-" + st, 24, 15, 5, green(1))
    s.nine("progress-pattern-disabled", 24, 15, 5, [fill("#c8c8c8", 1, 1.5)])
    # Tabs are open at the bottom, where the page begins
    for st, edge, light, body in (("normal", "#898c95", "#fcfcfc", [(1, "#f2f2f2"), (11, "#ebebeb"), (11, "#dddddd"), (21, "#cfcfcf")]), ("focused", "#3c7fb1", "#fafdfe", [(1, "#eaf6fd"), (11, "#d9f0fc"), (11, "#bee6fd"), (21, "#a7d9f5")]), ("toggled", "#898c95", "#ffffff", "#ffffff"), ("disabled", "#bcbcbc", "#f4f4f4", "#eeeeee")):
        s.nine("tab-" + st, 24, 21, (4, 6, 4, 4), [fill(body, (1, 1, 1, 0), (1, 1, 0, 0)), ring(light, (1, 1, 1, 0), (1, 1, 0, 0), (1, 1, 1, 0)), ring(edge, 0, (2, 2, 0, 0), (1, 1, 1, 0))])
    s.nine("tframe-normal", 24, 24, 2, [fill("#ffffff"), ring("#898c95")])
    s.nine("group-normal", 24, 24, 4, [ring("#d5dfe5", 0, 3)])
    s.nine("common-normal", 24, 24, 1, [fill("#ffffff"), ring("#828790")])
    menu = [fill("#f0f0f0"), ring("#f5f5f5", 1), ring("#979797")]
    s.nine("menu-normal", 45, 45, 3, menu)
    g = 5
    s.nine("menu-shadow", 45 + 2 * g, 45 + 2 * g, g + 3, [glow(.5, 3.2, (1, 3, 0, 0), g)] + [(k[0], k[1], tuple(v + g for v in k[2]), *k[3:]) for k in menu], skip=("",))
    for h, w_, h_ in (("left", g, 1), ("right", g, 1), ("top", 1, g), ("bottom", 1, g)):
        s.hint("menu-shadow-hint-" + h, w_, h_)
    s.nine("tooltip-normal", 32, 32, 4, [fill([(0, "#ffffff"), (8, "#f9f9fb"), (31, "#e4e5f0")], 0, 2.5), ring("#767676", 0, 2.5)])
    for st, v in (("normal", None), ("focused", "menu"), ("pressed", "menu"), ("toggled", "menu"), ("disabled", "off")):
        s.nine("menuitem-" + st, 24, 24, 3, soft(v) if v else NONE)
    for st, v in (("normal", 0), ("focused", 1), ("pressed", 2), ("toggled", 2)):
        s.nine("menubaritem-" + st, 24, 24, 3, flat(v) if v else NONE)
    s.one("menuitem-separator", 24, 12, [fill("#e0e0e0", (0, 5, 0, 6)), fill("#ffffff", (0, 6, 0, 5))])
    for st, v in (("focused", "hover"), ("pressed", "selected"), ("toggled", "selected"), ("toggled-inactive", "idle")):
        s.nine("itemview-" + st, 24, 24, 3, soft(v))
    # Tool bars look like Explorer's command bar
    s.nine("toolbar-normal", 24, 31, (2, 2, 2, 3), [fill([(0, "#fdfeff"), (5, "#f4f9ff"), (15, "#e6f0fa"), (15, "#dce6f4"), (28, "#e4effb"), (31, "#cddaea")]), fill("#a0afc3", (0, 30, 0, 0))])
    s.nine("menubar-normal", 24, 25, 2, [fill([(0, "#fefeff"), (9, "#e5eaf5"), (9, "#d3daed"), (24, "#e1e6f6")]), fill("#b6bccc", (0, 24, 0, 0))])
    s.one("toolbar-separator", 6, 24, NONE)
    s.one("tbutton-separator", 6, 24, NONE)
    s.one("button-separator-normal", 1, 12, [fill("#707070/0.5")])
    for st, body, edge in (("normal", [(0, "#ffffff"), (10, "#ffffff"), (10, "#f7f8fa"), (23, "#f1f2f4")], "#d5d5d5"), ("focused", [(0, "#e3f7ff"), (10, "#e3f7ff"), (10, "#bdedff"), (23, "#b7e7fb")], "#69bbe3"), ("pressed", [(0, "#bce4f9"), (10, "#b8e3f8"), (10, "#8ad4f6"), (23, "#83cef4")], "#5a9ab8"), ("toggled", [(0, "#f2f9fc"), (10, "#f2f9fc"), (10, "#e1f1f9"), (23, "#d8ecf6")], "#96d9f9")):
        s.nine("header-" + st, 24, 24, 3, [fill(body), fill([(0, edge + "/0"), (12, edge), (24, edge)], (23, 0, 0, 0)), fill(edge, (0, 23, 0, 0))])
    s.nine("dock-normal", 24, 20, 2, [fill([(0, "#f1f5fb"), (20, "#e5ecf5")])])
    s.nine("titlebar-normal", 24, 20, 2, [fill([(0, "#cdddee"), (20, "#b9d1ea")])])
    for e in ("window", "dialog"):
        s.one(e + "-normal", 16, 16, [fill("#f0f0f0")])
    s.one("splitter-grip-normal", 4, 24, NONE)
    s.one("focus", 8, 8, NONE)
    s.path("resize-grip-normal", 12, 12, "M9 9h2v2h-2zM5 9h2v2h-2zM9 5h2v2h-2zM1 9h2v2h-2zM5 5h2v2h-2zM9 1h2v2h-2z", "#b8b8b8")
    G = {"up": "M1.5 6.5L5 3L8.5 6.5Z", "down": "M1.5 3.5L5 7L8.5 3.5Z", "left": "M6.5 1.5L3 5L6.5 8.5Z", "right": "M3.5 1.5L7 5L3.5 8.5Z", "plus": "M4 1H6V4H9V6H6V9H4V6H1V4H4Z", "minus": "M1 4H9V6H1Z"}
    for e in ("arrow", "flat-arrow", "tarrow"):
        for k, p in G.items():
            for st, c in (("normal", "#3c4a5a" if e == "arrow" else "#1e395b"), ("focused", "#1a4f7a"), ("pressed", "#000000"), ("toggled", "#000000"), ("disabled", "#a0a0a0")):
                s.path("%s-%s-%s" % (e, k, st), 10, 10, p, c)
    for e in ("comboarrow", "tcomboarrow", "carrow"):
        for st, c in (("normal", "#000000"), ("focused", "#000000"), ("pressed", "#000000"), ("toggled", "#000000"), ("disabled", "#a0a0a0")):
            s.path("%s-%s" % (e, st), 10, 10, G["down"], c)
    for k in ("up", "down", "plus", "minus"):
        for st, c in (("normal", "#3c4a5a"), ("focused", "#1a4f7a"), ("pressed", "#000000"), ("disabled", "#a0a0a0")):
            s.path("spin-%s-%s" % (k, st), 10, 10, G[k], c)
    # Folder trees: a hollow triangle for closed, a dark one for open
    for st in ("normal", "focused", "pressed", "toggled", "disabled"):
        hot = st in ("focused", "pressed")
        s.one("tree-plus-" + st, 10, 10, [shape("M3 0.8L7.6 5L3 9.2Z", "#1cc4f7" if hot else "#a5a5a5"), shape("M4 3L6.2 5L4 7Z", "#cceefb" if hot else "#ffffff")])
        s.one("tree-minus-" + st, 10, 10, [shape("M7.8 2.2V7.8H2.2Z", "#1cc4f7" if hot else "#262626"), shape("M6.8 4.6V6.8H4.6Z", "#82dffb" if hot else "#595959")])
    x = "M2 1L5 4L8 1L9 2L6 5L9 8L8 9L5 6L2 9L1 8L4 5L1 2Z"
    for st, c in (("normal", "#7a7a7a"), ("focused", "#c03a2b"), ("pressed", "#802015"), ("disabled", "#aaaaaa")):
        for e, p in (("tab-close", x), ("mdi-close", x), ("mdi-maximize", "M1 1H9V3H1ZM1 3H2V9H1ZM8 3H9V9H8ZM2 8H8V9H2Z"), ("mdi-restore", G["down"]), ("mdi-minimize", "M1 7H9V9H1Z")):
            s.path("%s-%s" % (e, st), 10, 10, p, c)
    s.save("%s/%s.svg" % (d, ID))
    shutil.copy(ROOT + "/src/kvantum.kvconfig", "%s/%s.kvconfig" % (d, ID))


PARTS = dict(aurorae=aurorae, plasma=plasma, kvantum=kvantum)


def main():
    try:
        import pieces
        PARTS.update(pieces.PARTS)
    except ImportError:
        pass
    os.makedirs(OUT, exist_ok=True)
    wr("color-schemes/%s.colors" % ID, COLORS)
    with ProcessPoolExecutor(6) as pool:
        for n, j in [(p, pool.submit(PARTS[p])) for p in sys.argv[1:] or PARTS]:
            j.result()
            print("built", n, flush=True)
    import hashlib
    h = hashlib.sha256()
    for d, _, files in sorted(os.walk(OUT)):
        for f in sorted(files):
            if f != "build":
                h.update(f.encode() + open(os.path.join(d, f), "rb").read())
    wr("build", h.hexdigest()[:16] + "\n")


if __name__ == "__main__":
    main()
