#!/bin/bash
# release-sums.sh <version> <folder>: a published release's SHA256SUMS in <folder>, once its signature is found to be that of
# desktop/shell/UpdateKey.swift's key and its version the one asked for. RELEASE=<folder>: a release downloaded already.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:?usage: $0 <version> <folder>}" TO="${2:?usage: $0 <version> <folder>}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-z]+\.[0-9]+)?$ ]] || { echo "$VERSION isn't like 0.1.0-beta.3" >&2; exit 2; }
for each in SHA256SUMS SHA256SUMS.sig; do
  if [ -n "${RELEASE:-}" ]; then cp "$RELEASE/$each" "$TO/$each"
  else curl -fsSL --retry 3 -o "$TO/$each" "https://github.com/yorbrowser/yor/releases/download/desktop-v$VERSION/$each"; fi
done
key="$(sed -n 's/^let updateKey = "\(.*\)"$/\1/p' "${UPDATE_KEY_FILE:-$REPO/desktop/shell/UpdateKey.swift}")"
# Ed25519's fixed heading, then the 32 bytes.
{ printf '\x30\x2a\x30\x05\x06\x03\x2b\x65\x70\x03\x21\x00'; base64 -d <<< "$key"; } > "$TO/.key"
openssl pkeyutl -verify -pubin -keyform DER -inkey "$TO/.key" -rawin -in "$TO/SHA256SUMS" -sigfile "$TO/SHA256SUMS.sig" > /dev/null || { echo "SHA256SUMS isn't signed with Yor's key" >&2; exit 1; }
rm "$TO/.key"
grep -q "  Yor-Setup-$VERSION.exe\$" "$TO/SHA256SUMS" || { echo "SHA256SUMS is another version's" >&2; exit 1; }
