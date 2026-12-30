#!/usr/bin/env bash
# Takes the skin off and leaves the desktop like a fresh Plasma. Settings that are not about looks stay yours.
#   --mine   put back your panels, colors and wallpaper from before the skin instead
#   --all    also the login screen
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); . "$here/tools/common.sh"
mine=${KOROUI_SWITCH:-}; all=0; for a in "$@"; do case $a in --mine) mine=1;; --all) all=1;; *) sed -n '2,4s/^# *//p' "$0"; exit 1;; esac; done
[ "$EUID" -ne 0 ] || die "Run this as your normal user, not root."
if [ -f "$STATE/complete" ]; then
  old=$(cat "$STATE/gtk-theme" 2>/dev/null || true); if [ -n "$old" ]; then set_gtk "$old"; sleep 1; fi
  font=$(cat "$STATE/gtk-font" 2>/dev/null | tr -d "'" || true); [ -z "$font" ] || gsettings set org.gnome.desktop.interface font-name "$font" 2>/dev/null || true
  cur=$(cat "$STATE/cursor" 2>/dev/null || true); [ -z "$cur" ] || plasma-apply-cursortheme "$cur" >/dev/null 2>&1 || true
  # Plasma writes its layout when it exits, so stop it before restoring the files
  save_pins
  stop_shell
  free_search org.koroui.seven.search
  restore_keys; restore_files; restore_desktops; no_recycle_bin
  systemctl --user daemon-reload 2>/dev/null || true   # the volume pop-up of the next skin, not of this one
  busctl --user call org.freedesktop.DBus / org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true
  for f in "${CONFIGS[@]}"; do
    if [ -e "$STATE/config/$f" ] || [ -L "$STATE/config/$f" ]; then rm -rf "${CFG:?}/$f"; mkdir -p "$CFG/$(dirname "$f")"; cp -a "$STATE/config/$f" "$CFG/$f"
    elif grep -qxF "$f" "$STATE/absent"; then rm -rf "${CFG:?}/$f"; fi
  done
  [ -n "$mine" ] || vanilla_files
  while IFS= read -r p; do [ -z "$p" ] || rm -rf "${DATA:?}/$p"; done < "$STATE/parts"
  rmdir "$DATA/kwin/tabbox" "$DATA/kwin/effects" "$DATA/kwin" "$DATA/koroui-seven/controlpanel" "$DATA/koroui-seven" 2>/dev/null || true
  if [ -L "$HOME/.icons/${ID}Pointer" ]; then rm "$HOME/.icons/${ID}Pointer"; rmdir "$HOME/.icons" 2>/dev/null || true; fi
  rm -rf "${CFG:?}/Kvantum/$ID"; rmdir "$CFG/Kvantum" 2>/dev/null || true
  fc-cache "$DATA/fonts" 2>/dev/null || true
  reload_kwin; sync_effects; start_shell; [ -n "$mine" ] || vanilla_live
  kept=$STATE.restored-$(date +%Y%m%d-%H%M%S); mv "$STATE" "$kept"
  if [ -n "$mine" ]; then echo "Your previous desktop is back."; else echo "This is Plasma as it comes. Your settings from before the skin are kept in $kept/config"; fi
else echo "No saved desktop found, so there is nothing to undo there."; fi
if [ $all = 1 ] && [ -e /var/lib/cupertino-surf ]; then ask_once; sudo "$mac/tools/login.sh" remove; fi
