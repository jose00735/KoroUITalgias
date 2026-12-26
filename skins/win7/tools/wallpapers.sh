#!/usr/bin/env bash
# The Windows 7 wallpaper and login picture redrawn in 4K by maxik34 (Project_7, CC-BY-4.0). Checked against known sums.
set -euo pipefail
d=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)/assets/wallpapers-4k; mkdir -p "$d"
url=https://raw.githubusercontent.com/maxik34/Project_7/5e1e88426ef22e6198bf58c2cdc126c34d272614/wallpapers/png
while read -r sum name; do
  [ ! -f "$d/$name" ] || ! echo "$sum  $d/$name" | sha256sum -c --status || continue
  echo "Downloading $name"
  if curl -sSfL --max-time 300 -o "$d/$name.part" "$url/$name" && echo "$sum  $d/$name.part" | sha256sum -c --status; then mv "$d/$name.part" "$d/$name"; else rm -f "$d/$name.part"; echo "$name could not be downloaded; the picture from the disk is used." >&2; fi
done <<'L'
b94cc790f0794d8f3240c3bd543884d501a53e82c989210332330fdda1b05526 win7-4k.png
7f5e5b1281a1c4f910649cfc6c522bdc1bca47849f0f655c516eee7eced9ad33 logon7-4k.png
L
