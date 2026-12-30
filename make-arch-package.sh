#!/usr/bin/env bash
# Builds the Arch package, artwork and skins included.   make-arch-package.sh [--assets FILE] [--install]
#   --assets FILE   take the artwork from a file of "koroui assets export" instead of downloading it
#   --install       install it when it is ready (asks for the password)
set -euo pipefail
from=$PWD; cd "$(dirname "$(readlink -f "$0")")"
pack= install=0
while [ $# -gt 0 ]; do case $1 in --assets) pack=$(cd "$from"; realpath -e "${2:?which file?}"); shift 2;; --install) install=1; shift;; *) sed -n "2,4s/^# //p" make-arch-package.sh; exit 1;; esac; done
for c in magick rsvg-convert python3 gcc curl; do command -v $c >/dev/null || { echo "Missing: $c. Install: imagemagick librsvg python gcc curl" >&2; exit 1; }; done
[ -z "$pack" ] || tools/koroui assets import "$pack" --no-build
skins/cupertino-surf/tools/fetch.sh; skins/cupertino-surf/build.py
# The Windows 7 skin is only ready made if its pictures were taken from your own disk (skins/win7/skin.sh import FOLDER)
if [ -f skins/win7/assets/theme/theme.json ]; then skins/win7/tools/wallpapers.sh || true; skins/win7/build.py; fi
cd packaging/arch; makepkg -f -d
f=$PWD/$(ls -t korouitalgias-*.pkg.tar.* | head -1); echo "Package: $f"
if [ $install = 1 ]; then sudo pacman -U "$f"; else echo "Install it with: sudo pacman -U $f"; fi
