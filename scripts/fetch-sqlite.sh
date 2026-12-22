#!/bin/bash
# fetch-sqlite.sh: the pinned SQLite amalgamation in vendor/sqlite, which the desktop shell reads other browsers' files with
# (the Mac has its own). Safe to re-run; skips what is already there.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=3550000 YEAR=2026 SHA256="c3408626159420e3096ff78825648787eb92e3e1250ecbae1ea096cfeb1fd782" DEST=vendor/sqlite
[ "$(cat "$DEST/VERSION" 2>/dev/null)" != "$VERSION" ] || exit 0
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
echo "Downloading SQLite $VERSION..."
curl -fsSL -o "$TMP/sqlite.zip" "https://sqlite.org/$YEAR/sqlite-amalgamation-$VERSION.zip"
sum="$( (sha256sum "$TMP/sqlite.zip" 2>/dev/null || shasum -a 256 "$TMP/sqlite.zip") | cut -d' ' -f1)"
[ "$sum" = "$SHA256" ] || { echo "SQLite's archive isn't the pinned one: $sum" >&2; exit 1; }
unzip -q "$TMP/sqlite.zip" -d "$TMP/x"
rm -rf "$DEST"; mkdir -p "$DEST/include"
cp "$TMP/x/sqlite-amalgamation-$VERSION/sqlite3.c" "$DEST/"
cp "$TMP/x/sqlite-amalgamation-$VERSION/sqlite3.h" "$DEST/include/"
printf 'module SQLite3 {\n  header "sqlite3.h"\n  export *\n}\n' > "$DEST/include/module.modulemap"
echo "$VERSION" > "$DEST/VERSION"
