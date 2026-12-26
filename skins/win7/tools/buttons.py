"""The round and glossy buttons of Explorer and the Photo Viewer as vectors, traced from the originals.
Colors and coordinates were measured in the theme's Navigation parts and in PhotoViewer.dll. States: normal, hover, pressed, disabled"""
STATES = ("normal", "hover", "pressed", "disabled")


def stops(s):
    out = []
    for t in s.split():
        p, c = t.split(":")
        out.append('<stop offset="%s" stop-color="#%s"%s/>' % (p, c[:6], ' stop-opacity="%.3f"' % (int(c[6:], 16) / 255) if len(c) > 6 else ""))
    return "".join(out)


def lin(i, y0, y1, s):
    return '<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="%g" y2="%g">%s</linearGradient>' % (i, y0, y1, stops(s))


def rad(i, x, y, r, s, sy=1.):
    return '<radialGradient id="%s" gradientUnits="userSpaceOnUse" cx="0" cy="0" r="%g" gradientTransform="translate(%g %g) scale(1 %g)">%s</radialGradient>' % (i, r, x, y, sy, stops(s))


# upper half from top to gloss line, light at its sides, lower half from the glow outwards, rim, inner ring
ORB = {
    "normal": ("0:e6e8f4 .14:9fabd5 .4:7c93c9 .75:4c79bd 1:3c6cb4", "b9d6f0", "0:7df0ff .16:52d2fe .32:22a6e9 .5:0170c4 .72:014592 1:011962", "0:27479c .45:0a1a86 .6:030e40 1:04081c", "0:ffffffd0 .45:b4d0eb80 .52:0a35c0b0 .8:2f8fe0c0 1:9ff6ffff"),
    "hover": ("0:e8eff9 .14:a0bbe4 .4:80abe2 .75:539be6 1:3f87dd", "d6effa", "0:a6fcff .16:80f3ff .32:4cc8fc .5:0c86ec .72:0158b8 1:013a95", "0:3a68b8 .45:1548b4 .6:031f71 1:03124e", "0:ffffffd8 .45:cce8f890 .52:1560e0b0 .8:55b8f8c0 1:c8ffffff"),
    "pressed": ("0:a9b6c8 .14:7c859a .4:707a99 .75:4c5f8a 1:3a4f7e", "a3b7c6", "0:77e4ff .16:53d3ff .32:1c9fdc .5:01639f .72:012e60 1:010730", "0:20242c .45:0a0e20 .6:030612 1:03040a", "0:d6e0e8b0 .45:9db2c370 .52:01104080 .8:0a4a80a0 1:35b4e8f0"),
    # Clear glass, from ExplorerFrame.dll: this is what Explorer shows on its glass, not the gray one of the theme
    "disabled": ("0:ffffffe6 .3:ffffffb0 .7:f8ffff9c 1:f0feff6c", "ffffff00", "0:ffffff46 .3:c4d8e41c 1:a4b9c712", "0:56687560 .45:6b7a86b0 .7:4d5660c8 1:14181cd0", "0:ffffffe0 .5:ffffff50 1:ffffff48"),
}
# The Photo Viewer's large button is a purer blue
PHOTO = dict(ORB)
PHOTO["normal"] = ("0:ecedf8 .14:c1c1e5 .4:8f97d3 .75:5d71c4 1:4a60bc", "a4d0f2", "0:b1fbff .1:80e6ff .28:3bc0fa .46:0a86ee .7:0148b8 1:0014a0", "0:3949b1 .45:0a18a8 .7:0008a0 1:101440", "0:ffffffd8 .45:b4d8f480 .52:1a2cc8b0 .8:2f8ff0c0 1:a8f8ffff")


def orb(state, cx, cy, r, table=ORB, halo=True):
    up, side, low, rim, ring = table[state]
    k = r / 17.6
    g = cy + 0.3 * k                      # the gloss line
    d = lin("u", cy - r, g, up) + rad("s", cx, cy - 1 * k, r, "0:%s00 .62:%s00 1:%sd0" % (side[:6], side[:6], side[:6]) if len(side) == 6 else "0:00000000 1:00000000")
    d += rad("l", cx, cy + r * .98, r * 1.36, low) + lin("r", cy - r, cy + r, rim) + lin("i", cy - r, cy + r, ring)
    d += '<clipPath id="a"><rect x="0" y="0" width="100" height="%g"/></clipPath><clipPath id="b"><rect x="0" y="%g" width="100" height="100"/></clipPath>' % (g, g)
    c = lambda q, extra: '<circle cx="%g" cy="%g" r="%g" %s/>' % (cx, cy, q, extra)
    b = ""
    if halo:                              # the button sits in a hollow
        o = 1 if state != "disabled" else .8
        b += "".join(c(r + w, 'fill="#000000" fill-opacity="%.3f"' % (a * o)) for w, a in ((3.4, .05), (2.4, .10), (1.3, .13))) if state != "disabled" else c(r + 1.4, 'fill="none" stroke="#000000" stroke-opacity="0.100" stroke-width="2.4"')
    b += c(r, 'fill="url(#u)" clip-path="url(#a)"') + c(r, 'fill="url(#s)" clip-path="url(#a)"') + c(r, 'fill="url(#l)" clip-path="url(#b)"')
    b += c(r - 1.05 * k, 'fill="none" stroke="url(#i)" stroke-width="%g"' % (1.1 * k)) + c(r - .2, 'fill="none" stroke="url(#r)" stroke-width="%g"' % (1. * k))
    return d, b


def svg(size, defs, body):
    return '<svg xmlns="http://www.w3.org/2000/svg" width="%g" height="%g" viewBox="0 0 %g %g"><defs>%s</defs>%s</svg>' % (size, size, size, size, defs, body)


def arrow(state, flip):
    d, b = orb(state, 22, 21.7, 17.6)
    d += lin("w", 12, 32, "0:ffffff .55:ffffff .7:dedede 1:b8b8b8" if state != "disabled" else "0:ffffff80 .5:f4f8fb70 1:e4ecf270")
    shape = '<path d="M22.3 14.8L14.900 22L22.300 29.200" fill="none" stroke-width="%g" stroke-linecap="round" stroke-linejoin="round"/><path d="M16 22H31.500" fill="none" stroke-width="%g" stroke-linecap="round"/>'
    if state == "disabled":               # one see-through shape, or the crossing would show twice
        b += '<path d="M12 22.050L20.500 13.300C22.300 11.400 25 12.200 25 14.500C25 16 24.200 17 22 19.500H31.500A2.500 2.500 0 0 1 31.500 24.500H22C24.200 27 25 28 25 29.500C25 31.800 22.300 32.600 20.500 30.700Z" fill="url(#w)" stroke="#46708f" stroke-opacity="0.300" stroke-width="0.800"/>'
    else:
        b += '<g stroke="#04143c" stroke-opacity="0.160">%s</g>' % (shape % (7.4, 6.8)) + '<path d="M12 22.050L20.500 13.300C22.300 11.400 25 12.200 25 14.500C25 16 24.200 17 22 19.500H31.500A2.500 2.500 0 0 1 31.500 24.500H22C24.200 27 25 28 25 29.500C25 31.800 22.300 32.600 20.500 30.700Z" fill="url(#w)"/>'
    return svg(44, d, '<g transform="translate(44 0) scale(-1 1)">%s</g>' % b if flip else b)


def play(state):
    d, b = orb(state if state != "disabled" else "normal", 30, 30, 24.6, PHOTO, False)
    d += lin("f", 19, 43, "0:ffffff .5:ffffff .8:c4c4c4 1:aeaeae") + lin("k", 25, 38, "0:7db4f2 .35:c4e8ff .6:e8ffff 1:d6f4fa") + lin("h", 30, 38, "0:86bf96 .4:3f8a62 .6:4b8a90 1:6fa6d6")
    b += '<rect x="16.500" y="18.600" width="28" height="25" rx="2.600" fill="#021a78" fill-opacity="0.300"/><rect x="17" y="19" width="27" height="24" rx="2" fill="url(#f)"/>'
    b += '<rect x="20" y="24" width="21" height="15" fill="#7d8fa9"/><path d="M20 39V25H21V38H40V39Z" fill="#d3ecf2"/><rect x="21" y="25" width="19" height="13" fill="url(#k)"/>'
    b += '<path d="M31 27.500C33 26 35 27.600 36.500 26.600C38 26 39 27 40 26.500V30C36 31.500 33 30 31 30.500C28 31 26 29.500 24 30C26 28 29 28.800 31 27.500Z" fill="#ffffff" fill-opacity="0.750"/>'
    b += '<path d="M21 30C23.500 30.300 25.500 32.600 28 33.300C32 34 36 33.500 40 34V38H21Z" fill="url(#h)"/>'
    return svg(60, d, '<g opacity="0.550">%s</g>' % b if state == "disabled" else b)


GLASS = {   # face, rim
    "normal": ("0:f8fbfcf0 .1:e6eff5cc .27:bacfe08e .43:98afc06a .435:3735335d .75:3f3f3e30 .88:6a6c7022 1:c8ccd640", "0:5d6063bf .5:45474f90 1:0e0c15d6"),
    "hover": ("0:fbffffee .1:f4ffffbb .27:e1fafd8e .43:bee2f96e .435:2e55856d .65:1f5db877 .8:2a81e190 .9:3da5efa4 1:86e8ffd0", "0:5376bcdf .5:4f7ccfd4 1:18318cde"),
    "pressed": ("0:c7d0d0ee .1:c3d0d0bb .27:b3cace8e .43:92afc36e .435:2d39556d .65:16306677 .8:0b3e7d90 .9:0657a7a4 1:2aa8f4d0", "0:000a0cfd .5:1a2438c0 1:4c5688c5"),
}
GLASS["disabled"] = GLASS["normal"]
BLUE = "0:0078e2 .3:0068d2 .55:123fa8 .8:1e298a 1:1c2480"


def glyph(state, y0, y1, fill="", line="", halo=1.5):
    """fill: closed shapes; line: (path, width) with round ends"""
    d = lin("g", y0, y1, BLUE)
    lines = "".join('<path d="%s" fill="none" stroke="%%s" stroke-width="%%s" stroke-linecap="round" stroke-linejoin="round"/>' % p for p, _ in line)
    white = '<path d="%s" fill="#ffffff" stroke="#ffffff" stroke-width="%g" stroke-linejoin="round"/>' % (fill, halo) if fill else ""
    white += lines % tuple(v for _, w in line for v in ("#ffffff", "%g" % (w + halo)))
    body = '<path d="%s" fill="url(#g)"/>' % fill if fill else ""
    body += lines % tuple(v for _, w in line for v in ("url(#g)", "%g" % w))
    return d, '<g opacity="0.550">%s</g>' % white + ('<g opacity="0.450">%s</g>' % body if state == "disabled" else body)


def tile(state, w, h, dx, dy):
    if state not in ("hover", "pressed"):
        return "", ""
    face, rim = GLASS[state]
    return lin("t", dy + .5, dy + h - .5, face) + lin("e", dy, dy + h, rim), '<rect x="%g" y="%g" width="%g" height="%g" rx="1.800" fill="url(#t)" stroke="url(#e)"/>' % (dx + .5, dy + .5, w - 1, h - 1)


def step(state, flip):
    face, rim = GLASS[state]
    d = lin("t", 17, 47, face) + lin("e", 16.5, 47.5, rim)
    shape = "M0.700 17H57.500C61.200 20.500 63.400 26 63.400 32C63.400 38 61.200 43.500 57.500 47H0.700C3.400 42.500 4.700 37.500 4.700 32C4.700 26.500 3.400 21.500 0.700 17Z"
    b = '<path d="%s" fill="url(#t)" stroke="url(#e)" stroke-linejoin="round"/><path d="M2.600 18H57C59.600 20.700 61.400 24.200 62.100 28" fill="none" stroke="#ffffff" stroke-opacity="%g"/>' % (shape, .75 if state != "pressed" else .3)
    g, s = glyph(state, 25, 39, "M24.300 25.600Q24.300 25 25 25.300L35.700 31.300Q36.400 32 35.700 32.700L25 38.700Q24.300 39 24.300 38.400ZM38 25H40Q41 25 41 26V38Q41 39 40 39H38Q37 39 37 38V26Q37 25 38 25Z")
    return svg(64, d + g, '<g transform="translate(64 0) scale(-1 1)">%s</g>' % (b + s) if flip else b + s)


def turn(state, flip):
    d, b = tile(state, 31, 31, 0, 0)
    g, s = glyph(state, 5, 25, "M6.800 9.600L14 4.800V15Z", [("M13.500 10.100A6.700 6.700 0 1 1 9.300 20.200", 3)])
    return svg(31, d + g, '<g transform="translate(31 0) scale(-1 1)">%s</g>' % (b + s) if flip else b + s)


def erase(state):
    d, b = tile(state, 31, 31, 0, 0)
    x = '<path d="M7.500 7.500L22.800 22.300M21.300 10L9.200 21.400" fill="none" stroke="%s" stroke-width="%g" stroke-linecap="round"%s/>'
    return svg(31, d, b + x % ("#ffffff", 4, ' opacity="0.500"') + x % ("#cc2222", 2.5, ' opacity="0.450"' if state == "disabled" else ""))


def zoom(state):
    d, b = tile(state, 46, 31, 0, 7.5)
    g, s = glyph(state, 12.5, 33, "M32.200 21.500H40.800L36.500 26.300Z", [("M25.900 21.500A7.400 7.400 0 1 1 11.100 21.500A7.400 7.400 0 1 1 25.900 21.500Z", 2.5), ("M18.500 19V24M16 21.500H21", 2.3), ("M12.400 27.700L9 31.200", 3.6)])
    return svg(46, d + g, b + s)


def fit(state, actual):
    d, b = tile(state, 33, 31, 0, 1)
    if actual:
        p = "M11 12H22V21H11ZM13 14V19H20V14ZM14 8H19L16.500 10.800ZM14 25H19L16.500 22.200ZM7 14V19L9.800 16.500ZM26 14V19L23.200 16.500Z"
    else:
        p = "M11 13H21.500V21H11ZM13.300 15V19H19.200V15ZM7 9H12L7 14ZM25 9V14L20 9ZM7 25V20L12 25ZM25 25H20L25 20Z"
    g, s = glyph(state, 8, 25, p, [], 1.2)
    return svg(33, d + g, (b + s).replace('fill="url(#g)"', 'fill="url(#g)" fill-rule="evenodd"').replace('fill="#ffffff" stroke="#ffffff"', 'fill="#ffffff" fill-rule="evenodd" stroke="#ffffff"'))


def write(folder):
    for s in STATES:
        end = "" if s == "normal" else "-" + s
        for name, t in (("back", arrow(s, False)), ("forward", arrow(s, True)), ("viewer-play", play(s)), ("viewer-next", step(s, False)), ("viewer-previous", step(s, True)), ("viewer-left", turn(s, False)),
                        ("viewer-right", turn(s, True)), ("viewer-delete", erase(s)), ("viewer-zoom", zoom(s)), ("viewer-fit", fit(s, False)), ("viewer-actual", fit(s, True))):
            with open("%s/koroseven-%s%s.svg" % (folder, name, end), "w") as f:
                f.write(t)


if __name__ == "__main__":
    import sys
    write(sys.argv[1])
