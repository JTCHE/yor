#!/bin/bash
# install.sh [remove]: Cra for this user only, no root: the program in ~/.local/opt/cra, its launcher and icons where the
# desktop looks. Again to update. `remove` takes them away and leaves the data (~/.config/cra).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
TO="$HOME/.local/opt/cra"; BIN="$HOME/.local/bin/cra"; ENTRY="$DATA/applications/cra.desktop"

refresh() {
  ! command -v update-desktop-database >/dev/null || update-desktop-database -q "$DATA/applications" || true
  ! command -v gtk-update-icon-cache >/dev/null || gtk-update-icon-cache -q -t -f "$DATA/icons/hicolor" 2>/dev/null || true
}

# Only what this script made is replaced or removed.
[ ! -e "$TO" ] || [ -f "$TO/.cra-package" ] || { echo "$TO isn't Cra's: move it first" >&2; exit 1; }
[ ! -e "$BIN" ] && [ ! -L "$BIN" ] || [ "$(readlink "$BIN")" = "$TO/cra-browser" ] || { echo "$BIN isn't Cra's: move it first" >&2; exit 1; }

if [ "${1:-}" = remove ]; then
  rm -rf "$TO" "$BIN" "$ENTRY"
  rm -f "$DATA"/icons/hicolor/*/apps/cra.png
  refresh
  echo "Cra is removed. Its data is still in ${XDG_CONFIG_HOME:-$HOME/.config}/cra."
  exit
fi

[ "$HERE" != "$TO" ] || { echo "run it from the folder of the new version" >&2; exit 1; }
mkdir -p "$(dirname "$TO")" "$(dirname "$BIN")" "$DATA/applications"
rm -rf "$TO.new"
cp -r "$HERE" "$TO.new"
# A Cra that is running keeps the files it has open.
rm -rf "$TO"; mv "$TO.new" "$TO"
ln -sfn "$TO/cra-browser" "$BIN"
sed "s|@PROGRAM@|\"$TO/cra-browser\"|" "$TO/linux/cra.desktop" > "$ENTRY"
for icon in "$TO"/linux/icons/*.png; do
  size="$(basename "$icon" .png)"
  install -Dm 644 "$icon" "$DATA/icons/hicolor/${size}x$size/apps/cra.png"
done
refresh
echo "Cra is installed: it is in the applications menu, or run $BIN"
