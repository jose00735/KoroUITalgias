#!/usr/bin/env bash
# Gets the original artwork, which is not part of this repository: downloads about 100 MB from a public collection
# (checked against tools/artwork.sha256) and unpacks it into assets/. build.py makes the theme from it.
#   fetch.sh [folder with the downloaded files]
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd); list=$here/tools/artwork.sha256
base=https://raw.githubusercontent.com/MoonPadUSer/macOSMavericksTheme/c68acc49cd4cc187bc0dad88ab5c7a5e249a730d
if [ -d "$here/assets/icons-png" ] && [ -d "$here/assets/textures/system" ]; then echo "The artwork is already here."; exit 0; fi
for c in curl gcc python3 sha256sum; do command -v $c >/dev/null || { echo "Missing: $c" >&2; exit 1; }; done
work=$(mktemp -d "${TMPDIR:-/var/tmp}/cupertino-surf.XXXXXX"); trap 'rm -rf "$work"' EXIT
src=${1:-$work/get}; src=$(realpath -m "$src")
if [ ! -d "$src" ]; then
  echo "Downloading the artwork (100 MB)"; mkdir "$src"
  python3 -I - "$list" "$base" "$src" > "$work/curl" <<'P'
import sys,urllib.parse
for l in open(sys.argv[1],encoding="utf-8"):
    p=l.rstrip("\n")[66:]; print('url="%s/%s"\noutput="%s/%s"'%(sys.argv[2],urllib.parse.quote(p),sys.argv[3],p))
P
  curl -sSf --create-dirs --parallel --parallel-max 8 --retry 5 --connect-timeout 20 --speed-limit 1000 --speed-time 60 -K "$work/curl"
fi
(cd "$src" && sha256sum --quiet -c "$list") || { echo "The artwork is not what was expected, so it was not used." >&2; exit 1; }
echo "Unpacking it"
cp "$here/tools/carlib.py" "$work/"; mkdir "$work/lzfse" "$work/out"; z=$here/tools/lzfse
gcc -O2 -shared -fPIC -o "$work/lzfse/liblzfse.so" "$z"/lzfse_{decode,decode_base,encode,encode_base,fse}.c "$z"/lzvn_{decode_base,encode_base}.c
jobs=(); for i in 0 1 2 3 4 5; do python3 "$here/tools/car_extract.py" "$work" "$src/SystemAppearance.car" "$work/out/textures/system" $i 6 >/dev/null & jobs+=($!); done
python3 "$here/tools/icns_extract.py" "$src" "$work/out/icons-png" >/dev/null & jobs+=($!)
for j in "${jobs[@]}"; do wait "$j"; done
mkdir -p "$here/assets/textures"; rm -rf "$here/assets/icons-png" "$here/assets/textures/system"
mv "$work/out/textures/system" "$here/assets/textures/system"; mv "$work/out/icons-png" "$here/assets/icons-png"
echo "Artwork ready."
