"""Draws theme parts as real SVG shapes, already cut into the nine pieces Plasma, KWin and Kvantum ask for.

A part is a list of layers, bottom first. Lengths are in screen pixels at 100 %.
  fill(paint, inset, r)          a rounded box
  ring(paint, inset, r, width)   its outline, drawn inwards
  glow(alpha, reach, outer)      a soft shadow outside the box `hollow`
  shape(d, paint)                any path, only in the piece it is given to (the middle, or a part that is not cut)
Paint: "#rrggbb", "#rrggbb/0.5" or [(position, color), ...] from top to bottom; across(...) makes it go left to right;
streaks(x, y) is the diagonal light of src/streaks.json, starting at that point of the part.
inset is one number or (left, top, right, bottom); r one number or (top left, top right, bottom right, bottom left)."""
import json, os

four = lambda v: tuple(v) if isinstance(v, (tuple, list)) else (v,) * 4
fill = lambda paint, inset=0, r=0: ("fill", paint, four(inset), four(r))
ring = lambda paint, inset=0, r=0, width=1: ("ring", paint, four(inset), four(r), four(width))
glow = lambda alpha, reach, outer=0, hollow=0, r=0, color="#000000": ("glow", alpha, reach, four(outer), four(hollow), four(r), color)
shape = lambda d, paint, inset=0: ("shape", d, paint)
across = lambda *stops: ("x", list(stops))
streaks = lambda x=0, y=0, strength=1: ("streaks", x, y, strength)
CLEAR = "#000000/0"
n_ = lambda v: "%g" % round(v, 3)


def color(c):
    c, _, a = c.partition("/")
    return c, float(a or 1)


def arc_box(x0, y0, x1, y1, r):
    """Path of a box whose corners have these radii"""
    a, b, c, d = r
    p = "M%s %s" % (n_(x0 + a), n_(y0)) + "H%s" % n_(x1 - b)
    p += "A%s %s 0 0 1 %s %s" % (n_(b), n_(b), n_(x1), n_(y0 + b)) if b else ""
    p += "V%s" % n_(y1 - c) + ("A%s %s 0 0 1 %s %s" % (n_(c), n_(c), n_(x1 - c), n_(y1)) if c else "")
    p += "H%s" % n_(x0 + d) + ("A%s %s 0 0 1 %s %s" % (n_(d), n_(d), n_(x0), n_(y1 - d)) if d else "")
    p += "V%s" % n_(y0 + a) + ("A%s %s 0 0 1 %s %s" % (n_(a), n_(a), n_(x0 + a), n_(y0)) if a else "")
    return p + "Z"


def between(a, qa, b, qb):
    """Path of what lies in box a but not in box b. Edges the two share are left out: drawn twice, they leave a hairline
    on screens at 125 % or 165 %"""
    if b is None:
        return arc_box(*a, qa)
    # Clockwise from the top left corner; side k goes from corner k to corner k + 1
    corners = lambda x: ((x[0], x[1]), (x[2], x[1]), (x[2], x[3]), (x[0], x[3]))
    step = ((1, 0), (0, 1), (-1, 0), (0, -1))
    free = [abs(a[k] - b[k]) > 1e-6 for k in (1, 2, 3, 0)]
    if not any(free):
        return ""
    if all(free):
        return arc_box(*a, qa) + arc_box(*b, qb)
    A, B, out = corners(a), corners(b), ""
    at = lambda c, d, v: "%s %s" % (n_(c[0] + d[0] * v), n_(c[1] + d[1] * v))
    for k in range(4):
        if not free[k] or free[k - 1]:
            continue
        run = [k]
        while free[(run[-1] + 1) % 4]:
            run.append((run[-1] + 1) % 4)
        end = (run[-1] + 1) % 4
        t = "M" + at(A[k], step[k], 0)
        for j in run[1:]:               # the corners on the way, outside
            t += "L" + at(A[j], step[j - 1], -qa[j]) + ("A%s %s 0 0 1 %s" % (n_(qa[j]), n_(qa[j]), at(A[j], step[j], qa[j])) if qa[j] else "")
        t += "L" + at(A[end], step[end], 0) + "L" + at(B[end], step[end], 0)
        for j in reversed(run[1:]):     # and back, inside
            t += "L" + at(B[j], step[j], qb[j]) + ("A%s %s 0 0 0 %s" % (n_(qb[j]), n_(qb[j]), at(B[j], step[j - 1], -qb[j])) if qb[j] else "")
        out += t + "L" + at(B[k], step[k], 0) + "Z"
    return out


def cut(box, r, piece, parts=False):
    """The part of a rounded box that lies in `piece`; None if nothing does"""
    x0, y0, x1, y1 = max(box[0], piece[0]), max(box[1], piece[1]), min(box[2], piece[2]), min(box[3], piece[3])
    if x1 - x0 < 1e-6 or y1 - y0 < 1e-6:
        return None
    L, T, R, B = x0 == box[0], y0 == box[1], x1 == box[2], y1 == box[3]
    q = [max(0, v) if s else 0 for v, s in zip(r, (L and T, R and T, R and B, L and B))]
    assert max(q[0] + q[1], q[2] + q[3]) <= x1 - x0 + 1e-6 and max(q[0] + q[3], q[1] + q[2]) <= y1 - y0 + 1e-6, "corner larger than its piece %s %s" % (piece, r)
    return ((x0, y0, x1, y1), q) if parts else arc_box(x0, y0, x1, y1, q)


class Svg:
    def __init__(s):
        s.defs, s.body, s.y, s.ids, s.known = [], [], 4., set(), {}

    def _id(s, i):
        assert i not in s.ids, i
        s.ids.add(i)

    def _def(s, text):
        if text not in s.known:
            s.known[text] = "g%d" % len(s.known)
            s.defs.append(text.replace("ID", s.known[text], 1))
        return s.known[text]

    def paint(s, p, x, y):
        """fill attributes for a paint of a part whose corner is at x, y"""
        if isinstance(p, str):
            c, a = color(p)
            return 'fill="%s"' % c + (' fill-opacity="%s"' % n_(a) if a < 1 else "")
        if p[0] == "streaks":
            # The gradient runs at a right angle to the lines and repeats after `width` pixels to the right
            t, k = light(), light()["lean"]
            x, y, far = x + p[1], y + p[2], t["width"] / (1 + k * k)
            text = '<linearGradient id="ID" gradientUnits="userSpaceOnUse" spreadMethod="repeat" x1="%s" y1="%s" x2="%s" y2="%s">' % (n_(x), n_(y), n_(x + far), n_(y - far * k))
            for q, grey, a in t["rows"]:
                text += '<stop offset="%s" stop-color="#%02x%02x%02x" stop-opacity="%s"/>' % ("%.5g" % (q / t["width"]), grey, grey, grey, n_(a * p[3]))
            return 'fill="url(#%s)"' % s._def(text + "</linearGradient>")
        side, stops = (True, p[1]) if isinstance(p, tuple) else (False, p)
        a, b = stops[0][0], stops[-1][0]
        if b <= a:
            return s.paint(stops[-1][1], x, y)
        ends = (x + a, 0, x + b, 0) if side else (0, y + a, 0, y + b)
        t = '<linearGradient id="ID" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">' % tuple(map(n_, ends))
        for q, c in stops:
            c, o = color(c)
            t += '<stop offset="%s" stop-color="%s"%s/>' % (n_((q - a) / (b - a)), c, ' stop-opacity="%s"' % n_(o) if o < 1 else "")
        return 'fill="url(#%s)"' % s._def(t + "</linearGradient>")

    def _layer(s, v, x, y, w, h, piece, cuts, whole):
        inside = lambda i: (x + i[0], y + i[1], x + w - i[2], y + h - i[3])
        if v[0] == "shape":
            if whole:
                s.body.append('<path transform="translate(%s %s)" d="%s" %s/>' % (n_(x), n_(y), v[1], s.paint(v[2], 0, 0)))
            return
        if v[0] == "fill":
            d = cut(inside(v[2]), v[3], piece)
            if d:
                s.body.append('<path d="%s" %s/>' % (d, s.paint(v[1], x, y)))
            return
        if v[0] == "ring":
            i, r, t = v[2], v[3], v[4]
            d = cut(inside(i), r, piece, True)
            if d:
                thin = [min(t[a], t[b]) for a, b in ((0, 1), (2, 1), (2, 3), (0, 3))]
                hole = cut(inside([a + b for a, b in zip(i, t)]), [max(0, a - b) for a, b in zip(r, thin)], piece, True)
                d = between(*d, *(hole or (None, None)))
                if d:
                    s.body.append('<path fill-rule="evenodd" d="%s" %s/>' % (d, s.paint(v[1], x, y)))
            return
        # A shadow: straight on the sides, round in the corners, both with the same falloff
        _, alpha, reach, outer, hollow, r, col = v
        X = [x + outer[0], x + outer[0] + 2 * reach, x + w - outer[2] - 2 * reach, x + w - outer[2]]
        Y = [y + outer[1], y + outer[1] + 2 * reach, y + h - outer[3] - 2 * reach, y + h - outer[3]]
        out = ""
        for k in range(13):                             # from the full shadow outwards
            e = 1 - k / 12
            out += '<stop offset="%s" stop-color="%s" stop-opacity="%s"/>' % (n_(k / 12), col, n_(alpha * e * e * (3 - 2 * e)))
        for j in range(3):
            for i in range(3):
                zone = (max(X[i], piece[0]), max(Y[j], piece[1]), min(X[i + 1], piece[2]), min(Y[j + 1], piece[3]))
                if zone[2] - zone[0] <= 1e-6 or zone[3] - zone[1] <= 1e-6:
                    continue
                q, box = 2 * reach, inside(hollow)
                try:
                    hole = cut(box, r, zone, True)
                except AssertionError:
                    hole = cut(box, (0,) * 4, zone, True)
                area = between(zone, (0,) * 4, *(hole or (None, None)))
                if not area:
                    continue
                cx, cy = X[1] if i == 0 else X[2], Y[1] if j == 0 else Y[2]
                if i == j == 1:
                    paint = 'fill="%s" fill-opacity="%s"' % (col, n_(alpha))
                elif i != 1 and j != 1:
                    paint = 'fill="url(#%s)"' % s._def('<radialGradient id="ID" gradientUnits="userSpaceOnUse" cx="%s" cy="%s" fx="%s" fy="%s" r="%s">%s</radialGradient>' % (n_(cx), n_(cy), n_(cx), n_(cy), n_(q), out))
                else:
                    ends = (cx, 0, cx + (i - 1) * q, 0) if j == 1 else (0, cy, 0, cy + (j - 1) * q)
                    paint = 'fill="url(#%s)"' % s._def('<linearGradient id="ID" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">%s</linearGradient>' % (*map(n_, ends), out))
                s.body.append('<path fill-rule="evenodd" d="%s" %s/>' % (area, paint))

    def nine(s, prefix, w, h, cuts, layers, mid="", skip=()):
        """A part that stretches: prefix-topleft ... and its middle, called prefix + mid"""
        l, t, r, b = cuts = four(cuts)
        x, y = 4., s.y
        for y0, y1, v in ((0, t, "top"), (t, h - b, ""), (h - b, h, "bottom")):
            for x0, x1, u in ((0, l, "left"), (l, w - r, ""), (w - r, w, "right")):
                name = v + u
                if x1 <= x0 or y1 <= y0 or name in skip:
                    continue
                s._piece((prefix + "-" + name if prefix else name) if name else prefix + mid, layers, x, y, w, h, (x + x0, y + y0, x + x1, y + y1), cuts, not name)
        s.y += h + 4

    def _piece(s, i, layers, x, y, w, h, piece, cuts, whole):
        s._id(i)
        s.body.append('<g id="%s"><path d="%s" fill="#000" fill-opacity="0"/>' % (i, arc_box(*piece, (0,) * 4)))
        for v in layers:
            s._layer(v, x, y, w, h, piece, cuts, whole)
        s.body.append("</g>")

    def one(s, i, w, h, layers):
        """A part that is not cut"""
        s._piece(i, layers, 4., s.y, w, h, (4., s.y, 4. + w, s.y + h), (0,) * 4, True)
        s.y += h + 4

    def hint(s, i, w, h):
        s._id(i)
        s.body.append('<rect id="%s" x="300" y="%s" width="%s" height="%s" fill="#f0f"/>' % (i, n_(s.y), n_(w), n_(h)))
        s.y += h + 2

    def margins(s, p, l, t, r, b, kind="margin"):
        for n, w, h in (("left", l, 1), ("right", r, 1), ("top", 1, t), ("bottom", 1, b)):
            s.hint("%shint-%s-%s" % (p, n, kind), max(w, .01), max(h, .01))

    def path(s, i, w, h, d, paint):
        s.one(i, w, h, [shape(d, paint)])

    def save(s, fn):
        if "/desktoptheme/" in fn and "hint-stretch-borders" not in s.ids:
            s.hint("hint-stretch-borders", 4, 4)      # gradients must stretch along the edges, not repeat
        with open(fn, "w") as f:
            f.write('<svg xmlns="http://www.w3.org/2000/svg" width="420" height="%s">\n<defs>%s</defs>\n%s\n</svg>\n' % (n_(s.y + 4), "\n".join(s.defs), "\n".join(s.body)))


_light = {}
def light():
    if not _light:
        _light.update(json.load(open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "src/streaks.json"))))
    return _light


# ---- What tools/measure.py found in the original theme
_numbers = {}
def measured(name, state=0, first=None, last=None, soft=26):
    """The original's own gradient. Steps smaller than `soft` come from its low resolution and are smoothed; the gloss line stays"""
    if not _numbers:
        _numbers.update(json.load(open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "src/controls.json"))))
    v = _numbers[name]
    every = [p[1] for s in v["states"] for p in s["fill"]]
    pre = any(0 < c[3] < 255 for c in every) and all(max(c[:3]) <= c[3] + 1 for c in every)
    stops = [(p, c) for p, c in v["states"][state]["fill"] if (first is None or p >= first) and (last is None or p <= last)]
    out = []
    for p, c in stops:
        if out and p == out[-1][0]:
            if max(abs(a - b) for a, b in zip(c, out[-1][1])) < soft:
                out[-1] = (p, [(a + b) / 2 for a, b in zip(c, out[-1][1])])
                continue
        out.append((p, c))
    def text(c):
        r, g, b, a = c
        if pre and a:
            r, g, b = (min(255, v * 255 / a) for v in (r, g, b))
        return "#%02x%02x%02x/%.3f" % (round(r), round(g), round(b), a / 255)
    return [(p, text(c)) for p, c in out]


def fit(stops, y0, y1):
    """The same gradient over another height"""
    a, b = stops[0][0], stops[-1][0]
    return [(y0 + (p - a) * (y1 - y0) / (b - a), c) for p, c in stops]
