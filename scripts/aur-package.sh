#!/bin/bash
# aur-package.sh <version> <folder>: what the AUR's yor-browser-bin is made of, for a published release: PKGBUILD, .SRCINFO and LICENSE,
# written in <folder>, which may be the clone of the AUR's repository (docs/package-repositories.md). It sends nothing.
# MAINTAINER="Name <address at domain dot tld>": the PKGBUILD's first line. RELEASE=<folder>: a release downloaded already.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:?usage: $0 <version> <folder>}"; mkdir -p "${2:?usage: $0 <version> <folder>}"; TO="$(cd "$2" && pwd)"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
"$REPO/scripts/release-sums.sh" "$VERSION" "$WORK"
sum="$(awk -v name="yor-browser-${VERSION/-/}-1-x86_64.pkg.tar.zst" '$2 == name { print $1 }' "$WORK/SHA256SUMS")"
[ -n "$sum" ] || { echo "that release has no Arch package" >&2; exit 1; }
# The maintainer of a package that is there already stays.
known="$(sed -n '1s/^# Maintainer: //p' "$TO/PKGBUILD" 2>/dev/null || true)"
MAINTAINER="${MAINTAINER:-${known:-Your Name <address at domain dot tld>}}" SUM="$sum" VERSION="$VERSION" python3 -I - "$REPO/desktop/repositories/aur/PKGBUILD" "$TO/PKGBUILD" <<'END'
import os, sys
text = open(sys.argv[1], encoding="utf-8").read()
for mark, name in (("@MAINTAINER@", "MAINTAINER"), ("@VERSION@", "VERSION"), ("@SHA256@", "SUM")):
    text = text.replace(mark, os.environ[name])
open(sys.argv[2], "w", encoding="utf-8").write(text)
END
cp "$REPO/desktop/repositories/aur/LICENSE" "$TO/LICENSE"
if command -v makepkg >/dev/null; then (cd "$TO" && makepkg --printsrcinfo) > "$WORK/srcinfo"
else podman run --rm --network none --security-opt label=disable -v "$TO":/aur:ro -w /aur -u 1000 docker.io/library/archlinux:latest makepkg --printsrcinfo > "$WORK/srcinfo"; fi
cp "$WORK/srcinfo" "$TO/.SRCINFO"
echo "$TO: yor-browser-bin ${VERSION/-/}"
! grep -q "Your Name" "$TO/PKGBUILD" || echo "The PKGBUILD's first line still needs its maintainer."
