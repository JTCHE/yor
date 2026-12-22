#!/bin/bash
# package-linux.sh [folder]: Yor for Linux as people get it (default: build/linux): <folder>/yor, the browser with only
# what it needs to run, and <folder>/yor-linux-x64.tar.zst of it. install.sh in it puts it in the person's own folders.
# VERSION, 0.1.0-alpha.1: what it says it is, and updates from; without one it never updates (docs/desktop-updates.md).
# Needs the built Chromium (scripts/build-chromium-linux.sh), or one of scripts/desktop-engine.sh fetch in ENGINE, and the interface (scripts/desktop-ui.sh build).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "${1:-$REPO/build/linux}"; OUT="$(cd "${1:-$REPO/build/linux}" && pwd)"; TO="$OUT/yor"
[ ! -e "$TO" ] || [ -f "$TO/.yor-package" ] || { echo "$TO isn't a package of Yor's" >&2; exit 2; }
rm -rf "$TO"; mkdir "$TO"

if [ -n "${ENGINE:-}" ]; then cp -a "$ENGINE/." "$TO/"; else "$REPO/scripts/desktop-engine.sh" pack linux "$TO"; fi
mkdir -p "$TO/linux/icons"; touch "$TO/.yor-package"

"$REPO/scripts/assemble-desktop-linux.sh" "$TO"
install -m 644 "$REPO/desktop/linux/update.sh" "$TO/yor/update.sh"
install -m 755 "$REPO/desktop/linux/install-package.sh" "$TO/yor/install-package.sh"
rm -f "$TO/yor/version"; [ -z "${VERSION:-}" ] || echo "$VERSION" > "$TO/yor/version"
cp "$REPO/desktop/linux/yor.desktop" "$TO/linux/"
for size in 16 24 32 48 64 128 256; do cp "$REPO/engine/chromium/branding/desktop/$size.png" "$TO/linux/icons/$size.png"; done
install -m 755 "$REPO/desktop/linux/install.sh" "$TO/install.sh"
cp "$REPO/LICENSE" "$TO/"
cp -r "$REPO/resources/licenses" "$TO/licenses"
tar -C "$OUT" --zstd -cf "$OUT/yor-linux-x64.tar.zst" yor
du -sh "$TO" "$OUT/yor-linux-x64.tar.zst"
