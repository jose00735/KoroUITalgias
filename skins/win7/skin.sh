#!/usr/bin/env bash
# What KoroUITalgias asks of every skin; see skins/cupertino-surf/skin.sh.
#   skin.sh status | apply | remove | system | system-remove
#   skin.sh import FOLDER     take the pictures from a mounted Windows 7 disk and build the skin
#   skin.sh unpack FOLDER     the same from the artwork "koroui assets import" has checked
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); . "$here/tools/common.sh"
# Installed as a package, this folder cannot be written, so what comes from your disk is made in your data folder
mine=$DATA/korouitalgias/skins/win7
sources() { (cd "$here" && find build.py pieces.py gtk.py src tools skin.sh skin.json install.sh rollback.sh -type f ! -path '*__pycache__*' -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-16); }
handover() { # copy the newest scripts there and go on with them
  mkdir -p "$mine"; (cd "$here" && cp -r --no-preserve=mode build.py pieces.py gtk.py src tools skin.sh skin.json install.sh rollback.sh "$mine/"); chmod +x "$mine"/*.sh "$mine"/*.py "$mine"/tools/*
  ln -sfn "$(cd "$mac" && pwd)" "$DATA/korouitalgias/skins/cupertino-surf"; ln -sfn "$(cd "$here/../../widgets" && pwd)" "$DATA/korouitalgias/widgets"
  [ ! -d "$here/previews" ] || ln -sfn "$here/previews" "$mine/previews"
}
# A skin you imported yourself goes before the one in the package
if [ "$here" != "$(readlink -f "$mine")" ]; then
  if [[ "${1:-}" = @(import|unpack) ]] && [ ! -w "$here" ]; then handover; touch "$mine/imported"; exec "$mine/skin.sh" "$@"; fi
  if [ -f "$mine/dist/build" ] && { ! built || [ -f "$mine/imported" ]; }; then
    if [ "$(cat "$mine/sources" 2>/dev/null)" != "$(sources)" ] && [ "${1:-}" != status ]; then handover; "$mine/build.py" && sources > "$mine/sources"; fi
    exec "$mine/skin.sh" "$@"
  fi
fi
login_ours() { diff -rq -x background "$here/dist/login" /usr/share/cupertino-surf-login >/dev/null 2>&1; }
case ${1:-} in
  status)
    if [ -f "$STATE/complete" ]; then echo "active yes"; else echo "active no"; fi; echo "variant default"
    built || echo "needs disk"
    if [ -e /var/lib/cupertino-surf ] || "$mac/tools/glass.sh" ours; then echo "system yes"; fi
    if built && ! login_ours || ! "$mac/tools/apps.sh" --check dolphin vlc-gui-qt kscreenlocker plasma-login-manager kvantum alacritty baloo >/dev/null 2>&1 || ! "$mac/tools/glass.sh" ready; then echo "pending yes"; fi;;
  import) [ -d "${2:-}" ] || die "Which folder? Mount your Windows 7 disk and give its folder."
    "$here/tools/extract.py" "$2"; "$here/tools/wallpapers.sh" || true; "$here/build.py"; sources > "$here/sources"
    echo "Ready. Apply it with: koroui apply win7";;
  unpack) mkdir -p "$here/assets"; cp -r "$2/." "$here/assets/"
    [ -n "${KOROUI_NO_BUILD:-}" ] || { "$here/build.py"; sources > "$here/sources"; };;
  apply) built || { assets || die "This skin is made from your own Windows 7. Mount its disk (Paleontologist can do that) and run: koroui import win7 FOLDER"; "$here/build.py"; }
    if [ -f "$STATE/complete" ]; then echo "Refreshing the skin"; "$here/install.sh" --update; else echo "Saving your desktop and applying Windows 7"; "$here/install.sh"; fi;;
  remove) echo "Taking the skin off"; "$here/rollback.sh";;
  system) built || die "Apply the skin first."; ask_once
    sudo SKIN_DIR="$here" SKIN_ID=$ID SKIN_FONT="Segoe UI" "$mac/tools/login.sh" install; sudo "$mac/tools/glass.sh" install || true; refresh_frame; exec "$mac/tools/apps.sh";;
  system-remove) exec "$mac/skin.sh" system-remove;;
  *) sed -n '2,5s/^# *//p' "$0"; exit 1;;
esac
