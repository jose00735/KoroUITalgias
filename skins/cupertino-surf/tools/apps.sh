#!/usr/bin/env bash
# Compiles the versions of these apps that look like their 2013 Cupertino counterparts.
#   apps.sh [kvantum] [dolphin] [ffmpegthumbs] [systemsettings] [konsole] [yakuake] [gwenview] [vlc] [plasma-login-manager] [kscreenlocker] [alacritty] [baloo]   build and install (all of them without names)
#   apps.sh --update                          only the ones compiled before whose patch changed
#   apps.sh --restore [names]                 put the normal Arch packages back
#   apps.sh --build-only [names]              build the packages, do not install them
#   apps.sh --check [names]                   succeeds if there is nothing left to compile
#   apps.sh --needs [names]                   only list the missing build tools
# Uses Arch's own recipe and signed source for your installed version, plus src/apps/patches.
# Asks for the password once: missing build tools go in first and all finished packages last.
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd); . "$here/tools/common.sh"; mode=install; apps=(); old=0
[ "$EUID" -ne 0 ] || die "Run this as your normal user; it asks for sudo when needed."
for a in "$@"; do case $a in --restore) mode=restore;; --update) old=1;; --build-only) mode=build;; --needs) mode=needs;; --check) mode=check;; vlc|vlc-gui-qt) apps+=(vlc-gui-qt);; kvantum|dolphin|ffmpegthumbs|systemsettings|konsole|yakuake|gwenview|plasma-login-manager|kscreenlocker|alacritty|baloo) apps+=("$a");; *) sed -n '2,10s/^# //p' "$0"; exit 1;; esac; done
if [ $old = 1 ]; then for p in "${PATCHED[@]}"; do [ ! -e "/var/lib/cupertino-surf-apps/$p" ] || apps+=("$p"); done; [ ${#apps[@]} -gt 0 ] || exit 0; fi
named=${#apps[@]}; [ $old = 0 ] || named=0; [ ${#apps[@]} -gt 0 ] || apps=("${PATCHED[@]}")
have=(); for p in "${apps[@]}"; do if pacman -Q "$p" >/dev/null 2>&1; then have+=("$p"); else echo "$p is not installed; skipped." >&2; fi; done
[ ${#have[@]} -gt 0 ] || exit 0
apps=("${have[@]}"); mark=/var/lib/cupertino-surf-apps
if [ $mode = restore ]; then
  ask_once
  # Only the compressed version can read its index. The normal one makes a new one
  case " ${apps[*]} " in *" baloo "*) rm -f "${XDG_DATA_HOME:-$HOME/.local/share}"/baloo/index-z*;; esac
  sudo rm -f "${apps[@]/#/$mark/}"; sudo rmdir $mark 2>/dev/null || true; exec sudo pacman -S --noconfirm "${apps[@]}"
fi
sum() { local f=("$here/src/apps/patches/$1.patch"); [ "$1" != vlc-gui-qt ] || f+=("$here"/src/apps/vlc/*); [ "$1" != kvantum ] || f+=("$here"/src/apps/kvantum/*); cat "${f[@]}" | sha256sum | cut -d' ' -f1; }
# Without names, skip what is already compiled with the same patch (version 1.1 left empty records: those are compiled again)
if [ $named = 0 ] || [ $mode = check ]; then
  todo=()
  for p in "${apps[@]}"; do
    old=$(cat "$mark/$p" 2>/dev/null || echo none)
    if [[ "$(pacman -Q "$p")" = *.77 ]] && [ "$old" = "$(sum "$p")" ]; then echo "$p is already compiled; skipped." >&2; else todo+=("$p"); fi
  done
  [ ${#todo[@]} -gt 0 ] || { [ $mode != build ] || : > "${XDG_CACHE_HOME:-$HOME/.cache}/cupertino-surf/apps/built" 2>/dev/null || true; echo "Nothing to compile. To force it, add the app's name." >&2; exit 0; }
  apps=("${todo[@]}")
fi
[ $mode != check ] || exit 1
for c in git makepkg patch gpg; do command -v $c >/dev/null || die "Missing: $c. Install it with: sudo pacman -S --needed base-devel git"; done
work=${XDG_CACHE_HOME:-$HOME/.cache}/cupertino-surf/apps; mkdir -p "$work"
exec 9> "$work/.lock"; flock -n 9 || die "The apps are already being compiled in another window. Wait for that one to finish."
[ "$(df --output=avail -BG "$work" | tail -1 | tr -dc 0-9)" -ge 4 ] || die "Not enough free space (4 GB needed in $work)."
[ $mode != install ] || ask_once
# A private keyring, so your own GnuPG keys stay as they are
export GNUPGHOME=$work/gnupg; mkdir -p -m700 "$GNUPGHOME"
failed=(); ready=(); files=(); need=()
# VLC is one big recipe for 90 packages. Only its window is built here, from the same source with Arch's checksum.
vlc_recipe() {
  local d=$work/vlc-gui-qt v=$1 tag=$2 ver sum src=$work/vlc.git; ver=${v%-*}; ver=${ver#*:}
  sum=$(sed -nE "s/^sha512sums=\('([0-9a-f]{128})'.*/\1/p" "$d/PKGBUILD")
  [ -n "$sum" ] && grep -q '"git+https://code.videolan.org/videolan/vlc.git#tag=' "$d/PKGBUILD" || { echo "vlc: the recipe changed, so it was left alone." >&2; return 1; }
  if ! git -C "$src" rev-parse -q --verify "refs/tags/$ver" >/dev/null 2>&1; then
    rm -rf "$src"; echo "== Downloading VLC $ver (25 MB)" >&2
    git clone -q --bare --depth 1 -b "$ver" https://code.videolan.org/videolan/vlc.git "$src" 2>/dev/null || { echo "VLC's source could not be downloaded." >&2; return 1; }
  fi
  rm -rf "$d"; mkdir -p "$d"; git -C "$src" archive --format tar "$ver" > "$d/vlc.tar"
  cp "$here"/src/apps/vlc/{CMakeLists.txt,quicktime.cpp,quicktime.hpp} "$here/src/apps/patches/vlc-gui-qt.patch" "$d/"
  sed "s/@VER@/$ver/; s/@REL@/${v##*-}/; s/@SUM@/$sum/" "$here/src/apps/vlc/PKGBUILD.in" > "$d/PKGBUILD"
}
# Kvantum's recipe also builds the Qt 5 version, with a lot of old tools. Only the Qt 6 one is needed.
kvantum_recipe() {
  local d=$work/kvantum v=$1 ver sum src=$work/kvantum.git; ver=${v%-*}
  sum=$(sed -nE "s/^sha256sums=\('([0-9a-f]{64})'.*/\1/p" "$d/PKGBUILD")
  [ -n "$sum" ] && grep -q '^source=(git+https://github.com/tsujan/Kvantum#tag=V' "$d/PKGBUILD" || { echo "kvantum: the recipe changed, so it was left alone." >&2; return 1; }
  if ! git -C "$src" rev-parse -q --verify "refs/tags/V$ver" >/dev/null 2>&1; then
    rm -rf "$src"; git clone -q --bare --depth 1 -b "V$ver" https://github.com/tsujan/Kvantum.git "$src" 2>/dev/null || { echo "Kvantum's source could not be downloaded." >&2; return 1; }
  fi
  rm -rf "$d"; mkdir -p "$d"; git -C "$src" archive --format tar "V$ver" > "$d/kvantum.tar"
  cp "$here/src/apps/patches/kvantum.patch" "$d/"
  sed "s/@VER@/$ver/; s/@REL@/${v##*-}/; s/@SUM@/$sum/" "$here/src/apps/kvantum/PKGBUILD.in" > "$d/PKGBUILD"
}
# Alacritty asks for blur the way KWin understood until Plasma 6.7. The patch is for the library it opens windows with, winit,
# in the version its own Cargo.lock names; cargo checks that download before it is patched
alacritty_recipe() {
  local d=$work/alacritty
  grep -q '^  cargo fetch --locked' "$d/PKGBUILD" && grep -q '^  CARGO_INCREMENTAL=0 cargo build --release --locked --offline' "$d/PKGBUILD" || { echo "alacritty: the recipe changed, so it was left alone." >&2; return 1; }
  cp "$here/src/apps/patches/alacritty.patch" "$d/"
  cat >> "$d/PKGBUILD" <<P

pkgrel=\${pkgrel}.77
options=(!debug)
source+=(alacritty.patch)
sha256sums+=('$(sha256sum "$here/src/apps/patches/alacritty.patch" | cut -d' ' -f1)')
checkdepends=()
unset -f check
P
  cat >> "$d/PKGBUILD" <<'P'
export CARGO_HOME=$startdir/cargo CARGO_PROFILE_RELEASE_DEBUG=0 CARGO_NET_RETRY=10
eval "$(declare -f prepare | sed '1s/prepare/arch_prepare/')"
prepare() {
  (arch_prepare)
  cd "$srcdir/alacritty"
  local v; v=$(sed -n '/^name = "winit"$/{n;s/version = "\(.*\)"/\1/p}' Cargo.lock)
  rm -rf ../winit; cp -r "$CARGO_HOME"/registry/src/*/"winit-$v" ../winit
  patch -d ../winit -Np1 -i "$srcdir/alacritty.patch"
  printf '\n[patch.crates-io]\nwinit = { path = "../winit" }\n' >> Cargo.toml
  # A local copy has no address and no checksum in the list
  sed -i '/^name = "winit"$/,/^$/{/^source = /d;/^checksum = /d}' Cargo.lock
  cargo fetch --locked --target "$(rustc --print host-tuple)"
}
P
  gpg --batch -q --import "$d"/keys/pgp/*.asc 2>/dev/null || true
}
recipe() {
  local p=$1 v tag d; v=$(pacman -Q "$p" | cut -d' ' -f2); v=${v%.77}; tag=${v//:/-}; d=$work/$p
  rm -rf "$d"
  git -c advice.detachedHead=false clone -q --depth 1 -b "$tag" "https://gitlab.archlinux.org/archlinux/packaging/packages/${p%-gui-qt}.git" "$d" 2>/dev/null || { echo "Arch's recipe for $p $v was not found. Update your system first: sudo pacman -Syu" >&2; return 1; }
  if [ "$p" = vlc-gui-qt ]; then vlc_recipe "$v" "$tag"; return; fi
  if [ "$p" = kvantum ]; then kvantum_recipe "$v"; return; fi
  if [ "$p" = alacritty ]; then alacritty_recipe; return; fi
  cp "$here/src/apps/patches/$p.patch" "$d/"
  # Arch's source checksums and signatures stay enforced
  grep -q '^prepare()' "$d/PKGBUILD" && { echo "$p: the recipe changed (it has its own prepare step), so it was left alone." >&2; return 1; }
  cat >> "$d/PKGBUILD" <<P

pkgrel=\${pkgrel}.77
options=(!debug)
source+=($p.patch)
sha256sums+=('$(sha256sum "$here/src/apps/patches/$p.patch" | cut -d' ' -f1)')
prepare() { patch -d "\$pkgname-\$pkgver" -Np1 -i "\$srcdir/$p.patch"; }
P
  [ "$p" != baloo ] || echo 'depends+=(zstd)' >> "$d/PKGBUILD"
  gpg --batch -q --import "$d"/keys/pgp/*.asc 2>/dev/null || true
}
for p in "${apps[@]}"; do if recipe "$p"; then ready+=("$p"); else failed+=("$p"); fi; done
tools=()
if [ $mode != build ] && [ ${#ready[@]} -gt 0 ]; then
  for p in "${ready[@]}"; do mapfile -t -O ${#need[@]} need < <(cd "$work/$p" && makepkg --printsrcinfo | sed -nE 's/^\s*(make|check)?depends = //p'); done
  mapfile -t tools < <(pacman -T "${need[@]}" | sort -u || true)
  if [ $mode = needs ]; then printf '%s\n' "${tools[@]}"; exit 0; fi
  if [ ${#tools[@]} -gt 0 ]; then echo "== Build tools: ${tools[*]}"; sudo pacman -S --needed --noconfirm --asdeps "${tools[@]}"; fi
fi
for p in "${ready[@]}"; do
  echo "== Compiling $p"
  if (cd "$work/$p" && MAKEFLAGS="-j$(nproc)" nice -n 10 makepkg -f ${MAKEPKG_ARGS:-}); then
    while read -r f; do [ ! -f "$f" ] || files+=("$f"); done < <(cd "$work/$p" && makepkg --packagelist)
    [ "$p" != alacritty ] || rm -rf "$work/$p"/{src,pkg,cargo,alacritty}   # 1 GB
  else failed+=("$p"); fi
done
# For apps-root.sh: what was built, and the checksums of the patches
if [ $mode = build ]; then : > "$work/built"; [ ${#files[@]} -eq 0 ] || printf '%s\n' "${files[@]}" > "$work/built"; for p in "${ready[@]}"; do sum "$p" > "$work/$p.sum"; done; fi
if [ $mode = install ]; then
  if [ ${#files[@]} -gt 0 ]; then
    sudo pacman -U --noconfirm "${files[@]}"
    for p in "${ready[@]}"; do case "$(pacman -Q "$p")" in *.77) sum "$p" > "$work/$p.sum"; sudo install -Dm644 "$work/$p.sum" "$mark/$p";; esac; done
  fi
  # Remove only the build tools that were added above and that nothing else needs
  if [ ${#tools[@]} -gt 0 ]; then sudo pacman -Rsu --noconfirm "${tools[@]}" || true; fi
fi
[ ${#failed[@]} -eq 0 ] || { echo "Not changed: ${failed[*]}. The normal version keeps working." >&2; exit 1; }
case " ${ready[*]} " in *" baloo "*) [ $mode = build ] || echo "File search: log out and back in. It then makes a new, compressed index, which takes a while; 'balooctl6 status' shows how far it is.";; esac
[ $mode = build ] || echo "Done. Close and reopen the apps. After a system update replaces them, run this again."
