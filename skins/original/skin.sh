#!/usr/bin/env bash
# "Plain Plasma": the desktop as a fresh KDE Plasma shows it. KoroUITalgias has already taken off the active skin.
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")/../cupertino-surf" && pwd); . "$here/tools/common.sh"
case ${1:-} in
  status) echo "active no";;
  apply)
    keep=${XDG_STATE_HOME:-$HOME/.local/state}/koroui-plain/$(date +%Y%m%d-%H%M%S); mkdir -p "$keep"
    for f in "${CONFIGS[@]}"; do [ ! -e "$CFG/$f" ] || { mkdir -p "$keep/$(dirname "$f")"; cp -a "$CFG/$f" "$keep/$f"; }; done
    echo "Setting up plain Plasma. Your settings until now are kept in $keep"
    stop_shell; vanilla_files; start_shell; vanilla_live;;
  remove|system|system-remove) ;;
  *) echo "skin.sh status | apply" >&2; exit 1;;
esac
