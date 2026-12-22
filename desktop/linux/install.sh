#!/bin/bash
# install.sh [remove]: Yor for this user only, no root: the program in ~/.local/opt/yor, its launcher and icons where the
# desktop looks. Again to update. An installed Cra, as Yor was called, gives it its place. `remove` takes them away and leaves the data
# (~/.config/yor and ~/.local/share/Yor).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}" CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
TO="$HOME/.local/opt/yor"; BIN="$HOME/.local/bin/yor-browser"; ENTRY="$DATA/applications/yor.desktop"
OLD="$HOME/.local/opt/cra"

refresh() {
  ! command -v update-desktop-database >/dev/null || update-desktop-database -q "$DATA/applications" || true
  ! command -v gtk-update-icon-cache >/dev/null || gtk-update-icon-cache -q -t -f "$DATA/icons/hicolor" 2>/dev/null || true
}
# What Cra's own install.sh put there, and nothing else. The data stays: Yor takes it as it starts (DesktopDataFolders).
leave_cra() {
  [ -f "$OLD/.cra-package" ] || return 0
  if [ "$(readlink "$HOME/.local/bin/cra-browser")" = "$OLD/cra-browser" ]; then rm -f "$HOME/.local/bin/cra-browser"; fi
  if grep -qsF "$OLD/cra-browser" "$DATA/applications/cra.desktop"; then
    rm -f "$DATA/applications/cra.desktop" "$DATA"/icons/hicolor/*/apps/cra.png
    # It stays the default browser if it was. Twice: two names in a row share the ";" between them.
    for list in "$CONFIG"/*mimeapps.list "$DATA/applications/mimeapps.list"; do
      [ ! -f "$list" ] || sed -i --follow-symlinks -E 's/([=;])cra\.desktop(;|$)/\1yor.desktop\2/g; s/([=;])cra\.desktop(;|$)/\1yor.desktop\2/g' "$list"
    done
  fi
  rm -rf "$OLD"
}

# In a function: bash has read all of it before the folder it may be in goes.
main() {
  # Only what this script made is replaced or removed.
  [ ! -e "$TO" ] || [ -f "$TO/.yor-package" ] || { echo "$TO isn't Yor's: move it first" >&2; exit 1; }
  [ ! -e "$BIN" ] && [ ! -L "$BIN" ] || [ "$(readlink "$BIN")" = "$TO/yor-browser" ] || { echo "$BIN isn't Yor's: move it first" >&2; exit 1; }

  if [ "${1:-}" = remove ]; then
    rm -rf "$TO" "$BIN" "$ENTRY"
    rm -f "$DATA"/icons/hicolor/*/apps/yor.png
    refresh
    echo "Yor is removed. Its data is still in $CONFIG/yor and $DATA/Yor."
    exit
  fi

  [ "$HERE" != "$TO" ] || { echo "run it from the folder of the new version" >&2; exit 1; }
  mkdir -p "$(dirname "$TO")" "$(dirname "$BIN")" "$DATA/applications"
  rm -rf "$TO.new"
  cp -r "$HERE" "$TO.new"
  # Only there for a Cra that updates to Yor (scripts/for-installed-cra.sh).
  rm -rf "$TO.new/cra-browser" "$TO.new/cra" "$TO.new/.cra-package"
  # A Yor that is running keeps the files it has open.
  rm -rf "$TO"; mv "$TO.new" "$TO"
  ln -sfn "$TO/yor-browser" "$BIN"
  sed "s|@PROGRAM@|\"$TO/yor-browser\"|" "$TO/linux/yor.desktop" > "$ENTRY"
  for icon in "$TO"/linux/icons/*.png; do
    size="$(basename "$icon" .png)"
    install -Dm 644 "$icon" "$DATA/icons/hicolor/${size}x$size/apps/yor.png"
  done
  leave_cra
  refresh
  echo "Yor is installed: it is in the applications menu, or run $BIN"
  # Yor works on Cra's folders until then, and takes them at the start after.
  if [ -L "$CONFIG/cra/Chromium/SingletonLock" ]; then echo "If Cra is open, close it before you start Yor."; fi
  exit
}
main "$@"
