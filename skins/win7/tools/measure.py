#!/usr/bin/env python3
"""Measures the controls of the Aero theme, for redrawing them as vectors: colors along the edges and through the middle,
corner radius, margins and text colors. Writes src/controls.json (numbers only, no pictures)."""
import json, math, os, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A = ROOT + "/assets/theme/"
T = json.load(open(A + "theme.json"))["parts"]
WANT = {"Button/1": 2, "Combobox/5": 2, "Combobox/6": 2, "Edit/6": 1, "ScrollBar/2": 2, "ScrollBar/3": 2, "ScrollBar/6": 0, "ScrollBar/4": 0, "Header/1": 1, "Toolbar/1": 2, "Tab/1": 2, "Tab/3": 2, "Progress/1": 2, "Progress/11": 2,
        "Menu/7": 0, "Menu/8": 2, "Menu/14": 2, "Tooltip/1": 1, "CommandModule/1": 1, "CommandModule/3": 2, "SearchBox/1": 1, "SearchBoxComposited::SearchBox/1": 1, "ItemsView::ListView/1/2": 2, "ItemsView::ListView/1/3": 2, "ItemsView::ListView/1/5": 2,
        "ItemsView::ListView/1/6": 2, "TaskBand2/5": 2, "TrackBar/1": 1, "TrackBar/3": 2, "TrackBar/6": 2, "Spin/1": 1, "Spin/2": 1, "BreadcrumbBarComposited::BreadcrumbBar/1": 1, "AltTab/1": 2, "AltTab/2": 2, "Progress/5": 1,
        "StartPanelComposited::StartPanelPriv/18": 2, "StartPanelComposited::StartPanelPriv/12": 0, "TaskBar2Composited::TaskBar/1": 0, "Button/6": 2}
FRAME = {3: "max", 4: "max-inactive", 5: "min", 6: "min-inactive", 7: "close", 8: "close-inactive"}


def pixels(path):
    w, h = map(int, subprocess.run(["magick", "identify", "-format", "%w %h", path], capture_output=True, text=True, check=True).stdout.split())
    return w, h, subprocess.run(["magick", path, "-depth", "8", "rgba:-"], capture_output=True, check=True).stdout


def line(colors, start):
    """Colors of neighbouring pixels -> as few gradient stops as keep within two levels; a jump becomes a hard edge"""
    n, out, i = len(colors), [], 0
    far = lambda a, b: max(abs(p - q) for p, q in zip(a, b))
    mid = lambda k: start + k + .5
    while i < n:
        j = i
        while j + 1 < n and far(colors[j], colors[j + 1]) <= 9:
            k = j + 1
            ok = all(far(colors[m], [a + (b - a) * (m - i) / (k - i) for a, b in zip(colors[i], colors[k])]) <= 2.2 for m in range(i + 1, k))
            if not ok:
                break
            j = k
        out.append([mid(i) if out and out[-1][0] != start + i else start + i, list(colors[i])])
        if j > i:
            out.append([mid(j), list(colors[j])])
        if j + 1 < n and far(colors[j], colors[j + 1]) > 9:
            out.append([start + j + 1, list(colors[j])])
            out.append([start + j + 1, list(colors[j + 1])])
            i = j + 1
        else:
            i = j + 1 if j == i else j
            if j == n - 1:
                break
    out.append([start + n, list(colors[-1])])
    clean = []
    for p in out:
        if len(clean) > 1 and clean[-1] == p:
            continue
        clean.append(p)
    return clean


def look(px, w, h, rings, across=None):
    at = lambda x, y: tuple(px[4 * (y * w + x):4 * (y * w + x) + 4])
    rings = min(rings, (min(w, h) - 1) // 2)
    cx, cy = w // 2, h // 2
    column, row = [at(cx, y) for y in range(rings, h - rings)], [at(x, cy) for x in range(rings, w - rings)]
    spread = lambda c: max(max(v[k] for v in c) - min(v[k] for v in c) for k in range(4))
    across = across if across is not None else spread(row) > spread(column) + 6
    out = {"size": [w, h], "across": across, "rings": [], "fill": line(row if across else column, rings)}
    for i in range(rings):
        # left and right edge through their length, and what the two ends look like
        out["rings"].append({"left": line([at(i, y) for y in range(i, h - i)], i), "right": line([at(w - 1 - i, y) for y in range(i, h - i)], i), "top": list(at(cx, i)), "bottom": list(at(cx, h - 1 - i))})
    full = max(at(0, cy)[3], 1)
    missing = sum(1 - min(1, at(x, y)[3] / full) for x in range(min(6, w // 2)) for y in range(min(6, h // 2)))
    out["radius"] = round(min(8, math.sqrt(max(0, missing) / .2146)) * 2) / 2 if rings else 0
    return out


def main():
    out = {}
    for name, rings in WANT.items():
        v = T.get(name)
        number = v and (v.get("image") or v.get("image1"))
        if not number:
            print("no picture of its own:", name)
            continue
        w, h, px = pixels(A + "images/%s.png" % number)
        n = max(1, v.get("frames", 1))
        q = h // n
        out[name] = {"margins": v.get("sizing"), "content": v.get("content"), "states": [look(px[4 * w * q * i:4 * w * q * (i + 1)], w, q, rings) for i in range(n)]}
    frame = json.load(open(A + "frame.json"))["parts"]
    atlas = sorted((f for f in os.listdir(A + "images") if f.startswith("stream-")), key=lambda f: os.path.getsize(A + "images/" + f))[-1]
    W, _, all_ = pixels(A + "images/" + atlas)
    for number, name in FRAME.items():
        v = frame[str(number)]
        x0, y0, x1, y1 = v["atlas"]
        n = v.get("frames", 1)
        q = (y1 - y0) // n
        cut = lambda i: b"".join(all_[4 * (W * (y0 + i * q + y) + x0):4 * (W * (y0 + i * q + y) + x1)] for y in range(q))
        out["frame/" + name] = {"margins": v["sizing"], "content": v.get("content"), "states": [look(cut(i), x1 - x0, q, 2, False) for i in range(n)]}
    out["colors"] = {k: v for k, v in T["sysmetrics/0"].items() if isinstance(v, str) and v.startswith("#")}
    json.dump(out, open(ROOT + "/src/controls.json", "w"), separators=(",", ":"))
    print("%d controls, %d states" % (len(out) - 1, sum(len(v["states"]) for v in out.values() if "states" in v)))


main()
