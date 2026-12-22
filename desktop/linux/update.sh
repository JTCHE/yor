#!/bin/sh
# update.sh <process> <new> <Cra> <1: open it after>: once that process has ended, <new>, a folder or an AppImage, takes
# <Cra>'s place. Cra runs it as it quits (desktop/shell/Updates.swift). At any failure the old one is there and opens.
process="$1" new="$2" target="$3" open="$4"
# Closing the terminal Cra was started from doesn't stop it.
trap '' HUP
n=0
while kill -0 "$process" 2>/dev/null; do
  n=$((n + 1)); [ "$n" -lt 600 ] || exit 1
  sleep 0.1
done
swap() {
  [ -e "$new" ] && [ -e "$target" ] || return 1
  rm -rf "$target.cra-new" "$target.cra-old"
  # From another disk this is a copy; what follows is not.
  mv "$new" "$target.cra-new" || { rm -rf "$target.cra-new"; return 1; }
  if [ -d "$target" ]; then
    mv "$target" "$target.cra-old" || { rm -rf "$target.cra-new"; return 1; }
    mv "$target.cra-new" "$target" || { mv "$target.cra-old" "$target"; return 1; }
    rm -rf "$target.cra-old"
  else
    mv -f "$target.cra-new" "$target"
  fi
}
swap; done=$?
[ "$open" = 1 ] || exit "$done"
[ ! -d "$target" ] || target="$target/cra-browser"
exec "$target"
