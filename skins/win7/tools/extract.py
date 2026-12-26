#!/usr/bin/env python3
"""Takes the look of Windows 7 out of a Windows 7 disk of yours, into assets/. It only reads.

    extract.py FOLDER     where the disk is mounted (the folder that contains "Windows"), for example with
                          Paleontologist: paleontologist mount -background "Windows 7.vmdk"

What comes out: every picture of the Aero theme with its margins and colors (theme/), icons and pictures of the system
files (icons/, pictures/), pointers, sounds, wallpapers and fonts. All of it is Microsoft's: it stays on this computer.
"""
import json, os, re, shutil, struct, sys, zlib
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = HERE + "/assets"


def png(w, h, rgba):
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    raw = b"".join(b"\0" + rgba[4 * w * y:4 * w * (y + 1)] for y in range(h))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")


def write(path, data):
    path = OUT + "/" + path
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


# ---- Programs carry their pictures as resources: a tree of type, name, language
def resources(data):
    pe = struct.unpack_from("<I", data, 0x3C)[0]
    count, optional = struct.unpack_from("<H", data, pe + 6)[0], struct.unpack_from("<H", data, pe + 20)[0]
    wide = struct.unpack_from("<H", data, pe + 24)[0] == 0x20B
    root = struct.unpack_from("<I", data, pe + 24 + (112 if wide else 96) + 16)[0]
    sections = [struct.unpack_from("<8sIIII", data, pe + 24 + optional + 40 * i) for i in range(count)]

    def place(rva):
        for _, vsize, start, size, at in sections:
            if start <= rva < start + max(vsize, size):
                return rva - start + at
        raise ValueError("outside the file")
    base = place(root)

    def walk(at, path):
        names, ids = struct.unpack_from("<HH", data, base + at + 12)
        for i in range(names + ids):
            key, to = struct.unpack_from("<II", data, base + at + 16 + 8 * i)
            if key >> 31:
                q = base + (key & 0x7FFFFFFF)
                key = data[q + 2:q + 2 + 2 * struct.unpack_from("<H", data, q)[0]].decode("utf-16le", "replace")
            if to >> 31:
                yield from walk(to & 0x7FFFFFFF, path + [key])
            else:
                rva, size = struct.unpack_from("<II", data, base + to)
                p = place(rva)
                yield path + [key], data[p:p + size]
    return list(walk(0, [])) if root else []


def dib(b, icon=False):
    """A bitmap without its file header -> (width, height, RGBA)"""
    size, w, h, _, bits, packed = struct.unpack_from("<IiiHHI", b, 0)
    if size == 12:
        w, h, _, bits = struct.unpack_from("<HHHH", b, 4)
        packed = 0
    down = h < 0
    h = abs(h) // (2 if icon else 1)
    if packed not in (0, 3) or bits not in (1, 4, 8, 16, 24, 32) or not 0 < w <= 8192 or not 0 < h <= 8192:
        raise ValueError("unknown bitmap")
    used = struct.unpack_from("<I", b, 32)[0] if size >= 40 else 0
    colors = (used or 1 << bits) if bits <= 8 else 0
    step = 3 if size == 12 else 4
    at = size + (12 if packed == 3 and size == 40 else 0)
    palette = [bytes((b[at + step * i + 2], b[at + step * i + 1], b[at + step * i], 255)) for i in range(colors)]
    at += step * colors
    row = (w * bits + 31) // 32 * 4
    lines, alpha = [], False
    for y in range(h):
        r = b[at + row * y:at + row * (y + 1)]
        if bits == 32:
            line = bytearray(4 * w)
            line[0::4], line[1::4], line[2::4], line[3::4] = r[2:4 * w:4], r[1:4 * w:4], r[0:4 * w:4], r[3:4 * w:4]
            alpha = alpha or any(line[3::4])
        elif bits == 24:
            line = bytearray(b"\xff" * (4 * w))
            line[0::4], line[1::4], line[2::4] = r[2:3 * w:3], r[1:3 * w:3], r[0:3 * w:3]
        elif bits == 16:
            line = bytearray()
            for (v,) in struct.iter_unpack("<H", r[:2 * w]):
                line += bytes(((v >> 10 & 31) * 255 // 31, (v >> 5 & 31) * 255 // 31, (v & 31) * 255 // 31, 255))
        elif bits == 8:
            line = bytearray(b"".join(palette[v] if v < len(palette) else b"\0\0\0\xff" for v in r[:w]))
        else:
            line = bytearray()
            for x in range(w):
                v = r[x * bits // 8] >> (8 - bits - x * bits % 8) & ((1 << bits) - 1)
                line += palette[v] if v < len(palette) else b"\0\0\0\xff"
        lines.append(line)
    if bits == 32 and not alpha:
        for line in lines:
            line[3::4] = b"\xff" * w
    if icon and not (bits == 32 and alpha):
        mask, mrow = at + row * h, (w + 31) // 32 * 4
        for y, line in enumerate(lines):
            for x in range(w):
                if b[mask + mrow * y + x // 8] >> (7 - x % 8) & 1:
                    line[4 * x + 3] = 0
    return w, h, b"".join(lines if down else reversed(lines)), bits == 32 and alpha


def straight(rgba):
    """Pictures for the screen carry colors multiplied by their opacity; undo that if it is so"""
    p = memoryview(rgba)
    if any(p[i] > p[i + 3] or p[i + 1] > p[i + 3] or p[i + 2] > p[i + 3] for i in range(0, len(p), 4)):
        return rgba
    out = bytearray(rgba)
    for i in range(0, len(out), 4):
        a = out[i + 3]
        if 0 < a < 255:
            out[i], out[i + 1], out[i + 2] = (min(255, out[i + k] * 255 // a) for k in range(3))
    return bytes(out)


def programs(job):
    """Icons, bitmaps, pictures and layouts of one file"""
    source, name = job
    try:
        found = resources(open(source, "rb").read())
    except (OSError, ValueError, struct.error, StopIteration) as e:
        return name, {"problem": str(e)}
    count = dict(icons=0, pictures=0, layouts=0)
    single = {p[1]: b for p, b in found if p[0] == 3}
    for p, b in found:
        try:
            if p[0] == 14:  # a group: the same icon in several sizes and depths
                best = {}
                for i in range(struct.unpack_from("<H", b, 4)[0]):
                    w, h, _, _, _, bits, _, number = struct.unpack_from("<BBBBHHIH", b, 6 + 14 * i)
                    w = w or 256
                    if number in single and bits >= best.get(w, (0,))[0]:
                        best[w] = (bits, number)
                for w, (_, number) in best.items():
                    data = single[number]
                    if data[:4] != b"\x89PNG":
                        iw, ih, rgba, _ = dib(data, True)
                        data = png(iw, ih, rgba)
                    write("icons/%s/%s/%d.png" % (name, p[1], w), data)
                count["icons"] += 1
            elif p[0] == 2:
                w, h, rgba, alpha = dib(b)
                write("pictures/%s/bitmap-%s.png" % (name, p[1]), png(w, h, straight(rgba) if alpha else rgba))
                count["pictures"] += 1
            elif isinstance(p[0], str) or p[0] == 23:
                kind = "png" if b[:4] == b"\x89PNG" else "jpg" if b[:3] == b"\xff\xd8\xff" else "gif" if b[:4] == b"GIF8" else "bmp" if b[:2] == b"BM" else "wav" if b[:4] == b"RIFF" else None
                if kind:
                    write("pictures/%s/%s-%s.%s" % (name, str(p[0]).lower(), re.sub(r"[^\w.-]", "_", str(p[1])), kind), b)
                    count["pictures"] += 1
                elif "UIFILE" in str(p[0]) or (p[0] == 23 and b.lstrip()[:1] == b"<"):
                    write("layouts/%s/%s-%s.txt" % (name, str(p[0]).lower(), re.sub(r"[^\w.-]", "_", str(p[1]))), b)
                    count["layouts"] += 1
        except (ValueError, struct.error, IndexError):
            pass  # a format nobody needs here
    return name, count


# ---- The theme file: pictures, and for every part of every control its margins, colors and pictures
PROPERTY = {2201: "transparent", 2203: "autosize", 2204: "borderonly", 2205: "composited", 2213: "mirror", 2401: "frames", 2402: "alpha", 2403: "border",
            2404: "roundwidth", 2405: "roundheight", 2412: "progress-chunk", 2413: "progress-space", 2431: "glyph-index",
            3001: "image", 3002: "image1", 3003: "image2", 3004: "image3", 3005: "image4", 3006: "image5", 3007: "stock", 3008: "glyph", 3401: "offset",
            3402: "shadow-offset", 3403: "minsize", 3404: "minsize1", 3405: "minsize2", 3406: "minsize3", 3407: "minsize4", 3408: "minsize5", 3409: "normalsize",
            3601: "sizing", 3602: "content", 3603: "caption", 3801: "bordercolor", 3802: "fillcolor", 3803: "textcolor", 3804: "edgelight", 3805: "edgehighlight",
            3806: "edgeshadow", 3807: "edgedkshadow", 3808: "edgefill", 3809: "transparentcolor", 3810: "gradient1", 3811: "gradient2", 3812: "gradient3",
            3813: "gradient4", 3814: "gradient5", 3815: "shadowcolor", 3816: "glowcolor", 3817: "textbordercolor", 3818: "textshadowcolor", 3820: "glyphcolor",
            4001: "background", 4002: "bordertype", 4003: "filltype", 4004: "sizingtype", 4005: "halign", 4006: "contentalign", 4007: "valign", 4010: "shadowtype",
            4011: "layout", 4012: "glyphtype", 4013: "select", 210: "font", 8002: "atlas"}


def theme(source):
    found = resources(open(source, "rb").read())
    images, streams, classes, table = {}, {}, [], b""
    for p, b in found:
        if p[0] == "IMAGE":
            images[p[1]] = b
        elif p[0] == "STREAM":
            streams[p[1]] = b
        elif p[0] == "VARIANT":
            table = b
        elif p[0] == "CMAP":
            i = 0
            while i + 1 < len(b):
                j = i
                while j + 1 < len(b) and b[j:j + 2] != b"\0\0":
                    j += 2
                classes.append(b[i:j].decode("utf-16le"))
                i = (j + 2 + 7) // 8 * 8
    for n, b in images.items():
        write("theme/images/%s.png" % n, b)
    for n, b in streams.items():
        write("theme/images/stream-%s.png" % n, b)
    parts, o = {}, 0
    while o + 32 <= len(table):
        name, kind, cls, part, state, short, _, size = struct.unpack_from("<8i", table, o)
        o += 32
        value = short
        if short == 0:
            raw = table[o:o + max(0, size)]
            o = (o + max(0, size) + 7) // 8 * 8
            if kind == 201:
                value = raw.decode("utf-16le", "replace").rstrip("\0")
            elif len(raw) % 4 == 0 and raw:
                value = list(struct.unpack("<%di" % (len(raw) // 4), raw))
                value = value[0] if len(value) == 1 else value
            else:
                value = raw.hex()
        if kind == 204 and isinstance(value, int):
            value = "#%02x%02x%02x" % (value & 255, value >> 8 & 255, value >> 16 & 255)
        where = "%s/%d" % (classes[cls] if cls < len(classes) else cls, part) + ("/%d" % state if state else "")
        parts.setdefault(where, {})[PROPERTY.get(name, str(name))] = value
    write("theme/theme.json", json.dumps({"classes": classes, "parts": parts}, indent=0).encode())
    # The window frame is one picture; cut it up (names worked out in Kororythm's SkinLab)
    names = {3: "max", 4: "max-inactive", 5: "min", 6: "min-inactive", 7: "close", 8: "close-inactive", 9: "close-alone", 10: "close-alone-inactive", 11: "glow-close",
             12: "glyph-close-96", 13: "glyph-close-120", 14: "glyph-close-144", 15: "glyph-close-192", 16: "glow", 17: "glyph-help-96", 18: "glyph-help-120", 19: "glyph-help-144", 20: "glyph-help-192",
             21: "glyph-max-96", 22: "glyph-max-120", 23: "glyph-max-144", 24: "glyph-max-192", 25: "glyph-min-96", 26: "glyph-min-120", 27: "glyph-min-144", 28: "glyph-min-192",
             29: "glyph-restore-96", 30: "glyph-restore-120", 31: "glyph-restore-144", 32: "glyph-restore-192", 34: "glass-side", 40: "glass-reflection"}
    frame = {"names": {str(k): v for k, v in names.items()}, "parts": {k.split("/")[1]: v for k, v in parts.items() if k.startswith("DWMWindow/") and "atlas" in v}}
    write("theme/frame.json", json.dumps(frame, indent=1).encode())
    return len(images) + len(streams), len(parts)


def find(root, *names):
    """A path below root, whatever its capitals"""
    at = root
    for n in names:
        try:
            at += "/" + next(x for x in os.listdir(at) if x.lower() == n.lower())
        except (OSError, StopIteration):
            return None
    return at


def copy(source, to, keep):
    n = 0
    for folder, _, files in os.walk(source or "/nonexistent"):
        for f in files:
            if keep(f.lower()):
                part = os.path.relpath(folder, source)
                write(os.path.normpath("%s/%s/%s" % (to, "" if part == "." else part, f)), open(folder + "/" + f, "rb").read())
                n += 1
    return n


def glass(root):
    """The glass color each user had, straight from their registry file"""
    for user in sorted(os.listdir(find(root, "Users") or "/nonexistent")) if find(root, "Users") else []:
        f = find(root, "Users", user, "NTUSER.DAT")
        if not f or user.lower() in ("default", "public", "default user", "all users"):
            continue
        b, got = open(f, "rb").read(), {}
        for key in ("ColorizationColor", "ColorizationAfterglow", "ColorizationColorBalance", "ColorizationAfterglowBalance", "ColorizationBlurBalance", "ColorizationGlassReflectionIntensity"):
            for m in re.finditer(rb"vk" + struct.pack("<H", len(key)) + rb"\x04\x00\x00\x80(.{4})\x04\x00\x00\x00.{4}" + key.encode(), b, re.S):
                got[key] = struct.unpack("<I", m[1])[0]
        if "ColorizationColor" in got:
            return dict(got, user=user)
    return {"ColorizationColor": 0x6B74B8FC, "ColorizationAfterglow": 0x6B74B8FC, "ColorizationColorBalance": 8, "ColorizationAfterglowBalance": 43, "ColorizationBlurBalance": 49, "user": ""}


def main(root):
    windows = find(root, "Windows")
    aero = find(root, "Windows", "Resources", "Themes", "Aero", "aero.msstyles")
    if not aero:
        sys.exit("%s is not the main folder of a Windows 7 disk." % root)
    system = find(windows, "System32")
    print("Theme: %d pictures, %d parts" % theme(aero), flush=True)
    write("theme/glass.json", json.dumps(glass(root), indent=1).encode())
    jobs = [(find(windows, "explorer.exe"), "explorer"), (find(windows, "Resources", "Themes", "Aero", "Shell", "NormalColor", "shellstyle.dll"), "shellstyle"),
            (find(windows, "Branding", "Basebrd", "basebrd.dll"), "basebrd"), (find(windows, "Branding", "ShellBrd", "shellbrd.dll"), "shellbrd"),
            (find(root, "Program Files", "Windows Photo Viewer", "PhotoViewer.dll"), "photoviewer"), (find(root, "Program Files", "Windows Media Player", "wmplayer.exe"), "wmplayer")]
    for n in ("imageres imagesp1 shell32 explorerframe authui themeui themecpl ddores mmcndmgr netshell wmploc pnidui stobject batmeter ActionCenter ActionCenterCPL SndVolSSO accessibilitycpl "
              "ieframe setupapi zipfldr netcenter powercpl usercpl fontext SyncCenter wucltux Display mmsys.cpl main.cpl timedate.cpl appwiz.cpl intl.cpl sysdm.cpl inetcpl.cpl firewallcontrolpanel "
              "DeviceCenter recovery systemcpl VaultCpl autoplay taskbarcpl sud gameux notepad.exe calc.exe mspaint.exe cmd.exe SnippingTool.exe StikyNot.exe taskmgr.exe mstsc.exe magnify.exe "
              "dfrgui.exe cleanmgr.exe charmap.exe regedit.exe control.exe mmc.exe osk.exe SoundRecorder.exe wmpdxm msctf DWM.exe uDWM comres compstui prnfldr werconcpl HelpPane.exe").split():
        f = find(system, n if "." in n else n + ".dll") or find(windows, n)
        if f:
            jobs.append((f, re.sub(r"\.(exe|cpl)$", "", n).lower()))
    report = {}
    with ProcessPoolExecutor(6) as pool:
        for name, count in pool.map(programs, [j for j in jobs if j[0]]):
            report[name] = count
    print("System files: %d icons, %d pictures, %d layouts from %d files" % (*(sum(c.get(k, 0) for c in report.values()) for k in ("icons", "pictures", "layouts")), len(report)), flush=True)
    print("Pointers: %d" % copy(find(windows, "Cursors"), "cursors", lambda f: f.endswith((".cur", ".ani"))))
    print("Sounds: %d" % copy(find(windows, "Media"), "sounds", lambda f: f.endswith(".wav")))
    print("Wallpapers: %d" % copy(find(windows, "Web", "Wallpaper"), "wallpapers", lambda f: f.endswith((".jpg", ".png"))))
    print("User pictures: %d" % copy(find(root, "ProgramData", "Microsoft", "User Account Pictures"), "users", lambda f: f.endswith(".bmp")))
    print("Fonts: %d" % copy(find(windows, "Fonts"), "fonts", lambda f: re.match(r"(segoeui|segoepr|segoesc|lucon|consola|marlett)\w*\.ttf$", f)))
    write("contents.json", json.dumps(report, indent=1).encode())


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    if os.path.isdir(OUT + "/theme"):
        shutil.rmtree(OUT)
    main(os.path.abspath(sys.argv[1]))
