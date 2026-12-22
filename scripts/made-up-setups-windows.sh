#!/bin/bash
# made-up-setups-windows.sh <new folder> <version> <next version>: two of Cra's installers for Windows, <folder>/out1 and out2, of a
# made-up Cra that is only a few files, for test-desktop-installer-windows.sh and test-desktop-shell-windows.sh. Its browser is
# Wine's own command line: a program that stays open. They wait 3 seconds for a folder another program has, not a minute.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$1"
mkdir -p "$WORK"
tree() { local to="$1/Cra"; shift; mkdir -p "$to/cra/ui" "$to/locales"; for each in chrome.dll cra/CraShell.dll cra/ui/index.html "$@"; do echo "$each" > "$to/$each"; done; }
tree "$WORK/one" "locales/old one.pak"; tree "$WORK/two" locales/new.pak
podman run --rm "${IMAGE:-cra-wine}" cat /usr/lib/wine/x86_64-windows/cmd.exe > "$WORK/chrome.exe"
for each in one two; do cp "$WORK/chrome.exe" "$WORK/$each/Cra/"; done
(cd "$WORK/two" && python3 -I -m zipfile -c two.zip Cra)
PATIENCE=6 FAST=1 VERSION="$2" "$REPO/scripts/package-windows.sh" "$WORK/one/Cra" "$WORK/out1" >/dev/null
PATIENCE=6 FAST=1 VERSION="$3" "$REPO/scripts/package-windows.sh" "$WORK/two/two.zip" "$WORK/out2" >/dev/null
