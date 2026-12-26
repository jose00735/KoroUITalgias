#!/usr/bin/env bash
# mode.sh light|dark|toggle|show : switches the whole theme; open KDE apps change right away
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/common.sh"
now=$(theme_mode); want=${1:-toggle}
case $want in toggle) if [ "$now" = dark ]; then want=light; else want=dark; fi;; light|dark) ;; show) echo "$now"; exit;; *) sed -n '2s/^# //p' "$0"; exit 1;; esac
[ -f "$DATA/color-schemes/${ID}Dark.colors" ] || die "The theme is not installed for this user."
apply_mode "$want"; announce "$want"
echo "Now $want. GTK apps follow when you open them again."
