#!/bin/bash
# made-up-setups-windows.sh <new folder> <version> <next version>: two of Yor's installers for Windows, <folder>/out1 and out2, of a
# made-up Yor that is only a few files, for test-desktop-installer-windows.sh and test-desktop-shell-windows.sh. Its browser is
# Wine's own command line, a program that stays open, or with SAYS=1 one that only leaves the file "opened" beside it. They wait
# 3 seconds for a folder another program has, not a minute.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$1"
mkdir -p "$WORK"
tree() { local to="$1/Yor"; shift; mkdir -p "$to/yor/ui" "$to/locales"; for each in chrome.dll yor/YorShell.dll yor/ui/index.html "$@"; do echo "$each" > "$to/$each"; done; }
tree "$WORK/one" "locales/old one.pak"; tree "$WORK/two" locales/new.pak
podman run --rm "${IMAGE:-cra-wine}" cat /usr/lib/wine/x86_64-windows/cmd.exe > "$WORK/yor.exe"
says() {
  printf '%s\n' 'Unicode true' 'Name Yor' 'OutFile yor.exe' 'RequestExecutionLevel user' 'SilentInstall silent' Section 'FileOpen $0 "$EXEDIR\opened" w' 'FileClose $0' SectionEnd > "$WORK/browser.nsi"
  podman run --rm --network none --userns=keep-id --security-opt label=disable -e HOME=/tmp -v "$WORK":/work cra-nsis:3.11 makensis -V2 -WX /work/browser.nsi
}
[ -z "${SAYS:-}" ] || says
for each in one two; do cp "$WORK/yor.exe" "$WORK/$each/Yor/"; done
(cd "$WORK/two" && python3 -I -m zipfile -c two.zip Yor)
PATIENCE=6 FAST=1 VERSION="$2" "$REPO/scripts/package-windows.sh" "$WORK/one/Yor" "$WORK/out1" >/dev/null
PATIENCE=6 FAST=1 VERSION="$3" "$REPO/scripts/package-windows.sh" "$WORK/two/two.zip" "$WORK/out2" >/dev/null
