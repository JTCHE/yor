#!/bin/bash
# fetch-quickjs.sh: the pinned QuickJS (quickjs-ng, one C file) in vendor/quickjs, which the desktop shell runs live folder
# plugins with (the Mac has JavaScriptCore). Safe to re-run; skips what is already there.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=0.18.0 SHA256="6c05066a6b62b483e2ba0f83d7a16688c6958182b214bfd693529434cef84a9e" DEST=vendor/quickjs
[ "$(cat "$DEST/VERSION" 2>/dev/null)" != "$VERSION" ] || exit 0
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
echo "Downloading QuickJS $VERSION..."
curl -fsSL -o "$TMP/quickjs.zip" "https://github.com/quickjs-ng/quickjs/releases/download/v$VERSION/quickjs-amalgam.zip"
sum="$( (sha256sum "$TMP/quickjs.zip" 2>/dev/null || shasum -a 256 "$TMP/quickjs.zip") | cut -d' ' -f1)"
[ "$sum" = "$SHA256" ] || { echo "QuickJS's archive isn't the pinned one: $sum" >&2; exit 1; }
unzip -q "$TMP/quickjs.zip" -d "$TMP/x"
rm -rf "$DEST"; mkdir -p "$DEST/include"
cp "$TMP/x/quickjs-amalgam.c" "$DEST/"
cp "$TMP/x/quickjs.h" "$DEST/include/"
printf 'module QuickJS {\n  header "quickjs.h"\n  export *\n}\n' > "$DEST/include/module.modulemap"
echo "$VERSION" > "$DEST/VERSION"
