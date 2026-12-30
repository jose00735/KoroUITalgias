#!/usr/bin/env bash
# build.sh FILE : compiles System Preferences. Needs g++, Qt and KDE's libraries, which Plasma on Arch already brings
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); out=$(realpath -m "$1"); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
q=/usr/include/qt6; k=/usr/include/KF6; inc=(-I"$t" -I$q -I$k)
for m in Core Gui Widgets OpenGL Network Qml QmlIntegration Quick QuickWidgets QuickControls2 QmlModels DBus; do inc+=(-I$q/Qt$m); done
for m in KCoreAddons KConfigCore KConfig KConfigGui KCMUtils KCMUtilsCore KWindowSystem KDBusAddons; do inc+=(-I$k/$m); done
/usr/lib/qt6/moc "${inc[@]}" "$here/main.cpp" -o "$t/main.moc"
mkdir -p "$(dirname "$out")"
# The small desktop that plays the effects. PREVIEW: a folder where it is ready
pre=${PREVIEW:-$t}; [ -f "$pre/preview.a" ] || "$here/../../../../widgets/compiz/preview/build.sh" "$pre"
g++ -std=c++20 -O2 -fPIC "${inc[@]}" "$here/main.cpp" "$pre/preview.a" -o "$out" -lKF6KCMUtils -lKF6KCMUtilsCore -lKF6CoreAddons -lKF6WindowSystem -lKF6DBusAddons -lQt6DBus -lQt6QuickControls2 -lQt6QuickWidgets -lQt6Quick -lQt6Qml -lQt6Widgets -lQt6Gui -lQt6OpenGL -lQt6Core -lepoxy
