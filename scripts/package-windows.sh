#!/bin/bash
# package-windows.sh [folder or zip] [output folder]: Cra's installer for Windows, made on Linux with NSIS
# (desktop/windows/yor.nsi): <output>/yor-setup-x64.exe, default build/windows. It takes what
# scripts/build-chromium-windows.sh zip makes, or that folder unpacked. VERSION, 0.1.0 or 0.1.0-alpha.1: what it says it is,
# and updates from; without one it never updates (docs/desktop-updates.md). Settings > Apps shows it, and winget compares it.
# FAST=1 compresses less, for a try. The installer isn't signed: SmartScreen warns about it.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
FROM="$(realpath "${1:-${CHROMIUM_WIN_ROOT:-$HOME/chromium-cra-win}/yor-win-x64.zip}")"
mkdir -p "${2:-$REPO/build/windows}"; OUT="$(cd "${2:-$REPO/build/windows}" && pwd)"
FULL="${VERSION:-}"; VERSION="${VERSION:-$(cat "$REPO/scripts/stable-version")}"; VERSION="${VERSION%%-*}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "VERSION must be three numbers: $VERSION" >&2; exit 2; }
IMAGE=cra-nsis:3.11
podman image exists "$IMAGE" || podman build -t "$IMAGE" - <<END
FROM docker.io/library/debian:trixie-slim
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends nsis && rm -rf /var/lib/apt/lists/*
END
WORK="$(mktemp -d "$OUT/.work.XXXXXX")"; trap 'rm -rf "$WORK"' EXIT

if [ -f "$FROM" ]; then
  mkdir "$WORK/unpacked"
  python3 -I -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$FROM" "$WORK/unpacked"
  FROM="$WORK/unpacked/Yor"
fi
for each in yor.exe chrome.dll yor/YorShell.dll yor/ui/index.html; do
  [ -f "$FROM/$each" ] || { echo "no $each in $FROM: is it Chromium alone?" >&2; exit 2; }
done
python3 -I "$REPO/desktop/windows/registration.py" nsis "$WORK/registration.nsh"
python3 -I "$REPO/engine/chromium/windows_icon.py" "$WORK/yor.ico" "$WORK/side.bmp"
echo "$VERSION" > "$WORK/mark"; echo "$FULL" > "$WORK/version"
rm -f "$OUT/yor-setup-x64.exe"
podman run --rm --init --network none --userns=keep-id --security-opt label=disable -e HOME=/tmp -v "$REPO":/repo:ro -v "$FROM":/yor:ro \
  -v "$WORK":/work:ro -v "$OUT":/out "$IMAGE" makensis -V2 -WX ${FAST:+-X"SetCompress off"} -DREPO=/repo -DYOR=/yor -DWORK=/work \
  -DOUT=/out/yor-setup-x64.exe -DVERSION="$VERSION" -DFULL="${FULL:-$VERSION}" ${PATIENCE:+-DPATIENCE="$PATIENCE"} -DSIZE="$(du -sk --apparent-size "$FROM" | cut -f1)" /repo/desktop/windows/yor.nsi
ls -lh "$OUT/yor-setup-x64.exe"
