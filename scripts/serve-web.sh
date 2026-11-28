#!/usr/bin/env bash
# Serves the web build (build/web/, from scripts/build-web.sh) on this machine:
# open http://localhost:8080/ in a browser.
#
#   scripts/serve-web.sh [--port N] [--lan] [--help]
#
# --port N  the port (default 8080).
# --lan     also listen on this machine's network address, so a phone or
#           tablet on the same network can open http://<this machine>:N/.
#
# A plain static server is enough (the build uses no threads, so it needs no
# cross-origin isolation headers). Python's http.server serves .wasm with the
# right type.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
PORT=8080
BIND=127.0.0.1
while [ $# -gt 0 ]; do
  case "$1" in
    --port) PORT="$2"; shift 2 ;;
    --lan) BIND=0.0.0.0; shift ;;
    -h|--help) sed -n '2,/^set -e/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
  esac
done

SITE="$ROOT/build/web"
[ -f "$SITE/index.html" ] || { echo "No web build in $SITE: run scripts/build-web.sh first." >&2; exit 1; }
PY="$(command -v python3 || command -v python)"
echo "Serving $SITE at http://localhost:$PORT/ (Ctrl+C stops)"
exec "$PY" -m http.server "$PORT" --bind "$BIND" --directory "$SITE"
