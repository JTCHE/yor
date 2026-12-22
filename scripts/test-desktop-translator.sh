#!/bin/bash
# test-desktop-translator.sh [models]: page translation in a real Chromium, without the shell: what is done in a page
# (desktop/ui/public/translator/page.js), and with `models`, the translator itself on Mozilla's French, German and English
# models, which it downloads once into vendor/translation-models (100 MB). The browser is the one scripts/build-chromium-linux.sh
# made, or CHROME_DIR's; it has no network. scripts/test-desktop-browser.sh's translate_test has the whole.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
CHROME_DIR="${CHROME_DIR:-${CHROMIUM_ROOT:-$HOME/chromium-cra}/src/out/Cra_linux_x64}"
IMAGE="cra-chromium-deps:${CHROMIUM_TAG:-159.0.8154.113}"
UI="$(mktemp -d "${TMPDIR:-/var/tmp}/translator.XXXXXX")"; trap 'rm -rf "$UI"' EXIT
cp "$REPO"/desktop/ui/public/translator/* "$UI/"
"$REPO/scripts/fetch-bergamot.sh" "$UI"
ARGS=()
if [ "${1:-}" = models ]; then
  python3 -I "$REPO/scripts/translation-models.py" fetch "$REPO/vendor/translation-models" fr-en en-fr de-en
  ARGS=(/models)
fi
mkdir -p "$REPO/vendor/translation-models"
podman run --rm --init --network none --userns=keep-id --security-opt label=disable --shm-size=1g -e HOME=/tmp/home \
  -v "$UI":/ui:ro -v "$REPO/desktop/tests":/tests:ro -v "$REPO/vendor/translation-models":/models:ro -v "$CHROME_DIR":/chrome:ro \
  -v "${CHROMIUM_ROOT:-$HOME/chromium-cra}/src/third_party/node/linux/node-linux-x64":/node:ro "$IMAGE" \
  bash -c 'mkdir -p "$HOME"; timeout 120 /node/bin/node /tests/translator_engine.mjs /chrome/chrome /ui "$@"' - "${ARGS[@]}"
