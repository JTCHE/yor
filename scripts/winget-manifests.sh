#!/bin/bash
# winget-manifests.sh <version> <folder>: winget's three manifests of a published release, in <folder>/manifests/y/YorBrowser/Yor/<version>,
# as microsoft/winget-pkgs has them (docs/package-repositories.md). <folder> may be a clone of it. It sends nothing.
# RELEASE=<folder>: a release downloaded already.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:?usage: $0 <version> <folder>}" TO="${2:?usage: $0 <version> <folder>}"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
"$REPO/scripts/release-sums.sh" "$VERSION" "$WORK"
sum="$(awk -v name="Yor-Setup-$VERSION.exe" '$2 == name { print toupper($1) }' "$WORK/SHA256SUMS")"
to="$TO/manifests/y/YorBrowser/Yor/$VERSION"; mkdir -p "$to"
# winget-pkgs has Windows' line endings.
for each in "$REPO"/desktop/repositories/winget/*.yaml; do sed "s/@VERSION@/$VERSION/g; s/@SHA256@/$sum/g; s/\$/\r/" "$each" > "$to/$(basename "$each")"; done
echo "$to"
case "$VERSION" in 0.1.0-beta.[12]) echo "This version tells Windows it is 0.1.0, which winget takes for later than every beta: begin with 0.1.0-beta.3." >&2 ;; esac
