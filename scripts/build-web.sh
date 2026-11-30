#!/usr/bin/env bash
# Builds the web version of the game (the native port compiled to
# WebAssembly with Emscripten, port/web.mk in the work directory) and copies
# the site to build/web/: index.html, index.js, index.wasm. Build the ROM first
# (scripts/build.sh): the web build reads its asset, text and object lists
# and its data objects.
#
#   scripts/build-web.sh [--work-dir DIR] [--help]
#
# Emscripten: the emsdk folder named by $EMSDK, else by the git-ignored file
# .emsdk-dir in the repository root, else work/emsdk; or emcc already on PATH.
# Install it once (docs/BUILDING.md, "Web"):
#   git clone https://github.com/emscripten-core/emsdk && cd emsdk
#   ./emsdk install latest && ./emsdk activate latest
# The first build also fetches Emscripten's SDL3 port (network).
#
# Serve build/web/ over HTTP to play it: scripts/serve-web.sh.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
# shellcheck source=alchemy-dir.sh
. "$HERE/alchemy-dir.sh"

while [ $# -gt 0 ]; do
  case "$1" in
    --work-dir) [ $# -ge 2 ] || { echo "--work-dir needs a directory" >&2; exit 2; }
                ALCHEMY_DIR="$2"; export ALCHEMY_DIR; shift 2 ;;
    -h|--help) sed -n '2,/^set -e/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
  esac
done

WORK="$(bsa_alchemy_dir)"
JOBS="$(nproc 2>/dev/null || echo 2)"
[ -f "$WORK/out/tbs-en/objects.mk" ] || { echo "Build the ROM first (scripts/build.sh): $WORK/out/tbs-en/objects.mk is missing." >&2; exit 1; }

to_unix() { if command -v cygpath >/dev/null; then cygpath -u "$1"; else printf '%s\n' "$1"; fi; }
EMSDK_DIR="${EMSDK:-}"
if [ -z "$EMSDK_DIR" ] && [ -f "$ROOT/.emsdk-dir" ]; then
  EMSDK_DIR="$(tr -d '\r\n' < "$ROOT/.emsdk-dir")"
fi
[ -z "$EMSDK_DIR" ] && [ -d "$ROOT/work/emsdk" ] && EMSDK_DIR="$ROOT/work/emsdk"
EMCC=emcc
if [ -n "$EMSDK_DIR" ]; then
  EMSDK_DIR="$(to_unix "$EMSDK_DIR")"
  [ -d "$EMSDK_DIR/upstream/emscripten" ] || { echo "No Emscripten in $EMSDK_DIR (run emsdk install latest; emsdk activate latest)." >&2; exit 1; }
  export EMSDK="$EMSDK_DIR" EM_CONFIG="$EMSDK_DIR/.emscripten"
  NODE_DIR="$(ls -d "$EMSDK_DIR"/node/*/bin "$EMSDK_DIR"/node/* 2>/dev/null | head -n 1 || true)"
  export PATH="$EMSDK_DIR/upstream/emscripten:${NODE_DIR:+$NODE_DIR:}$PATH"
  case "$(uname -s)" in
    MINGW*|MSYS*|UCRT*|CLANG*)
      PY="$(ls "$EMSDK_DIR"/python/*/python.exe 2>/dev/null | head -n 1 || true)"
      [ -n "$PY" ] && export EMSDK_PYTHON="$(cygpath -w "$PY")"
      EMCC=emcc.exe ;;
  esac
fi
command -v "$EMCC" >/dev/null || { echo "No Emscripten: install emsdk and name its folder in .emsdk-dir or \$EMSDK (docs/BUILDING.md, \"Web\")." >&2; exit 1; }

case "$(uname -s)" in
  MINGW*|MSYS*|UCRT*|CLANG*)
    # arm-none-eabi-nm (the GBA build's symbols) and Python are UCRT64's.
    export PATH="/ucrt64/bin:/usr/bin:$PATH" ;;
esac

echo "Building the web version in $WORK (Emscripten: $(command -v "$EMCC"))"
make -C "$WORK" -f port/Makefile WEB=1 EMCC="$EMCC" -j"$JOBS"

DEST="$ROOT/build/web"
mkdir -p "$DEST"
cp "$WORK/out/web-tbs-en/site/index.html" "$WORK/out/web-tbs-en/site/index.js" \
   "$WORK/out/web-tbs-en/site/index.wasm" "$DEST/"
echo "Site: $DEST (serve it: scripts/serve-web.sh)"
