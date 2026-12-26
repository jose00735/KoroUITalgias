#!/usr/bin/env bash
# Takes the pictures the player shows, from a skin running in an isolated session. Nothing on your desktop changes.
#   previews.sh light|dark [folder with extra programs to lay over /usr]
# Needs: bubblewrap, spectacle, imagemagick, ffmpeg, plasma-wayland-protocols (in PROTOCOLS if not installed), gcc
set -uo pipefail
mode=${1:?light or dark}; over=${2:-}; root=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd); skin=$root/skins/cupertino-surf
t=$(mktemp -d "${TMPDIR:-/tmp}/previews.XXXXXX"); trap 'rm -rf "$t"' EXIT; H=$t/home; out=$skin/previews/$mode; mkdir -p "$out" "$t/run" "$H"/{.config,.local/share/dbus-1/services,Desktop,Documents,Movies,Pictures}; chmod 700 "$t/run"
x=${PROTOCOLS:-/usr/share/plasma-wayland-protocols}/fake-input.xml; wayland-scanner client-header "$x" "$t/fi.h"; wayland-scanner private-code "$x" "$t/fi.c"; gcc -I"$t" "$root/tools/dev/input.c" "$t/fi.c" -lwayland-client -o "$t/input" || exit 1
# A wallpaper and files of our own making
magick -size 1440x900 gradient:'#0d2a4d-#e8916a' \( -size 1440x900 xc:none -fill '#0b2036' -draw 'path "M0,900 L0,640 Q240,470 470,600 T900,560 T1440,480 L1440,900 Z"' \) -composite \( -size 1440x900 xc:none -fill '#07131f' -draw 'path "M0,900 L0,760 Q330,640 700,740 T1440,650 L1440,900 Z"' \) -composite "$H/wall.png"
for i in 1 2 3; do magick "$H/wall.png" -modulate 100,100,$((60 + i * 45)) "$H/Pictures/Evening $i.png"; ffmpeg -v error -loop 1 -i "$H/Pictures/Evening $i.png" -t 20 -r 24 -s 960x600 -pix_fmt yuv420p "$H/Movies/Sunset $i.mp4"; done
for f in Music Projects Letters; do mkdir -p "$H/Documents/$f"; done; echo "Hello" > "$H/Documents/Notes.txt"; cp "$H/Pictures/Evening 1.png" "$H/Documents/"
export HOME=$H XDG_RUNTIME_DIR=$t/run XDG_CONFIG_HOME=$H/.config XDG_DATA_HOME=$H/.local/share XDG_CACHE_HOME=$H/.cache XDG_STATE_HOME=$H/.local/state XDG_CONFIG_DIRS=$H/.config/kdedefaults:/etc/xdg
export XDG_CURRENT_DESKTOP=KDE XDG_SESSION_TYPE=wayland XDG_MENU_PREFIX=plasma- KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 KDE_DEBUG=1 QT_NO_XDG_DESKTOP_PORTAL=1 GTK_USE_PORTAL=0 KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 KWIN_WAYLAND_NO_PERMISSION_CHECKS=1
unset DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS QT_QPA_PLATFORM QT_STYLE_OVERRIDE QT_SCALE_FACTOR; ulimit -c 0
for s in org.freedesktop.portal.Desktop org.freedesktop.impl.portal.desktop.kde org.freedesktop.impl.portal.desktop.gtk org.freedesktop.impl.portal.desktop.kwallet; do printf '[D-BUS Service]\nName=%s\nExec=/bin/false\n' $s > "$XDG_DATA_HOME/dbus-1/services/$s.service"; done
cat > "$t/in.sh" <<I
export QT_QPA_PLATFORM=wayland; dbus-update-activation-environment WAYLAND_DISPLAY DISPLAY QT_QPA_PLATFORM 2>/dev/null
F=$t/input; Q=\$(command -v qdbus6 || echo /usr/lib/qt6/bin/qdbus)
shot() { timeout 9 spectacle -b -n -f -o $t/\$1.png >/dev/null 2>&1; magick $t/\$1.png -quality 84 "$out/\$1.webp"; }
end() { kill \$1 2>/dev/null; sleep 1; }
plasmashell --no-respawn >/dev/null 2>&1 & sleep 4
"$skin/skin.sh" apply $mode >/dev/null 2>&1 </dev/null; [ "\$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)" != "" ] || exit
[ $mode = light ] || "$skin/tools/mode.sh" $mode >/dev/null 2>&1
# Start the panels again with the environment the skin gives them
kquitapp6 plasmashell >/dev/null 2>&1; sleep 1; QML_IMPORT_PATH=$H/.local/share/cupertino-surf/qml plasmashell --no-respawn >/dev/null 2>&1 & sleep 4
plasma-apply-wallpaperimage $H/wall.png >/dev/null 2>&1; sleep 3; \$F m 1420 500; shot desktop
\$F m 520 230 s 100 r s 1000; shot menus; \$F k 1 s 400
dolphin $H/Movies >/dev/null 2>&1 & p=\$!; sleep 4; shot files; end \$p
qml6 --apptype widget $H/.local/share/cupertino-surf/preferences/main.qml >/dev/null 2>&1 & p=\$!; sleep 3; shot preferences; end \$p
systemsettings kcm_kwin_effects >/dev/null 2>&1 & p=\$!; sleep 4; shot settings; end \$p
konsole --workdir $H -e bash -c 'printf "Welcome back.\n\n"; ls --color; PS1="\\\\W \\\\$ " exec bash --norc' >/dev/null 2>&1 & p=\$!; sleep 3; shot terminal; end \$p
gwenview "$H/Pictures/Evening 2.png" >/dev/null 2>&1 & p=\$!; sleep 4; shot pictures; end \$p
QT_QPA_PLATFORM=xcb vlc --no-qt-privacy-ask --no-video-title-show "$H/Movies/Sunset 1.mp4" >/dev/null 2>&1 & p=\$!; sleep 4; \$F m 700 400 m 706 404 s 500; shot video; end \$p
\$F m 1420 500 s 100; \$Q org.kde.plasmashell /org/kde/osdService org.kde.osdService.volumeChanged 60 >/dev/null 2>&1; sleep .5; shot volume; sleep 2.5
. $root/tools/dev/more-steps.sh
I
cat > "$root/tools/dev/more-steps.sh" <<'M'
# Part of previews.sh: what is opened with the mouse and keys
$F k 1; W=$(busctl --user call org.kde.kglobalaccel /component/plasmashell org.kde.kglobalaccel.Component shortcutNames 2>/dev/null | grep -o 'activate widget [0-9]*' | head -3)
$F m 1400 9 s 100 m 1419 9 s 100 c s 1200; for k in 20 18 19; do $F k $k; done; sleep 1.5; shot spotlight; $F k 1 k 1 s 500
$F m 420 880 s 200 m 413 868 s 400 c s 1800; shot launchpad; $F k 1 s 800
$Q org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt.promptShutDown >/dev/null 2>&1; sleep 2.5; shot logout; $F k 1 s 500
M
args=(--dev-bind / / --tmpfs /var/lib --ro-bind /var/lib/pacman /var/lib/pacman --perms 1777 --tmpfs /tmp/.X11-unix --ro-bind /usr/bin/true /usr/bin/plasma-welcome)
[ -z "$over" ] || args=(--dev-bind / / --overlay-src /usr --overlay-src "$over" --ro-overlay /usr "${args[@]:3}")
# No system bus in there: the shut down dialog must not reach the real computer
DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent timeout -k 3 ${LIMIT:-110} bwrap "${args[@]}" dbus-run-session -- kwin_wayland --virtual --xwayland --width 1440 --height 900 --no-lockscreen --exit-with-session "bash $t/in.sh" >"$t/log" 2>&1
# Launchpad needs a system bus, so it gets a session of its own
cat > "$t/p.sh" <<I
export QT_QPA_PLATFORM=wayland; dbus-update-activation-environment WAYLAND_DISPLAY QT_QPA_PLATFORM 2>/dev/null
plasmashell --no-respawn >/dev/null 2>&1 & sleep 6
$t/input m 700 500 s 200 m 460 860 s 700 m 466 872 s 900 c s 1800; spectacle -b -n -f -o $t/launchpad.png >/dev/null 2>&1
I
timeout -k 3 30 bwrap "${args[@]}" dbus-run-session -- kwin_wayland --virtual --width 1440 --height 900 --no-lockscreen --exit-with-session "bash $t/p.sh" >/dev/null 2>&1
[ ! -f "$t/launchpad.png" ] || magick "$t/launchpad.png" -quality 84 "$out/launchpad.webp"
grep -iE 'error|command not' "$t/log" | grep -viE 'dbus|qt\.|kwin|xkb' | head -5
# The login screen; its test mode cannot log anybody in
if [ -x /usr/lib/plasma-login-greeter ]; then
  mkdir "$t/login"; cp "$skin"/dist/login/* "$t/login/"; cp "$skin/dist/login.png" "$t/login/background"
  printf '#!/bin/bash\nexport QT_QPA_PLATFORM=wayland CUPERTINO_SURF_LOGIN=%s/login/Main.qml\n/usr/lib/plasma-login-greeter --test >/dev/null 2>&1 & sleep 4\nspectacle -b -n -f -o %s/login.png >/dev/null 2>&1; kill %%1\n' "$t" "$t" > "$t/l.sh"
  DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent timeout -k 3 20 dbus-run-session -- kwin_wayland --virtual --width 1440 --height 900 --no-lockscreen --exit-with-session "bash $t/l.sh" >/dev/null 2>&1
  [ ! -f "$t/login.png" ] || magick "$t/login.png" -quality 84 "$out/login.webp"
fi
# The lock screen in test mode. Nothing is typed, so no password is checked
printf '#!/bin/bash\nexport QT_QPA_PLATFORM=wayland\n/usr/lib/kscreenlocker_greet --testing >/dev/null 2>&1 & sleep 4\nspectacle -b -n -f -o %s/lock.png >/dev/null 2>&1; kill %%1\n' "$t" > "$t/k.sh"
timeout -k 3 20 dbus-run-session -- kwin_wayland --virtual --width 1440 --height 900 --no-lockscreen --exit-with-session "bash $t/k.sh" >/dev/null 2>&1
[ ! -f "$t/lock.png" ] || magick "$t/lock.png" -quality 84 "$out/lock.webp"
# Icons and pointer on one sheet
i=$skin/dist/icons/CupertinoSurf; a=()
for n in places/128/folder places/128/folder-documents places/128/folder-music places/128/user-trash apps/128/system-file-manager apps/128/firefox apps/128/utilities-terminal apps/128/preferences-system apps/128/plasmadiscover apps/128/vlc mimetypes/128/image-png mimetypes/128/text-plain mimetypes/128/application-zip apps/128/gwenview apps/128/kcalc apps/128/elisa apps/128/preferences-system-time; do for e in png svg; do f=$i/$n.$e; [ -e "$f" ] || f=$(find "$i" -name "$(basename "$n").$e" 2>/dev/null | sort -V | tail -1); [ -n "$f" ] && [ -e "$f" ] && { a+=("$f"); break; }; done; done
[ $mode = dark ] && bg='#29292a' || bg='#ededed'

magick montage -background "$bg" -tile 5x3 -geometry 150x150+55+45 "${a[@]}" "$t/icons.png" 2>/dev/null && magick "$t/icons.png" -background "$bg" -gravity center -extent 1440x900 -quality 86 "$out/icons.webp"
ls "$out"
