#!/bin/sh
# Opens System Preferences, at a page if one is given. Without the compiled program the simple window opens, with one more window for each page
here=$(dirname "$(readlink -f "$0")")
for p in /usr/lib/korouitalgias/koroui-preferences "$here/koroui-preferences"; do [ ! -x "$p" ] || exec "$p" --qml "$here" "$@"; done
export KOROUI_ORIGINAL=1   # see the patch of System Settings
[ $# = 0 ] || exec systemsettings "$@"
QT_QUICK_CONTROLS_STYLE=org.kde.desktop exec qml6 --apptype widget "$here/main.qml"
