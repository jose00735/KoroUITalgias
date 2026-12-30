#!/usr/bin/env bash
# install.sh            save the current desktop and apply the Windows 7 skin for your user
# install.sh --update   apply a newer build without resetting your taskbar
# install.sh --login    also the login screen (asks for the password)
# Undo everything with ./rollback.sh
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); . "$here/tools/common.sh"
login=0; reset=--resetLayout; for a in "$@"; do case $a in --login) login=1;; --update) reset=;; *) sed -n '2,5s/^# //p' "$0"; exit 1;; esac; done
[ "$EUID" -ne 0 ] || die "Run this as your normal user, not root."
built || die "Nothing built yet. Run ./build.py first."
for c in plasma-apply-lookandfeel kwriteconfig6 kvantummanager; do command -v $c >/dev/null || die "Missing: $c"; done
[ $login = 0 ] || ask_once
# 1. Save. An existing copy is kept, so installing twice never loses the original setup
if [ ! -f "$STATE/complete" ]; then
  rm -rf "$STATE/config"; mkdir -p "$STATE/config"; : > "$STATE/absent"
  for f in "${CONFIGS[@]}"; do
    if [ -e "$CFG/$f" ] || [ -L "$CFG/$f" ]; then mkdir -p "$STATE/config/$(dirname "$f")"; cp -a "$CFG/$f" "$STATE/config/$f"; else echo "$f" >> "$STATE/absent"; fi
  done
  gtk_theme > "$STATE/gtk-theme" || true
  gsettings get org.gnome.desktop.interface font-name > "$STATE/gtk-font" 2>/dev/null || true
  touch "$STATE/complete"; echo "Saved your current settings in $STATE"
fi
save_cursor
# 2. Copy
mkdir -p "$DATA" "$CFG/Kvantum"
for p in "${PARTS[@]}"; do rm -rf "${DATA:?}/$p"; mkdir -p "$DATA/$(dirname "$p")"; cp -r "$here/dist/$p" "$DATA/$p"; echo "$p"; done > "$STATE/parts"
rm -rf "${CFG:?}/Kvantum/$ID"; cp -r "$here/dist/Kvantum/$ID" "$CFG/Kvantum/"
fc-cache "$DATA/fonts" 2>/dev/null || true
# 3. Apply
kwriteconfig6 --file Kvantum/kvantum.kvconfig --group General --key theme "$ID"
kwriteconfig6 --file auroraerc --group "$ID" --key BorderSize 3
k() { kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 "$@"; }
k --key ButtonsOnLeft M; k --key ButtonsOnRight IAX; k --key BorderSize Normal; k --type bool --key BorderSizeAuto false
plasma-apply-lookandfeel -a "$LNF" $reset
kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle kvantum
kwriteconfig6 --file kdeglobals --group Icons --key Theme "$ID"
kwriteconfig6 --file plasmarc --group Theme --key name "$ID"
# KWin only reads a frame again when its name changes, so an update takes it off for a moment
[ -n "$reset" ] || { k --key library org.kde.breeze; k --key theme Breeze; reload_kwin; sleep .5; }
k --key library "$(frame_engine)"; k --key theme "__aurorae__svg__$ID"
if [ -n "$(fc-list 'Segoe UI')" ]; then
  for f in font menuFont toolBarFont; do kwriteconfig6 --file kdeglobals --group General --key $f "Segoe UI,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"; done
  kwriteconfig6 --file kdeglobals --group General --key smallestReadableFont "Segoe UI,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
  kwriteconfig6 --file kdeglobals --group WM --key activeFont "Segoe UI,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
  gsettings set org.gnome.desktop.interface font-name "Segoe UI 9" 2>/dev/null || true
fi
[ -z "$(fc-list Consolas)" ] || kwriteconfig6 --file kdeglobals --group General --key fixed "Consolas,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
plasma-apply-colorscheme "$ID" >/dev/null || true
if [ -n "$reset" ]; then
  wall=$DATA/wallpapers/$ID-4k/contents/images/3840x2400.jpg; [ -e "$wall" ] || wall=$(ls "$DATA/wallpapers/$ID-img0"/contents/images/* 2>/dev/null | head -1 || true)
  [ -z "$wall" ] || plasma-apply-wallpaperimage "$wall" >/dev/null || true
fi
apply_gtk; apply_feel; apply_apps
if [ $login = 1 ]; then sudo SKIN_DIR="$here" SKIN_ID=$ID SKIN_FONT="Segoe UI" "$mac/tools/login.sh" install; fi
# plasmashell only sees new fonts after a restart
where=$(desktop_size); stop_shell; quiet_tray; recycle_bin "$where"; start_shell
shell_script "$here/tools/bar.js" >/dev/null || true
[ -z "$reset" ] || load_pins
cp "$here/dist/build" "$STATE/build"
echo "Windows 7 applied. Open programs pick up everything when you start them again."
