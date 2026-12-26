#!/usr/bin/env bash
# Takes the skin off (and off the login screen, if it was themed) and leaves the desktop like a fresh Plasma.
# Settings that are not about looks stay yours.
#   rollback.sh --mine  put back your panels, colors and wallpaper from before the skin instead
#   rollback.sh --all   also replace compiled apps with the normal packages
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); . "$here/tools/common.sh"
mine=${KOROUI_SWITCH:-}; all=0; for a in "$@"; do case $a in --mine) mine=1;; --all) all=1;; *) sed -n '2,5s/^# *//p' "$0"; exit 1;; esac; done
[ "$EUID" -ne 0 ] || die "Run this as your normal user, not root."
if [ -f "$STATE/complete" ]; then
  # The GTK helper rewrites a few of the files below, so let it finish before they are restored
  old=$(cat "$STATE/gtk-theme" 2>/dev/null || true); if [ -n "$old" ]; then set_gtk "$old"; sleep 1; fi
  font=$(cat "$STATE/gtk-font" 2>/dev/null || true); [ -z "$font" ] || gsettings set org.gnome.desktop.interface font-name "$font" 2>/dev/null || true
  [ -z "$old" ] || gsettings set org.gnome.desktop.interface gtk-theme "$old" 2>/dev/null || true
  cur=$(cat "$STATE/cursor" 2>/dev/null || true); [ -z "$cur" ] || plasma-apply-cursortheme "$cur" >/dev/null 2>&1 || true
  # Plasma writes its layout when it exits, so stop it before restoring the files
  save_pins
  stop_shell
  # Free Spotlight's Command-Space
  spot=$(sed -nE '/^\[Containments\]\[[0-9]+\]\[Applets\]\[([0-9]+)\]$/{s//\1/;h}; /^plugin=org\.cupertinosurf\.spotlight$/{x;p}' "$CFG/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null || true)
  for n in $spot; do timeout 5 "$QD" org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel.unregister plasmashell "activate widget $n" >/dev/null 2>&1 || true; done
  prefer=$(cat "$STATE/gtk-prefer" 2>/dev/null | tr -d "'" || true); [ -z "$prefer" ] || gsettings set org.gnome.desktop.interface color-scheme "$prefer" 2>/dev/null || true
  restore_keys; restore_files; restore_desktops
  systemctl --user daemon-reload 2>/dev/null || true; busctl --user call org.freedesktop.DBus / org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true
  for f in "${CONFIGS[@]}"; do
    if [ -e "$STATE/config/$f" ] || [ -L "$STATE/config/$f" ]; then rm -rf "${CFG:?}/$f"; mkdir -p "$CFG/$(dirname "$f")"; cp -a "$STATE/config/$f" "$CFG/$f"
    elif grep -qxF "$f" "$STATE/absent"; then rm -rf "${CFG:?}/$f"; fi
  done
  [ -n "$mine" ] || vanilla_files
  for p in "${PARTS[@]}"; do rm -rf "${DATA:?}/$p"; done
  rmdir "$DATA/kwin/tabbox" "$DATA/kwin/effects" "$DATA/kwin" 2>/dev/null || true
  if [ -L "$HOME/.icons/${ID}Pointer" ]; then rm "$HOME/.icons/${ID}Pointer"; rmdir "$HOME/.icons" 2>/dev/null || true; fi
  rm -rf "${CFG:?}/Kvantum/$ID" "${CFG:?}/Kvantum/${ID}Dark" "$DATA/wallpapers/$ID"; rmdir "$CFG/Kvantum" 2>/dev/null || true
  reload_kwin; sync_effects; start_shell; [ -n "$mine" ] || vanilla_live
  kept=$STATE.restored-$(date +%Y%m%d-%H%M%S); mv "$STATE" "$kept"
  if [ -n "$mine" ]; then echo "Your previous desktop is back. Log out and back in so every app picks it up."
  else echo "This is Plasma as it comes. Your settings from before the skin are kept in $kept/config"; echo "Log out and back in so every app picks it up."; fi
else echo "No desktop backup found, so there is nothing to undo there."; fi
if [ -n "${CUPERTINO_USER_ONLY:-}" ]; then exit 0; fi # KoroUITalgias asks about the system parts itself
if [ -e /var/lib/cupertino-surf ]; then echo "Restoring the login screen"; ask_once; sudo "$here/tools/login.sh" remove; fi
patched=(); for p in "${PATCHED[@]}"; do case "$(pacman -Q $p 2>/dev/null)" in *.77) patched+=($p);; esac; done
if [ $all = 1 ] && [ ${#patched[@]} -gt 0 ]; then "$here/tools/apps.sh" --restore "${patched[@]}"; exit; fi
for p in "${PATCHED[@]}"; do
  case "$(pacman -Q $p 2>/dev/null)" in *.77) echo "$p is still the patched build. It looks normal without the theme; for the original package: $here/install.sh --apps --restore"; break;; esac
done
