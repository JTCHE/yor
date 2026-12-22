#!/bin/bash
# fetch-bergamot.sh [folder]: the pinned translator in vendor/bergamot (Bergamot in WebAssembly, Mozilla's build, and what
# unpacks its models), and copied into the folder when one is given: the interface's `translator`, beside worker.js. Safe to
# re-run; skips what is already there. The models aren't here: the shell downloads those the person asks for
# (resources/translation/models.json). resources/licenses/Bergamot.txt has their licences.
set -euo pipefail
cd "$(dirname "$0")/.."
DEST=vendor/bergamot
# name, SHA-256, address. build-desktop-windows.ps1 reads these lines too.
FILES="
bergamot-translator.wasm a3a89d9ad0a4ed8f27bf3e403701b23f5709816f6376438503f2fa5b0182c2dc https://firefox-settings-attachments.cdn.mozilla.net/main-workspace/translations-wasm/05082c31-aee8-4249-9e01-c1865afd7520.wasm
bergamot-translator.js faff1ef6285b0d26f01787776fd49299dfb756ecb9688aa990c250e66797b47d https://raw.githubusercontent.com/mozilla-firefox/firefox/0d97f3e479291358d4b87919a93799898a7022f0/toolkit/components/translations/bergamot-translator/bergamot-translator.js
fzstd.js fbea1c25c4413b620ca3f59e6037d9f6c675c5c7f690e4d660143188f686461d https://cdn.jsdelivr.net/npm/fzstd@0.1.1/umd/index.js
"
is() { [ "$( (sha256sum "$1" 2>/dev/null || shasum -a 256 "$1") | cut -d' ' -f1)" = "$2" ]; }
mkdir -p "$DEST"
while read -r name sum url; do
  [ -n "$name" ] || continue
  if ! { [ -f "$DEST/$name" ] && is "$DEST/$name" "$sum"; }; then
    echo "Downloading $name..."
    curl -fsSL -o "$DEST/$name.part" "$url"
    is "$DEST/$name.part" "$sum" || { rm -f "$DEST/$name.part"; echo "$name isn't the pinned one" >&2; exit 1; }
    mv "$DEST/$name.part" "$DEST/$name"
  fi
  [ -z "${1:-}" ] || cp "$DEST/$name" "$1/"
done <<< "$FILES"
