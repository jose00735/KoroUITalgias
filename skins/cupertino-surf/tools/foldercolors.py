"""Folders in the colors of Dolphin's "Set Folder Icon" menu, tinted from the skin's own folder. Without these the icon loader
falls back from folder-red to folder, and every color looks the same."""
import os, subprocess
from concurrent.futures import ThreadPoolExecutor

# name: hue in degrees, saturation and brightness in percent of the original. No hue: gray
COLORS = {"red": (2, 175, 84), "orange": (28, 190, 94), "yellow": (49, 185, 104), "green": (118, 120, 84), "cyan": (182, 145, 92), "blue": (212, 165, 88),
          "violet": (270, 135, 82), "magenta": (322, 150, 86), "brown": (26, 85, 66), "grey": (None, 0, 88), "black": (None, 0, 42)}


def tint(places, hue, natural=(), strength=1):
    """places: the folder with the sizes (icons/THEME/places). hue: that of the skin's own folder.
    natural: colors that already look like it. strength: less than 1 for a folder that is colorful already"""
    jobs = []
    for size in sorted(os.listdir(places)):
        plain = "%s/%s/folder.png" % (places, size)
        if not os.path.exists(plain):
            continue
        for name, (h, s, l) in COLORS.items():
            out = "%s/%s/folder-%s.png" % (places, size, name)
            if os.path.lexists(out):
                os.unlink(out)
            if name in natural:
                os.symlink("folder.png", out)
            else:
                jobs.append(["magick", plain, "-modulate", "%d,%d,%.1f" % (l, s * strength, 100 if h is None else 100 + ((h - hue + 180) % 360 - 180) / 1.8), "-strip", "PNG32:" + out])
    with ThreadPoolExecutor(6) as ex:
        list(ex.map(lambda j: subprocess.run(j, check=True), jobs))
