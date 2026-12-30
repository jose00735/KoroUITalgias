#!/usr/bin/env python3
"""Puts one icon into the first slot of the desktop.   firstslot.py APPLETSRC FILE CONTAINMENT WIDTHxHEIGHT
Plasma keeps the places as {"1920x1080": [rows, columns, address, row, column, ...]}; run this while plasmashell is stopped."""
import json, subprocess, sys

rc, name, desktop, size = sys.argv[1:]
group = ["--file", rc, "--group", "Containments", "--group", desktop, "--group", "General"]
read = lambda key: subprocess.run(["kreadconfig6", *group, "--key", key], capture_output=True, text=True).stdout.strip()
write = lambda key, value: subprocess.run(["kwriteconfig6", *group, "--key", key, "--", value], check=True)

try:
    places = json.loads(read("positions") or "{}")
    if not isinstance(places, dict):
        raise ValueError
except ValueError:
    sys.exit("The places of the icons are written in a way this does not know, so they stay.")
mine = "desktop:/" + name
for screen in {size, *places}:
    old = [str(x) for x in places.get(screen, [])]
    icons = [old[i:i + 3] for i in range(2, len(old) - 2, 3)]
    was = next((i[1:] for i in icons if i[0] == mine), None)
    if was == ["0", "0"]:
        continue
    keep = [i for i in icons if i[0] != mine]
    taken = {tuple(i[1:]) for i in keep}
    for i in keep:
        if i[1:] == ["0", "0"]:   # it moves to where the bin was, or to the next free place below
            i[1:] = was or next([str(r), "0"] for r in range(1, 999) if (str(r), "0") not in taken)
    places[screen] = [*(old[:2] or ["1", "1"]), mine, "0", "0", *(x for i in keep for x in i)]
write("positions", json.dumps(places, separators=(",", ":")))
write("sortMode", "-1")
