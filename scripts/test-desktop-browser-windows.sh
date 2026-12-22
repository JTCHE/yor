#!/bin/bash
# test-desktop-browser-windows.sh <Cra's folder> [output folder]: the whole browser for Windows, started under Wine on a virtual
# screen: its interface loads, its shell answers, a page opens. <output>: the log and a picture of the window. A first look before
# a Windows PC, not in its place: Wine has no sandbox for Chromium and draws without a graphics card.
set -euo pipefail
FROM="$(cd "${1:?usage: $0 <folder with chrome.exe> [output folder]}" && pwd)"; mkdir -p "${2:-build/wine}"; OUT="$(cd "${2:-build/wine}" && pwd)"
[ -f "$FROM/chrome.exe" ] && [ -f "$FROM/cra/CraShell.dll" ] || { echo "no Cra in $FROM" >&2; exit 2; }
REPO="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE=cra-wine-screen:1
podman image exists "$IMAGE" || podman build -t "$IMAGE" - <<'END'
FROM docker.io/library/archlinux:latest
RUN pacman -Syu --noconfirm wine python python-websockets xorg-server-xvfb openbox imagemagick curl ttf-liberation ttf-dejavu && pacman -Scc --noconfirm
END
podman run --rm --init --network none --userns=keep-id --security-opt label=disable --shm-size=2g -v "$FROM":/cra:ro -v "$OUT":/out \
  -v "$REPO/.build/desktop-windows/wine/userenv.dll":/userenv.dll:ro -v "$REPO/desktop/tests/wine_browser.py":/wine_browser.py:ro \
  -e HOME=/tmp/home -e WINEPREFIX=/tmp/home/wine -e WINEDEBUG="${WINEDEBUG:--all}" -e WINEDLLOVERRIDES="userenv=n,b;mscoree,mshtml=" -e FLAGS="${FLAGS:-}" "$IMAGE" \
  timeout "${LIMIT:-170}" bash -uo pipefail -c '
  mkdir -p /tmp/home /tmp/data; Xvfb :7 -screen 0 1280x820x24 >/dev/null 2>&1 & export DISPLAY=:7; sleep 1; openbox >/dev/null 2>&1 &
  wineboot -i >/dev/null 2>&1; wineserver -w
  cp -r /cra /tmp/Cra; cp /userenv.dll /tmp/Cra/
  export CRA_DATA_DIR="Z:\\tmp\\data"
  wine /tmp/Cra/chrome.exe --no-sandbox --disable-gpu --remote-debugging-port=9333 --enable-logging=stderr --window-size=1200,760 $FLAGS > /out/log.txt 2>&1 &
  python3 /wine_browser.py; status=$?
  import -window root /out/window.png || true; ls -R /tmp/data | head -20 > /out/data.txt
  wineserver -k; exit $status'
