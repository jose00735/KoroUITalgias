#!/usr/bin/env bash
# What KoroUITalgias asks of every skin:
#   skin.sh status            two lines: "active yes|no" and "variant NAME"; "system yes" if system parts are in place, "pending yes" if some are not up to date
#   skin.sh apply [VARIANT]   everything that needs no password; says what it does, one line at a time
#   skin.sh remove            puts back what "apply" changed
#   skin.sh system            the parts that need the password (login screen, lock screen, compiled apps); runs in a terminal
#   skin.sh system-remove     puts those back
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); . "$here/tools/common.sh"
patched() { local p; for p in "${PATCHED[@]}"; do [ ! -e "/var/lib/cupertino-surf-apps/$p" ] || return 0; done; return 1; }
case ${1:-} in
  status)
    if [ -f "$STATE/complete" ]; then echo "active yes"; echo "variant $(theme_mode)"; else echo "active no"; fi
    if [ -e /var/lib/cupertino-surf ] || patched; then echo "system yes"; fi
    if ! diff -rq -x background "$here/dist/login" /usr/share/cupertino-surf-login >/dev/null 2>&1 || ! "$here/tools/apps.sh" --check >/dev/null 2>&1; then echo "pending yes"; fi;;
  apply)
    want=${2:-light}
    if [ -f "$STATE/complete" ] && [ "$(theme_mode)" != "$want" ] && [ "$(cat "$STATE/build" 2>/dev/null)" = "$(cat "$here/dist/build" 2>/dev/null)" ]; then
      echo "Switching to $want"; "$here/tools/mode.sh" "$want"; exit
    fi
    [ -f "$here/dist/plasma/look-and-feel/$LNF/metadata.json" ] || { "$here/tools/fetch.sh"; "$here/build.py"; }
    if [ -f "$STATE/complete" ]; then echo "Refreshing the theme"; CUPERTINO_USER_ONLY=1 "$here/install.sh" --update; else echo "Saving your desktop and applying the theme"; CUPERTINO_USER_ONLY=1 "$here/install.sh"; fi
    [ "$(theme_mode)" = "$want" ] || { echo "Switching to $want"; "$here/tools/mode.sh" "$want"; };;
  remove) echo "Putting your own desktop back"; CUPERTINO_USER_ONLY=1 "$here/rollback.sh";;
  system) exec "$here/install.sh" --all;;
  system-remove)
    if [ -f "$STATE/complete" ]; then exec "$here/rollback.sh" --all; fi
    ask_once; [ ! -e /var/lib/cupertino-surf ] || sudo "$here/tools/login.sh" remove
    had=(); for p in "${PATCHED[@]}"; do [ ! -e "/var/lib/cupertino-surf-apps/$p" ] || had+=("$p"); done
    [ ${#had[@]} -eq 0 ] || "$here/tools/apps.sh" --restore "${had[@]}";;
  *) sed -n '2,7s/^# *//p' "$0"; exit 1;;
esac
