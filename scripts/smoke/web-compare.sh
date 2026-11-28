#!/usr/bin/env bash
# Runs smoke scripts on the desktop headless build and on the web headless
# build (Node) and compares their shots byte for byte: the check that the web
# build plays as the desktop one does.
#
#   bash scripts/smoke/web-compare.sh NAME...   (scripts/smoke/NAME.txt)
#
# Build both first: .\build.ps1 -Native -Headless, and in the work directory
# make -f port/Makefile WEB=1 HEADLESS=1 (with Emscripten on PATH). Scripts
# with `reset` cannot run on the web build (it cannot start itself again).
# A script named *_288.txt runs at width 288. Output: build/web-compare/NAME/
# (n/ desktop, w/ web, with each run's log).
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../alchemy-dir.sh
. "$ROOT/scripts/alchemy-dir.sh"
WORK="$(bsa_alchemy_dir)"
NATIVE="$ROOT/build/native-headless/tbs-native"
[ -x "$NATIVE.exe" ] && NATIVE="$NATIVE.exe"
WEB="$WORK/out/web-tbs-en-headless/tbs-headless.js"
OUT="$ROOT/build/web-compare"
[ -x "$NATIVE" ] || { echo "No desktop headless build: $NATIVE" >&2; exit 1; }
[ -f "$WEB" ] || { echo "No web headless build: $WEB" >&2; exit 1; }
NODE="$(command -v node || true)"
if [ -z "$NODE" ]; then
  # emsdk's own Node (the folder build-web.sh uses: $EMSDK or .emsdk-dir)
  dir="${EMSDK:-}"
  [ -z "$dir" ] && [ -f "$ROOT/.emsdk-dir" ] && dir="$(tr -d '\r\n' < "$ROOT/.emsdk-dir")"
  if [ -n "$dir" ]; then
    command -v cygpath >/dev/null && dir="$(cygpath -u "$dir")"
    NODE="$(ls "$dir"/node/*/bin/node "$dir"/node/*/node.exe 2>/dev/null | head -n 1 || true)"
  fi
fi
[ -n "$NODE" ] || { echo "No node on PATH or in emsdk." >&2; exit 1; }

status=0
for name in "$@"; do
  width=240
  case "$name" in *_288) width=288 ;; esac
  for kind in n w; do
    dir="$OUT/$name/$kind"
    rm -rf "$dir"; mkdir -p "$dir"
    for f in "$HERE"/*.txt; do sed "s#/tmp/shots#$dir#g" "$f" > "$dir/$(basename "$f")"; done
    (
      cd "$dir"
      export TBS_SAVE="$dir/test.sav" TBS_UI=touch TBS_WIDTH="$width"
      if [ "$kind" = n ]; then
        timeout 300 "$NATIVE" --script "$name.txt" --shots "$dir" > log.txt 2>&1
      else
        timeout 300 "$NODE" "$WEB" --script "$name.txt" --shots "$dir" > log.txt 2>&1
      fi
      echo "exit $?" >> log.txt
    )
  done
  same=0; differ=0; list=""
  for shot in "$OUT/$name/n"/*.png; do
    [ -e "$shot" ] || continue
    b="$(basename "$shot")"
    if cmp -s "$shot" "$OUT/$name/w/$b"; then same=$((same + 1)); else differ=$((differ + 1)); list="$list $b"; fi
  done
  [ "$differ" -eq 0 ] || status=1
  echo "$name: $same same, $differ different$list (desktop $(tail -n 1 "$OUT/$name/n/log.txt"), web $(tail -n 1 "$OUT/$name/w/log.txt"))"
done
exit $status
