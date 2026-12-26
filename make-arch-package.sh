#!/usr/bin/env bash
# Builds the Arch package, artwork and skins included.   make-arch-package.sh [--install]
#   --install   install it when it is ready (asks for the password)
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
case ${1:-} in ''|--install) ;; *) sed -n '2,3s/^# //p' "$0"; exit 1;; esac
for c in magick rsvg-convert python3 gcc curl; do command -v $c >/dev/null || { echo "Missing: $c. Install: imagemagick librsvg python gcc curl" >&2; exit 1; }; done
skins/cupertino-surf/tools/fetch.sh; skins/cupertino-surf/build.py
# The Windows 7 skin is only ready made if its pictures were taken from your own disk (skins/win7/skin.sh import FOLDER)
if [ -f skins/win7/assets/theme/theme.json ]; then skins/win7/tools/wallpapers.sh || true; skins/win7/build.py; fi
cd packaging/arch; makepkg -f -d
f=$PWD/$(ls -t korouitalgias-*.pkg.tar.* | head -1); echo "Package: $f"
if [ "${1:-}" = --install ]; then sudo pacman -U "$f"; else echo "Install it with: sudo pacman -U $f"; fi
