#!/bin/sh
# Opens the Control Panel, at a page if one is given
here=$(dirname "$(readlink -f "$0")")
for p in /usr/lib/korouitalgias/koroui-control-panel "$here/koroui-control-panel"; do [ ! -x "$p" ] || exec "$p" --qml "$here" "$@"; done
export KOROUI_ORIGINAL=1   # see the patch of System Settings
exec systemsettings "$@"
