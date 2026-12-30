#!/usr/bin/env bash
# wobbly.sh on|off|toggle|show : windows of jelly, with the spring, friction and mass of Compiz Fusion. Remembered for all skins
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/common.sh"
now=$(cat "$CHOICES/wobbly" 2>/dev/null || echo off)
case ${1:-show} in
  show) echo "$now"; exit;;
  on|off) now=$1;;
  toggle) if [ "$now" = on ]; then now=off; else now=on; fi;;
  *) sed -n '2s/^# //p' "$0"; exit 1;;
esac
mkdir -p "$CHOICES"; echo "$now" > "$CHOICES/wobbly"
apply_wobbly
if [ "$now" = on ]; then for e in wobblywindows koroui_wobbly; do fx loadEffect $e; fx reconfigureEffect $e; done; one_wobble
else fx unloadEffect koroui_wobbly; fx unloadEffect wobblywindows; fi
echo "$now"
