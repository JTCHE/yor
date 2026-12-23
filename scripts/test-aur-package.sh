#!/bin/bash
# test-aur-package.sh <version> <release's folder>: scripts/aur-package.sh's PKGBUILD for a published release downloaded already, in an Arch
# container: built by makepkg as a normal user, read by namcap, installed by pacman with every library, in the place of yor-browser,
# and removed. BUILD=1: from GitHub, as anyone's computer does.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:?usage: $0 <version> <folder>}" FROM="$(cd "${2:?usage: $0 <version> <folder>}" && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/var/tmp}/yor-test-aur.XXXXXX")"; trap 'rm -rf "$WORK"' EXIT
RELEASE="$FROM" MAINTAINER="Test <test at example dot com>" "$REPO/scripts/aur-package.sh" "$VERSION" "$WORK/aur"
RELEASE="$FROM" "$REPO/scripts/aur-package.sh" "$VERSION" "$WORK/aur" > /dev/null
[ "$(head -1 "$WORK/aur/PKGBUILD")" = "# Maintainer: Test <test at example dot com>" ] || { echo "FAILED: the next version loses its maintainer" >&2; exit 1; }
podman run --rm --init --security-opt label=disable -v "$WORK/aur":/aur:ro -v "$FROM":/release:ro -e VERSION="$VERSION" -e BUILD="${BUILD:-}" docker.io/library/archlinux:latest bash -euo pipefail -c '
  fail() { echo "FAILED: $*"; exit 1; }
  quiet() { "$@" > /tmp/out 2>&1 || { tail -30 /tmp/out; fail "$*"; }; }
  quiet pacman -Syu --noconfirm --needed base-devel namcap
  useradd -m builder; cp -r /aur /home/builder/aur; chown -R builder /home/builder/aur
  echo "builder ALL=(ALL) NOPASSWD: /usr/bin/pacman" > /etc/sudoers.d/builder
  # makepkg takes a file that is there already, and compares its sum.
  [ -n "$BUILD" ] || cp /release/yor-browser-*.pkg.tar.zst /home/builder/aur/
  as() { su builder -c "cd ~/aur && $1"; }
  as "makepkg --printsrcinfo" | diff - /aur/.SRCINFO || fail ".SRCINFO is not the PKGBUILD’s"
  quiet as "PKGEXT=.pkg.tar makepkg --noconfirm -s"
  as "namcap PKGBUILD yor-browser-bin-*.pkg.tar" | sort | uniq -c
  # Over the package of the release itself, which it takes the place of.
  quiet pacman -U --noconfirm /release/yor-browser-*.pkg.tar.zst
  pacman -U /home/builder/aur/yor-browser-bin-*.pkg.tar < <(yes) > /tmp/out 2>&1 || { tail -30 /tmp/out; fail "does not install"; }
  pacman -Q yor-browser-bin; ! pacman -Qq | grep -qx yor-browser || fail "both are installed"
  [ "$(cat /opt/yor/yor/version)" = "$VERSION" ] || fail "another version"
  ! ldd /opt/yor/yor-browser /opt/yor/yor/*.so | grep "not found" || fail "a library no dependency brings"
  [ ! -e /opt/yor/yor/install-package.sh ] || fail "Yor would install its own updates over it"
  [ -f /usr/share/licenses/yor-browser-bin/LICENSE ] && [ -f /usr/share/applications/yor.desktop ] || fail "the files"
  [ -z "$(find /opt/yor /usr/share/applications/yor.desktop ! -user root -print -quit)" ] || fail "files that are not root’s"
  quiet pacman -R --noconfirm yor-browser-bin
  [ ! -e /opt/yor ] && [ ! -e /usr/bin/yor-browser ] || fail "something is left"
  echo "ok: yor-browser-bin"'
