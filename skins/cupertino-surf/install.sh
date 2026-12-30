#!/usr/bin/env bash
# install.sh --all      everything in one go: missing packages, theme, GTK, login screen and compiled apps.
#                       Keeps your panels if the theme is already installed
# install.sh            install and apply the theme for your user
# install.sh --update   apply a newer build without resetting your panels, also to the login screen and compiled apps
#                       if you had those
# install.sh --apps     compile Finder, Terminal, Preview and login screen versions of the KDE apps
#                       (add names to pick some, --restore for the normal ones), and the lock screen
# install.sh --mode     light, dark or toggle
# install.sh --login    also theme the login screen (asks for sudo)
# install.sh --gtk      only GTK apps; leaves your panels and everything else alone
# Undo everything with ./rollback.sh
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); . "$here/tools/common.sh"
if [ "${1:-}" = --all ]; then
  [ $# -eq 1 ] || die "Use --all on its own."
  [ "$EUID" -ne 0 ] || die "Run this as your normal user, not root. It asks for sudo when needed."
  ask_once; need_packages
  [ -f "$here/dist/plasma/look-and-feel/$LNF/metadata.json" ] || { "$here/tools/fetch.sh"; "$here/build.py"; }
  mode=(); [ ! -f "$STATE/complete" ] || mode=(--update)
  CUPERTINO_ALL=1 "$here/install.sh" "${mode[@]}" --login
  sudo "$here/tools/glass.sh" install || true; refresh_frame
  exec "$here/tools/apps.sh"
fi
if [ "${1:-}" = --mode ]; then shift; exec "$here/tools/mode.sh" "$@"; fi
if [ "${1:-}" = --apps ]; then shift; exec "$here/tools/apps.sh" "$@"; fi
login=0; gtk=0; update=0; reset=--resetLayout; for a in "$@"; do case $a in --login) login=1;; --gtk) gtk=1;; --update) reset=; update=1;; *) sed -n '2,12s/^# //p' "$0"; exit 1;; esac; done
[ "$EUID" -ne 0 ] || die "Run this as your normal user, not root."
# An update also refreshes the login screen if it is ours and differs
if [ $update = 1 ] && [ -z "${CUPERTINO_USER_ONLY:-}" ] && [ -e /var/lib/cupertino-surf ] && ! diff -rq -x background "$here/dist/login" /usr/share/cupertino-surf-login >/dev/null 2>&1; then login=1; fi
[ $login = 0 ] || ask_once
[ -f "$here/dist/themes/$ID/gtk-4.0/gtk.css" ] && [ -f "$here/dist/plasma/look-and-feel/$LNF/metadata.json" ] || die "Nothing built yet. Run ./build.py first."
for c in plasma-apply-lookandfeel kwriteconfig6 kvantummanager; do command -v $c >/dev/null || die "Missing: $c"; done

mode=$(theme_mode) # an update keeps the dark version if that is in use
# 1. Back up first. An existing backup is kept, so installing twice never loses the original setup.
if [ ! -f "$STATE/complete" ]; then
  rm -rf "$STATE/config"; mkdir -p "$STATE/config"; : > "$STATE/absent"
  for f in "${CONFIGS[@]}"; do
    if [ -e "$CFG/$f" ] || [ -L "$CFG/$f" ]; then mkdir -p "$STATE/config/$(dirname "$f")"; cp -a "$CFG/$f" "$STATE/config/$f"; else echo "$f" >> "$STATE/absent"; fi
  done
  gtk_theme > "$STATE/gtk-theme" || true
  touch "$STATE/complete"; echo "Backed up your current settings to $STATE"
fi
old_wall=$(grep -hm1 '^Image=' "$STATE/config/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null | cut -d= -f2- || true)

if [ $gtk = 1 ]; then
  [ $login = 0 ] || die "Use --gtk on its own."
  rm -rf "${DATA:?}/themes/$ID" "${DATA:?}/themes/${ID}Dark"; mkdir -p "$DATA/themes"; cp -r "$here/dist/themes/$ID" "$here/dist/themes/${ID}Dark" "$DATA/themes/"; apply_gtk; [ "$mode" = light ] || apply_mode dark
  echo "GTK theme applied. Restart open GTK apps to see it."; exit 0
fi

if [ ! -f "$STATE/panels-before" ]; then cp "$CFG/plasma-org.kde.plasma.desktop-appletsrc" "$STATE/panels-before" 2>/dev/null || true; fi
save_cursor  # before our own is applied
# 2. Copy the theme
mkdir -p "$DATA" "$CFG/Kvantum"
for p in "${PARTS[@]}"; do rm -rf "${DATA:?}/$p"; mkdir -p "$DATA/$(dirname "$p")"; cp -r "$here/dist/$p" "$DATA/$p"; done
rm -rf "$CFG/Kvantum/$ID"; cp -r "$here/dist/Kvantum/$ID" "$CFG/Kvantum/"; rm -rf "$CFG/Kvantum/${ID}Dark"; cp -r "$here/dist/Kvantum/${ID}Dark" "$CFG/Kvantum/"

# 3. Apply it
kwriteconfig6 --file Kvantum/kvantum.kvconfig --group General --key theme "$ID"
kwriteconfig6 --file auroraerc --group "$ID" --key BorderSize 0
k() { kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 "$@"; }
k --key ButtonsOnLeft XIA; k --key ButtonsOnRight ""; k --key BorderSize None; k --type bool --key BorderSizeAuto false
plasma-apply-lookandfeel -a "$LNF" $reset
# Explicit user settings from an earlier theme would win over the package, so set these too
kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle kvantum
kwriteconfig6 --file kdeglobals --group Icons --key Theme "$ID"
kwriteconfig6 --file plasmarc --group Theme --key name "$ID"
k --key library "$(frame_engine)"; k --key theme "__aurorae__svg__$ID"
# Lucida Grande if you have it installed, otherwise Inter, written in the format Qt 6 expects
font=Inter; [ -z "$(fc-list 'Lucida Grande')" ] || font="Lucida Grande"
if [ -n "$(fc-list "$font")" ]; then
  for f in font menuFont toolBarFont; do kwriteconfig6 --file kdeglobals --group General --key $f "$font,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"; done
  kwriteconfig6 --file kdeglobals --group General --key smallestReadableFont "$font,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
  kwriteconfig6 --file kdeglobals --group WM --key activeFont "$font,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
fi
plasma-apply-colorscheme "$ID" >/dev/null || true
if [ -n "$reset" ] || ls "$here"/assets/drop-in/wallpaper.* >/dev/null 2>&1; then
wall=$(ls "$here"/assets/drop-in/wallpaper.* 2>/dev/null | head -1 || true)
if [ -n "$wall" ]; then mkdir -p "$DATA/wallpapers/$ID"; cp "$wall" "$DATA/wallpapers/$ID/"; wall="$DATA/wallpapers/$ID/$(basename "$wall")"; else
  # The Mac wallpaper from your own Pictures folder, if it is there; otherwise yours stays
  pics=$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")
  wall=$(find -L "$pics" "$HOME/Pictures" -maxdepth 1 -type f -iregex '.*/\(aurora\|mavericks\|wave\)\.\(jpe?g\|png\|webp\)' 2>/dev/null | sort | head -1 || true)
  [ -n "$wall" ] || wall=${old_wall#file://}
fi
[ -e "$wall" ] && plasma-apply-wallpaperimage "$wall" >/dev/null || true
fi
apply_gtk; apply_feel; apply_apps; [ "$mode" = light ] || apply_mode dark; if [ -n "$reset" ]; then stop_shell; start_shell; else apply_clock; apply_panels; fi; apply_desktop; [ -z "$reset" ] || load_pins
echo "Theme applied. Log out and back in so every app picks it up."

# 4. Login screen
if [ $login = 1 ]; then ask_once; sudo "$here/tools/login.sh" install; elif [ -e /var/lib/cupertino-surf ]; then echo "Login screen is up to date."; else echo "Login screen not changed. To theme it too: ./install.sh --login"; fi
echo "To undo everything: $here/rollback.sh"
# 5. Compiled apps
[ ! -f "$here/dist/build" ] || cp "$here/dist/build" "$STATE/build"
if [ $update = 1 ] && [ -z "${CUPERTINO_ALL:-}${CUPERTINO_USER_ONLY:-}" ]; then exec "$here/tools/apps.sh" --update; fi
