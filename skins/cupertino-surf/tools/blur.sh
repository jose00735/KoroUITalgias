#!/usr/bin/env bash
# blur.sh 0-15|default|show : how strongly everything see-through blurs what is behind it. 0 turns blur off
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/common.sh"
# The Windows 7 skin has its own copy of this, starts from KWin's normal strength and keeps its own choice
case $(readlink -f "$0") in */koroui-seven/*) BLUR=8; STATE=${STATE%/*}/koroui-seven;; esac
level() {
  if [ "$(kreadconfig6 --file kwinrc --group Plugins --key blurEnabled --default true)" = true ]; then kreadconfig6 --file kwinrc --group Effect-blur --key BlurStrength --default "$BLUR"; else echo 0; fi
}
case ${1:-show} in
  show) level; exit;;
  default) want=$BLUR;;
  [0-9]|1[0-5]) want=$1;;
  *) sed -n '2s/^# //p' "$0"; exit 1;;
esac
fx() { timeout 5 "$QD" org.kde.KWin /Effects "org.kde.kwin.Effects.$1" blur >/dev/null 2>&1 || true; }
if [ "$want" = 0 ]; then
  kwriteconfig6 --file kwinrc --group Plugins --type bool --key blurEnabled false; fx unloadEffect
else
  kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength "$want"
  kwriteconfig6 --file kwinrc --group Plugins --type bool --key blurEnabled true; fx loadEffect; fx reconfigureEffect
fi
# Updates of the theme keep this choice
[ ! -d "$STATE" ] || echo "$want" > "$STATE/blur"
