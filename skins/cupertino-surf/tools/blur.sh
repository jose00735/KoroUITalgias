#!/usr/bin/env bash
# blur.sh 0-15|default|show : how strongly everything see-through blurs what is behind it. 0 turns blur off
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/common.sh"
# The Windows 7 skin has its own copy of this, starts from KWin's normal strength and keeps its own choice
case $(readlink -f "$0") in */koroui-seven/*) BLUR=8; ID=KoroSeven; STATE=${STATE%/*}/koroui-seven;; esac
case ${1:-show} in
  show) if [ "$(kreadconfig6 --file kwinrc --group Plugins --key blurEnabled --default true)" = true ]; then kreadconfig6 --file kwinrc --group Effect-blur --key BlurStrength --default "$(blur_choice)"; else echo 0; fi; exit;;
  default) want=$BLUR;;
  [0-9]|1[0-5]) want=$1;;
  *) sed -n '2s/^# //p' "$0"; exit 1;;
esac
# Kept with your settings, so it survives restarts, updates of the theme and other skins in between
mkdir -p "$CHOICES"; echo "$want" > "$CHOICES/blur-$ID"
apply_blur
if [ "$want" = 0 ]; then fx unloadEffect blur; else fx loadEffect blur; fx reconfigureEffect blur; fi
