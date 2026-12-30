#!/usr/bin/env bash
# build.sh FOLDER [effect...] : compiles Compiz Fusion's effects for the KWin that is installed. Needs g++; Arch's kwin brings the rest
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); out=$(realpath -m "$1"); shift; t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
(($#)) || set -- cube animations elements switcher expo reflection motionblur freewins group
q=/usr/include/qt6; k=/usr/include/KF6; inc=(-I"$t" -I"$here" -I/usr/include/kwin -I$q -I$k -I/usr/include/KDecoration3 -I/usr/include/libdrm)
for m in Core Gui DBus Quick Qml QmlIntegration Network Widgets OpenGL QmlModels; do inc+=(-I$q/Qt$m); done
for m in KCoreAddons KConfigCore KConfig KConfigGui KWindowSystem KGlobalAccel; do inc+=(-I$k/$m); done
for e in "$@"; do cp "$here/$e.json" "$t/"; done
/usr/lib/qt6/moc "${inc[@]}" "$here/stage.h" -o "$t/moc_stage.cpp"
/usr/lib/qt6/moc "${inc[@]}" "$here/busy.h" -o "$t/moc_busy.cpp"
for e in "$@"; do /usr/lib/qt6/moc "${inc[@]}" "$here/${e}_effect.cpp" -o "$t/${e}_effect.moc"; done
cc=(g++ -std=c++23 -idirafter "$here/../../wobbly/without-vulkan" -O2 -fPIC -fvisibility=hidden -DQT_NO_KEYWORDS -w "${inc[@]}")
# As many at once as there are processors, less two for whoever is working on the computer
n=$(($(nproc) > 3 ? $(nproc) - 2 : 1))
{ printf '%s\n' "$here"/../core/*.cpp "$here/stage.cpp" "$here/busy.cpp"; for e in "$@"; do echo "$here/${e}_effect.cpp"; done; } |
  T="$t" xargs -P "$n" -I{} bash -c 'f=$1; shift; exec "$@" -c "$f" -o "$T/$(basename "$f" .cpp).o"' _ {} "${cc[@]}"
mkdir -p "$out"
for e in "$@"; do
  shared=("$t"/{stage,gl}.o)
  case $e in cube) shared+=("$t/cube.o");; animations) shared+=("$t/anims.o");; elements) shared+=("$t"/{elements,anims,busy}.o);; switcher) shared+=("$t"/{switcher,cube}.o);; expo) shared+=("$t/switcher.o");; esac
  # To the side first: the one in use must not change under a running KWin
  g++ -shared -Wl,--no-undefined,--gc-sections "$t/${e}_effect.o" "${shared[@]}" -o "$out/koroui_$e.so.new" -lkwin -lkdecorations3 -lKF6CoreAddons -lKF6ConfigGui -lKF6ConfigCore -lKF6GlobalAccel -lQt6Gui -lQt6DBus -lQt6Core -lepoxy -lxcb
  mv -f "$out/koroui_$e.so.new" "$out/koroui_$e.so"
done
