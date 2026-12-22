#!/bin/bash
# desktop-ui.sh [test|build|dev]: the desktop interface (desktop/ui) in a Node container. `test` (default) checks the types
# and runs the tests; `dev` serves it with a stand-in shell on http://localhost:5173.
set -euo pipefail
UI="$(cd "$(dirname "$0")/../desktop/ui" && pwd)"
run() {
  podman run --rm --init --userns=keep-id -e HOME=/tmp -e npm_config_update_notifier=false "${PORTS[@]}" -v "$UI":/ui:z -v "$UI/../../resources":/resources:ro -v "$UI/../../engine/chromium/branding/desktop":/engine/chromium/branding/desktop:ro -v "$UI/../../Packages":/Packages:ro -v "$UI/../../Sources":/Sources:ro -w /ui \
    docker.io/library/node:24-slim bash -euo pipefail -c "$1"
}
PORTS=()
install='if [ -f package-lock.json ]; then [ node_modules/.package-lock.json -nt package-lock.json ] || npm ci --no-audit --no-fund; else npm install --no-audit --no-fund; fi'
case "${1:-test}" in
  test) run "$install; npm run check & check=\$!; npm test; wait \$check" ;;
  build) run "$install; npm run build" ;;
  dev) PORTS=(-p 127.0.0.1:5173:5173); run "$install; npm run dev -- --host 0.0.0.0" ;;
  *) echo "usage: $0 [test|build|dev]" >&2; exit 2 ;;
esac
