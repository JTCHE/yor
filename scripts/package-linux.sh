#!/bin/bash
# package-linux.sh [folder]: Cra for Linux as people get it (default: build/linux): <folder>/cra, the browser with only
# what it needs to run, and <folder>/cra-linux-x64.tar.zst of it. install.sh in it puts it in the person's own folders.
# Needs the built Chromium (scripts/build-chromium-linux.sh) and the interface (scripts/desktop-ui.sh build).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
FROM="${CHROMIUM_ROOT:-$HOME/chromium-cra}/src/out/Cra_linux_x64"
mkdir -p "${1:-$REPO/build/linux}"; OUT="$(cd "${1:-$REPO/build/linux}" && pwd)"; TO="$OUT/cra"
[ ! -e "$TO" ] || [ -f "$TO/.cra-package" ] || { echo "$TO isn't a package of Cra's" >&2; exit 2; }
rm -rf "$TO"; mkdir -p "$TO/locales" "$TO/linux/icons"; touch "$TO/.cra-package"

# As Chrome's own Linux packages (chrome/installer/linux/BUILD.gn, packaging_files).
# Not named cra: the folder of the shell and the interface is.
strip -o "$TO/cra-browser" "$FROM/chrome"
for each in chrome_crashpad_handler libEGL.so libGLESv2.so libvk_swiftshader.so libvulkan.so.1 libqt5_shim.so libqt6_shim.so; do strip -o "$TO/$each" "$FROM/$each"; done
cp "$FROM"/{chrome_100_percent.pak,chrome_200_percent.pak,resources.pak,icudtl.dat,v8_context_snapshot.bin,vk_swiftshader_icd.json} "$TO/"
cp "$FROM"/locales/*.pak "$TO/locales/"
cp -r "$FROM/MEIPreload" "$TO/"
chmod 755 "$TO/cra-browser" "$TO/chrome_crashpad_handler"

"$REPO/scripts/assemble-desktop-linux.sh" "$TO"
cp "$REPO/desktop/linux/cra.desktop" "$TO/linux/"
for size in 16 24 48 64 128 256; do cp "$REPO/engine/chromium/branding/theme/chromium/product_logo_$size.png" "$TO/linux/icons/$size.png"; done
install -m 755 "$REPO/desktop/linux/install.sh" "$TO/install.sh"
cp "$REPO/LICENSE" "$TO/"
cp -r "$REPO/resources/licenses" "$TO/licenses"
tar -C "$OUT" --zstd -cf "$OUT/cra-linux-x64.tar.zst" cra
du -sh "$TO" "$OUT/cra-linux-x64.tar.zst"
