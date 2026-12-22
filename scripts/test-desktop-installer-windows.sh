#!/bin/bash
# test-desktop-installer-windows.sh: Cra's installer for Windows (scripts/package-windows.sh) on a made-up Cra, under Wine:
# installed, updated, refused while Cra is open, removed, and every name in the registry. A first look before a Windows PC:
# the pages themselves and Windows' Default apps aren't tried. Then the names against Chromium's code when its checkout is there.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
python3 -I "$REPO/Tests/test_desktop_windows.py"
SRC="${CHROMIUM_WIN_ROOT:-$HOME/chromium-cra-win}/src"
[ ! -f "$SRC/chrome/installer/util/shell_util.cc" ] || { python3 -I "$REPO/desktop/windows/registration.py" check "$SRC"; echo "registration as Chromium's code: ok"; }
podman image exists cra-wine || { echo "run scripts/test-desktop-shell-windows.sh first: it makes the image with Wine" >&2; exit 2; }
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
tree() { local to="$1/Cra"; shift; mkdir -p "$to/cra/ui" "$to/locales"; for each in chrome.dll cra/CraShell.dll cra/ui/index.html "$@"; do echo "$each" > "$to/$each"; done; }
tree "$WORK/one" "locales/old one.pak"; tree "$WORK/two" locales/new.pak
# A program that stays open, to stand for the browser: Wine's own command line.
podman run --rm cra-wine cat /usr/lib/wine/x86_64-windows/cmd.exe > "$WORK/chrome.exe"
for each in one two; do cp "$WORK/chrome.exe" "$WORK/$each/Cra/"; done
(cd "$WORK/two" && python3 -I -m zipfile -c two.zip Cra)
PATIENCE=6 FAST=1 VERSION=1.0.0 "$REPO/scripts/package-windows.sh" "$WORK/one/Cra" "$WORK/out1" >/dev/null
PATIENCE=6 FAST=1 VERSION=1.0.1 "$REPO/scripts/package-windows.sh" "$WORK/two/two.zip" "$WORK/out2" >/dev/null
podman run --rm --init --network none --userns=keep-id --security-opt label=disable -v "$REPO":/src:ro -v "$WORK":/work:ro -e HOME=/tmp/home \
  -e WINEDEBUG="${WINEDEBUG:--all}" -e WINEPREFIX=/tmp/home/wine -e WINEDLLOVERRIDES="mscoree,mshtml=" cra-wine timeout 300 bash -euo pipefail -c '
  mkdir -p /tmp/home; wineboot -i >/dev/null 2>&1; wineserver -w; python3 /src/desktop/tests/installer_test.py /work/out1/cra-setup-x64.exe /work/out2/cra-setup-x64.exe'
