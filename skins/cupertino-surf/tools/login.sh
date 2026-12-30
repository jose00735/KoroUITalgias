#!/usr/bin/env bash
# login.sh install|remove : themes Plasma Login Manager. Run through install.sh / rollback.sh.
# It never edits packaged files: it adds one drop-in and sets the greeter user's own settings.
set -euo pipefail
R=${TEST_ROOT:-}; here=${SKIN_DIR:-$(cd "$(dirname "$0")/.." && pwd)}; ID=${SKIN_ID:-CupertinoSurf}; FONT=${SKIN_FONT:-Inter}   # both skins use this script
[ -n "$R" ] || [ "$EUID" -eq 0 ] || { echo "Needs root" >&2; exit 1; }
B=$R/var/lib/cupertino-surf; G=$R/var/lib/plasmalogin/.config; DROP=$R/etc/plasmalogin.conf.d/90-cupertino-surf.conf; S=$R/usr/share
U=$R/etc/systemd/user; WANTS=$U/plasma-login-wayland.target.wants   # only the login screen starts that target
startup_off() { rm -f "$U/koroui-startup.service" "$WANTS/koroui-startup.service"; rmdir "$WANTS" 2>/dev/null || true; }
FILES=(kdeglobals plasmarc kcminputrc)
OURS=("$S/cupertino-surf-login" "$S/fonts/KoroSeven")
for n in CupertinoSurf KoroSeven; do OURS+=("$S/plasma/desktoptheme/$n" "$S/icons/$n" "$S/icons/${n}Pointer" "$S/color-schemes/$n.colors"); done
# Before 1.2 the background was kept in the folder that now belongs to the Arch package
old_files() { rm -f "$S"/cupertino-surf/login.*; rmdir "$S/cupertino-surf" 2>/dev/null || true; }
case ${1:-} in
install)
  [ -d "$R/var/lib/plasmalogin" ] || { echo "Plasma Login Manager not found; login screen left alone." >&2; exit 1; }
  if [ ! -f "$B/complete" ]; then
    mkdir -p "$B/config"; : > "$B/absent"; [ -d "$G" ] || echo .config >> "$B/absent"
    for f in "${FILES[@]}"; do if [ -e "$G/$f" ]; then cp -a "$G/$f" "$B/config/$f"; else echo "$f" >> "$B/absent"; fi; done
    touch "$B/complete"
  fi
  for t in "${OURS[@]}"; do rm -rf "$t"; done
  mkdir -p "$S"/{plasma/desktoptheme,icons,color-schemes} "$G" "$(dirname "$DROP")"
  cp -r "$here/dist/plasma/desktoptheme/$ID" "$S/plasma/desktoptheme/"; cp -r "$here/dist/icons/$ID" "$here/dist/icons/${ID}Pointer" "$S/icons/"; cp "$here/dist/color-schemes/$ID.colors" "$S/color-schemes/"
  img=$(ls "$here"/assets/drop-in/login.* 2>/dev/null | head -1 || true); [ -n "$img" ] || img=$here/dist/login.png; [ -e "$img" ] || img=$here/dist/login/background
  cp -r "$here/dist/login" "$S/cupertino-surf-login"; cp "$img" "$S/cupertino-surf-login/background"; old_files
  [ ! -d "$here/dist/fonts/$ID" ] || { mkdir -p "$S/fonts"; cp -r "$here/dist/fonts/$ID" "$S/fonts/"; [ -n "$R" ] || fc-cache "$S/fonts/$ID" || true; }
  for t in "${OURS[@]}"; do [ ! -e "$t" ] || chmod -R a+rX "$t"; done
  cp "$here/dist/color-schemes/$ID.colors" "$G/kdeglobals"; printf '\n[Icons]\nTheme=%s\n' "$ID" >> "$G/kdeglobals"
  if [ -n "$(fc-list "$FONT")" ]; then sed -i '0,/^\[General\]/s//[General]\nfont='"$FONT"',10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1/' "$G/kdeglobals"; fi; printf '[Theme]\nname=%s\n' "$ID" > "$G/plasmarc"
  printf '[Mouse]\ncursorTheme=%sPointer\n' "$ID" > "$G/kcminputrc"
  [ -n "$R" ] || chown -R plasmalogin:plasmalogin "$G"
  printf '[Greeter]\nWallpaperPluginId=org.kde.image\n\n[Greeter][Wallpaper][org.kde.image][General]\nImage=file:///usr/share/cupertino-surf-login/background\n' > "$DROP"; chmod 644 "$DROP"
  # The speaker and the startup sound
  startup_off
  if [ -f "$S/cupertino-surf-login/koroui-startup.service" ]; then
    mkdir -p "$WANTS"; install -m644 "$S/cupertino-surf-login/koroui-startup.service" "$U/koroui-startup.service"; ln -s ../koroui-startup.service "$WANTS/koroui-startup.service"
  fi
  echo "Login screen themed. You will see it the next time you log out." ;;
remove)
  [ -f "$B/complete" ] || { echo "No login screen backup found; nothing changed." >&2; exit 1; }
  startup_off; rm -f "$DROP"; for t in "${OURS[@]}"; do rm -rf "$t"; done; old_files
  for f in "${FILES[@]}"; do if [ -e "$B/config/$f" ]; then cp -a "$B/config/$f" "$G/$f"; elif grep -qxF "$f" "$B/absent"; then rm -f "$G/$f"; fi; done
  if grep -qxF .config "$B/absent"; then rmdir "$G" 2>/dev/null || true; fi
  rmdir "$(dirname "$DROP")" 2>/dev/null || true
  rm -rf "$B"; echo "Login screen restored." ;;
*) echo "usage: login.sh install|remove" >&2; exit 1;;
esac
