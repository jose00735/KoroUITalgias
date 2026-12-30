#!/usr/bin/env bash
# glass.sh install|remove|update|ready|ours : the effects that are compiled for the KWin that is installed: wobbly windows whose blur
# bends with them (widgets/wobbly), those of Compiz Fusion (widgets/compiz), and what draws the window frames (widgets/frame). KWin only takes effects made for its exact version; without them
# the simple cube and KWin's own wobbly windows are used. The Arch package brings the files itself: then "update" (a pacman hook) makes
# them again after KWin changed. install, remove and update need root.
set -euo pipefail
R=${TEST_ROOT:-}; D=$R/usr/lib/qt6/plugins/kwin/effects/plugins
F=$R/usr/lib/qt6/plugins/org.kde.kdecoration3/org.korouitalgias.frame.so
src=$(cd "$(dirname "$(readlink -f "$0")")/../../../widgets" && pwd)
all=(wobbly cube animations elements switcher expo reflection motionblur freewins group)
want=$(sed -n 's/^#define KWIN_PLUGIN_VERSION_STRING "\(.*\)"/\1/p' /usr/include/kwin/config-kwin.h 2>/dev/null || true)
# One that was compiled here before its source changed is out of date. Those of the Arch package come with their source
fresh() { local f=$1; shift; [ -z "$(find "$@" -type f -newer "$f" -print -quit)" ] || pacman -Qqo "$f" >/dev/null 2>&1; }
parts() { if [ "$1" = wobbly ]; then echo "$src/wobbly"; else echo "$src/compiz/core $src/compiz/kwin"; fi; }
fits() { [ -f "$D/koroui_$1.so" ] && fresh "$D/koroui_$1.so" $(parts "$1") && [ "$(grep -aom1 'EffectPluginFactory[0-9.]*' "$D/koroui_$1.so")" = "EffectPluginFactory$want" ]; }
lib=$(readlink -f /usr/lib/libkdecorations3.so 2>/dev/null || true); lib=${lib##*.so.}
fits_frame() { [ -f "$F" ] && fresh "$F" "$src/frame" && grep -aqF "koroui frame for KDecoration $lib;" "$F"; }
own_frame() { [ -f "$F" ] && ! pacman -Qqo "$F" >/dev/null 2>&1; }
ready() { local e; fits_frame || return 1; for e in "${all[@]}"; do fits "$e" || return 1; done; }
own() { [ -f "$D/koroui_$1.so" ] && ! pacman -Qqo "$D/koroui_$1.so" >/dev/null 2>&1; }
ours() { local e; ! own_frame || return 0; for e in "${all[@]}"; do ! own "$e" || return 0; done; return 1; }
make() { # compiled as a normal user, only the result is put in place as root
  command -v g++ >/dev/null || { echo "The window effects need g++ (sudo pacman -S --needed base-devel). Until then the simple cube and KWin's own wobbly windows are used." >&2; return 1; }
  local t e as=() who=${SUDO_USER:-nobody} todo=() bad=0; t=$(mktemp -d); chmod 755 "$t"
  if [ "$EUID" -eq 0 ]; then chown "$who" "$t"; as=(runuser -u "$who" -- env HOME="$t"); fi
  for e in "${all[@]:1}"; do fits "$e" || todo+=("$e"); done
  fits wobbly || "${as[@]}" "$src/wobbly/build.sh" "$t/koroui_wobbly.so" > "$t.log" 2>&1 || bad=1
  [ ${#todo[@]} -eq 0 ] || "${as[@]}" "$src/compiz/kwin/build.sh" "$t" "${todo[@]}" >> "$t.log" 2>&1 || bad=1
  fits_frame || "${as[@]}" "$src/frame/build.sh" "$t/frame.so" >> "$t.log" 2>&1 || bad=1
  if [ -f "$t/frame.so" ]; then mkdir -p "$(dirname "$F")"; install -m644 "$t/frame.so" "$F.new"; mv -f "$F.new" "$F"; fi
  mkdir -p "$D"
  for e in "${all[@]}"; do [ ! -f "$t/koroui_$e.so" ] || { install -m644 "$t/koroui_$e.so" "$D/koroui_$e.so.new"; mv -f "$D/koroui_$e.so.new" "$D/koroui_$e.so"; }; done
  rm -rf "$t"
  [ $bad = 0 ] || { echo "Some window effects could not be compiled for KWin $want ($t.log). Simpler ones are used instead." >&2; return 1; }
  rm -f "$t.log"
}
case ${1:-} in
  ready) ready || ! command -v g++ >/dev/null;;
  ours) ours;;
  install) ready || { echo "Compiling the window effects (a minute or two)"; make; };;
  update) [ ! -f "$D/koroui_wobbly.so" ] || ready || { echo "==> Compiling the window effects for KWin $want (a minute or two)"; make || true; };;
  remove) ! own_frame || rm -f "$F"; for e in "${all[@]}"; do ! own "$e" || rm -f "$D/koroui_$e.so"; done; rmdir "$D" 2>/dev/null || true;;
  *) sed -n '2,6s/^# //p' "$0"; exit 1;;
esac
