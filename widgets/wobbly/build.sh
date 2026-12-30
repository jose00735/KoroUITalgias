#!/usr/bin/env bash
# build.sh FILE : compiles the wobbly windows with glass for the KWin that is installed. Needs g++; Arch's kwin brings the rest
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); out=$(realpath -m "$1"); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
q=/usr/include/qt6; k=/usr/include/KF6; inc=(-I"$t" -I"$here" -I/usr/include/kwin -I$q -I$k -I/usr/include/KDecoration3 -I/usr/include/libdrm)
for m in Core Gui DBus Quick Qml QmlIntegration Network Widgets OpenGL QmlModels; do inc+=(-I$q/Qt$m); done
for m in KCoreAddons KConfigCore KConfig KConfigGui KWindowSystem; do inc+=(-I$k/$m); done
(cd "$t"; /usr/lib/kf6/kconfig_compiler_kf6 "$here/wobblyconfig.kcfg" "$here/wobblyconfig.kcfgc")
/usr/lib/qt6/moc "${inc[@]}" "$here/wobbly.h" -o "$t/moc_wobbly.cpp"
/usr/lib/qt6/moc "${inc[@]}" "$here/main.cpp" -o "$t/main.moc"
jobs=()
for f in "$here"/{wobbly,bentblur,main}.cpp "$t/wobblyconfig.cpp"; do
  g++ -std=c++23 -idirafter "$here/without-vulkan" -O2 -fPIC -fvisibility=hidden -DQT_NO_KEYWORDS -w "${inc[@]}" -c "$f" -o "$t/$(basename "$f" .cpp).o" & jobs+=($!)
done
for j in "${jobs[@]}"; do wait "$j"; done
mkdir -p "$(dirname "$out")"
# To the side first: the one in use must not change under a running KWin
g++ -shared -Wl,--no-undefined "$t"/*.o -o "$out.new" -lkwin -lkdecorations3 -lKF6CoreAddons -lKF6ConfigGui -lKF6ConfigCore -lQt6Gui -lQt6Core -lepoxy -lxcb
mv -f "$out.new" "$out"
