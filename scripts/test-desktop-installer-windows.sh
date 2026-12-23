#!/bin/bash
# test-desktop-installer-windows.sh [folder]: Yor's installer for Windows (scripts/package-windows.sh) on a made-up Yor, under
# Wine: installed, updated, also by itself, in the place of an installed Cra (alpha 4's own installer), refused while Yor is open, removed with the data or without, and every name in the
# registry. A first look before a Windows PC: the installer's own pages and Windows' Default apps aren't tried. Pictures of the
# uninstaller go in the folder. Then the names against Chromium's code when its checkout is there.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
python3 -I "$REPO/Tests/test_desktop_windows.py"
SRC="${CHROMIUM_WIN_ROOT:-$HOME/chromium-cra-win}/src"
[ ! -f "$SRC/chrome/installer/util/shell_util.cc" ] || { python3 -I "$REPO/desktop/windows/registration.py" check "$SRC"; echo "registration as Chromium's code: ok"; }
IMAGE=cra-wine-screen:2
podman image exists "$IMAGE" || { echo "run scripts/test-desktop-browser-windows.sh first: it makes the image with Wine and a screen" >&2; exit 2; }
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
SHOTS="${1:-$WORK/shots}"; mkdir -p "$SHOTS"; SHOTS="$(cd "$SHOTS" && pwd)"
IMAGE="$IMAGE" "$REPO/scripts/made-up-setups-windows.sh" "$WORK" 1.0.0-beta.1 1.0.1
# The Cra that people have: alpha 4's installer, from its own sources (docs/yor-name.md).
ALPHA4=c0b9fcd0e
mkdir "$WORK/alpha4"; git -C "$REPO" archive "$ALPHA4" LICENSE desktop/windows engine/chromium resources/licenses scripts | tar -xC "$WORK/alpha4"
IMAGE="$IMAGE" "$WORK/alpha4/scripts/made-up-setups-windows.sh" "$WORK/old" 0.1.0-alpha.4 0.1.0-alpha.5
# What presses the uninstaller's buttons.
cp "$REPO/desktop/tests/press_uninstaller.nsi" "$REPO/desktop/tests/old_cra.nsi" "$WORK/"
podman run --rm --network none --userns=keep-id --security-opt label=disable -e HOME=/tmp -v "$WORK":/work cra-nsis:3.11 sh -c "makensis -V2 -WX /work/press_uninstaller.nsi && makensis -V2 -WX /work/old_cra.nsi"
podman run --rm --init --network none --userns=keep-id --security-opt label=disable -v "$REPO":/src:ro -v "$WORK":/work:ro -v "$SHOTS":/shots -e HOME=/tmp/home \
  -e WINEDEBUG="${WINEDEBUG:--all}" -e WINEPREFIX=/tmp/home/wine -e WINEDLLOVERRIDES="mscoree,mshtml=" "$IMAGE" timeout 1500 bash -euo pipefail -c '
  mkdir -p /tmp/home; Xvfb :7 -screen 0 1240x800x24 >/dev/null 2>&1 & export DISPLAY=:7; sleep 1; openbox >/dev/null 2>&1 &
  wineboot -i >/dev/null 2>&1; wineserver -w
  python3 /src/desktop/tests/installer_test.py /work/out1/yor-setup-x64.exe /work/out2/yor-setup-x64.exe /work/press.exe /work/old/out1/cra-setup-x64.exe /work/links.exe'
