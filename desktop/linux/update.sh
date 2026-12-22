#!/bin/sh
# update.sh <process> <new> <Yor> <1: open it after>: once that process has ended, <new>, a folder or an AppImage, takes
# <Yor>'s place. Yor runs it as it quits (desktop/shell/Updates.swift). At any failure the old one is there and opens.
process="$1" new="$2" target="$3" open="$4"
# Closing the terminal Yor was started from doesn't stop it.
trap '' HUP
n=0
while kill -0 "$process" 2>/dev/null; do
  n=$((n + 1)); [ "$n" -lt 600 ] || exit 1
  sleep 0.1
done
swap() {
  [ -e "$new" ] && [ -e "$target" ] || return 1
  rm -rf "$target.yor-new" "$target.yor-old"
  # From another disk this is a copy; what follows is not.
  mv "$new" "$target.yor-new" || { rm -rf "$target.yor-new"; return 1; }
  if [ -d "$target" ]; then
    # Unpacked by hand when it was Cra: what opens it still says cra-browser (scripts/for-installed-cra.sh).
    if grep -qs yor-browser "$target/cra-browser"; then cp -p "$target/cra-browser" "$target.yor-new/" || true; fi
    mv "$target" "$target.yor-old" || { rm -rf "$target.yor-new"; return 1; }
    mv "$target.yor-new" "$target" || { mv "$target.yor-old" "$target"; return 1; }
    rm -rf "$target.yor-old"
  else
    mv -f "$target.yor-new" "$target"
  fi
}
swap; done=$?
[ "$open" = 1 ] || exit "$done"
[ ! -d "$target" ] || target="$target/yor-browser"
exec "$target"
