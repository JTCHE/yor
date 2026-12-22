#!/bin/bash
# update-key.sh: the key the desktop releases are signed with (docs/desktop-updates.md).
#   make <file>     by the person who publishes, once, on their computer: the private key in a new <file>, outside the
#                   repository, and the public one printed, for desktop/shell/UpdateKey.swift
#   sign <folder>   by the release workflow: <folder>/SHA256SUMS.sig, with the private key in DESKTOP_UPDATE_KEY
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
public() { openssl pkey -in "$1" -pubout -outform DER | tail -c 32 | base64; }
case "${1:-}" in
  make)
    file="$(realpath -m "${2:?usage: $0 make <file>}")"
    [ ! -e "$file" ] || { echo "$file is there already: a new key would have every installed Cra refuse the next versions" >&2; exit 1; }
    ! git -C "$(dirname "$file")" rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "$file would be in a repository: choose another place" >&2; exit 1; }
    (umask 077; openssl genpkey -algorithm ed25519 -out "$file")
    echo "The private key is in $file: keep a copy somewhere safe, and give it to GitHub:"
    echo "  gh secret set DESKTOP_UPDATE_KEY < $file"
    echo "In desktop/shell/UpdateKey.swift:"
    echo "  let updateKey = \"$(public "$file")\"" ;;
  sign)
    folder="${2:?usage: $0 sign <folder>}"
    known="$(sed -n 's/^let updateKey = "\(.*\)"$/\1/p' "${UPDATE_KEY_FILE:-$REPO/desktop/shell/UpdateKey.swift}")"
    if [ -z "$known" ] && [ -z "${DESKTOP_UPDATE_KEY:-}" ]; then echo "No key yet: the release isn't signed, and Cra will only tell of it (docs/desktop-updates.md)" >&2; exit 0; fi
    [ -n "$known" ] || { echo "desktop/shell/UpdateKey.swift has no public key: these builds could check nothing" >&2; exit 1; }
    [ -n "${DESKTOP_UPDATE_KEY:-}" ] || { echo "no DESKTOP_UPDATE_KEY: installed copies would refuse this release" >&2; exit 1; }
    key="$(mktemp)"; trap 'rm -f "$key"' EXIT
    printf '%s\n' "$DESKTOP_UPDATE_KEY" > "$key"
    [ "$(public "$key")" = "$known" ] || { echo "DESKTOP_UPDATE_KEY isn't the key of desktop/shell/UpdateKey.swift: installed copies would refuse this release" >&2; exit 1; }
    openssl pkeyutl -sign -inkey "$key" -rawin -in "$folder/SHA256SUMS" -out "$folder/SHA256SUMS.sig"
    [ "$(stat -c %s "$folder/SHA256SUMS.sig")" = 64 ]; echo "signed" ;;
  *) sed -n '2,5p' "$0" >&2; exit 2 ;;
esac
