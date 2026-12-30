#!/usr/bin/env bash
# build.sh FOLDER : compiles the preview into FOLDER/preview.a, for the settings of both skins. Link with -lepoxy -lQt6OpenGL
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); out=$(realpath -m "$1"); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
q=/usr/include/qt6; inc=(-I$q); for m in Core Gui Network Qml QmlIntegration Quick OpenGL QmlModels; do inc+=(-I$q/Qt$m); done
/usr/lib/qt6/moc "${inc[@]}" "$here/item.h" -o "$t/moc_item.cpp"
sed -i "s#\"[^\"]*item.h\"#\"$here/item.h\"#" "$t/moc_item.cpp"
export T=$t; n=$(($(nproc) > 3 ? $(nproc) - 2 : 1))
printf '%s\n' "$here"/../core/*.cpp "$here"/{show,item}.cpp "$t/moc_item.cpp" |
  xargs -P "$n" -I{} bash -c 'f=$1; shift; exec "$@" -c "$f" -o "$T/$(basename "$f" .cpp).o"' _ {} g++ -std=c++23 -O2 -fPIC -DQT_NO_KEYWORDS -Wno-deprecated-declarations "${inc[@]}"
mkdir -p "$out"; rm -f "$out/preview.a"; ar rcs "$out/preview.a" "$t"/*.o
