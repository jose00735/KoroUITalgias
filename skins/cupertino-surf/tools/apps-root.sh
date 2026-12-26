#!/usr/bin/env bash
# For system installers that run as root: compiles the patched apps as an unprivileged user and installs them.
#   apps-root.sh USER [names]
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); user=${1:?user}; shift; mark=/var/lib/cupertino-surf-apps
[ "$EUID" -eq 0 ] || { echo "Run this as root." >&2; exit 1; }
home=$(getent passwd "$user" | cut -d: -f6); work=$home/.cache/cupertino-surf/apps
as() { runuser -u "$user" -- env HOME="$home" XDG_CACHE_HOME="$home/.cache" "$@"; }
mapfile -t tools < <(as "$here/apps.sh" --needs "$@" | sed '/^$/d')
if [ ${#tools[@]} -gt 0 ]; then pacman -S --needed --noconfirm --asdeps "${tools[@]}"; fi
rc=0; as "$here/apps.sh" --build-only "$@" || rc=$?
files=(); [ ! -s "$work/built" ] || mapfile -t files < "$work/built"
if [ ${#files[@]} -gt 0 ]; then
  pacman -U --noconfirm "${files[@]}"
  for f in "$work"/*.sum; do p=$(basename "$f" .sum); case "$(pacman -Q "$p" 2>/dev/null)" in *.77) install -Dm644 "$f" "$mark/$p";; esac; done
fi
if [ ${#tools[@]} -gt 0 ]; then pacman -Rsu --noconfirm "${tools[@]}" || true; fi
[ $rc = 0 ] && rm -rf "$work"
exit $rc
