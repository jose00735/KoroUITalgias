#!/usr/bin/env bash
# build.sh FILE : compiles the window frames of the skins (KDE's Aurorae, painted from ready pieces). Needs g++; Arch's kdecoration and ksvg bring the rest
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); out=$(realpath -m "$1"); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
q=/usr/include/qt6; k=/usr/include/KF6; inc=(-I"$t" -I"$here" -I$q -I$k -I/usr/include/KDecoration3)
for m in Core Gui; do inc+=(-I$q/Qt$m); done
for m in KCoreAddons KConfigCore KConfig KConfigGui KSvg; do inc+=(-I$k/$m); done
cp "$here/frame.json" "$t/"
lib=$(readlink -f /usr/lib/libkdecorations3.so)
def=(-DBUILT_FOR=\"${lib##*.so.}\" -DTRANSLATION_DOMAIN=\"aurorae\" -DQT_PLUGIN)
for f in decoration decorationbutton decorationbuttongroup decorationthemeprovider; do /usr/lib/qt6/moc "${def[@]}" "${inc[@]}" "$here/$f.h" -o "$t/moc_$f.cpp"; done
/usr/lib/qt6/moc "${def[@]}" "${inc[@]}" "$here/decoration.cpp" -o "$t/decoration.moc"
jobs=()
for f in "$here"/*.cpp "$t/moc_decorationbuttongroup.cpp"; do g++ -std=c++20 -O2 -fPIC -fvisibility=hidden -w "${def[@]}" "${inc[@]}" -c "$f" -o "$t/$(basename "$f" .cpp).o" & jobs+=($!); done
for j in "${jobs[@]}"; do wait "$j"; done
mkdir -p "$(dirname "$out")"
# To the side first: the one in use must not change under a running KWin
g++ -shared -Wl,--no-undefined "$t"/*.o -o "$out.new" -lkdecorations3 -lKF6Svg -lKF6CoreAddons -lKF6ConfigGui -lKF6ConfigCore -lQt6Gui -lQt6Core
mv -f "$out.new" "$out"
