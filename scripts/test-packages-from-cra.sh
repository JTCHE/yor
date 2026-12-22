#!/bin/bash
# test-packages-from-cra.sh [debian] [fedora] [arch]: a distribution's package of Yor installed over alpha 4's cra-browser takes its place
# (docs/yor-name.md), and its version is the later one. Both have a few made-up files, made with their own nfpm.yaml and without
# their dependencies: scripts/test-packages-linux.sh tries the real one.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
ALPHA4=c0b9fcd0e
podman image exists cra-packages:1 || { echo "run scripts/package-linux-distros.sh first: it makes the image" >&2; exit 2; }
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
mkdir "$WORK/alpha4" "$WORK/out"; git -C "$REPO" archive "$ALPHA4" desktop/linux | tar -xC "$WORK/alpha4"
make() {  # <name> <version> <desktop/linux>
  local stage="$WORK/stage-$1"
  mkdir -p "$stage/opt/$1" "$stage/usr/share/applications"; echo "$2" > "$stage/opt/$1/$1-browser"; touch "$stage/opt/$1/.$1-package"
  sed "s|@PROGRAM@|/opt/$1/$1-browser|" "$3/$1.desktop" > "$stage/usr/share/applications/$1.desktop"
  [ ! -f "$3/packages/cra.desktop" ] || cp "$3/packages/cra.desktop" "$stage/usr/share/applications/"
  podman run --rm --network none --userns=keep-id --security-opt label=disable -v "$stage":/stage:ro -v "$3/packages":/packages:ro -v "$WORK/out":/out -e VERSION="$2" -e MAINTAINER="Test <noreply@github.com>" cra-packages:1 \
    bash -euc 'for kind in deb rpm; do nfpm package --config /packages/nfpm.yaml --packager $kind --target /out/ >/dev/null; done
      # As package-linux-distros.sh.
      sed "s/^version_schema: semver/version_schema: none/" /packages/nfpm.yaml > /tmp/arch.yaml; VERSION="${VERSION/-/}" nfpm package --config /tmp/arch.yaml --packager archlinux --target /out/ >/dev/null'
}
make cra 0.1.0-alpha.4 "$WORK/alpha4/desktop/linux"
make yor 0.1.0-beta.1 "$REPO/desktop/linux"
ls "$WORK/out"
[ $# != 0 ] || set -- debian fedora arch
for each in "$@"; do
  case "$each" in debian) image=debian:trixie-slim ;; fedora) image=fedora:latest ;; arch) image=archlinux:latest ;; *) echo "no $each" >&2; exit 2 ;; esac
  podman run --rm --network none --security-opt label=disable -v "$WORK/out":/from:ro -e KIND="$each" "docker.io/library/$image" bash -euo pipefail -c '
    fail() { echo "FAILED: $*"; exit 1; }
    case $KIND in
      debian) dpkg --force-depends -i /from/cra-browser_*.deb >/dev/null 2>&1; [ -f /etc/apparmor.d/cra-browser ] || fail "alpha 4 has no profile"
        old="$(dpkg-query -W -f "\${Version}" cra-browser)"; dpkg --force-depends -i /from/yor-browser_*.deb >/tmp/log 2>&1 || { cat /tmp/log; fail "does not install"; }
        dpkg --compare-versions "$(dpkg-query -W -f "\${Version}" yor-browser)" gt "$old" || fail "not a later version"
        [ -f /etc/apparmor.d/yor-browser ] && [ ! -e /etc/apparmor.d/cra-browser ] || fail "the sandbox profiles"
        ! dpkg-query -W -f "\${Status}" cra-browser 2>/dev/null | grep -q "install ok installed" || fail "cra-browser is still installed" ;;
      fedora) rpm -i --nodeps --define "_pkgverify_level none" /from/cra-browser-*.rpm; old="$(rpm -q --qf "%{VERSION}-%{RELEASE}" cra-browser)"; rpm -U --nodeps --define "_pkgverify_level none" /from/yor-browser-*.rpm
        new="$(rpm -q --qf "%{VERSION}-%{RELEASE}" yor-browser)"; [ "$(rpm --eval "%{lua:print(rpm.vercmp(\"$new\", \"$old\"))}")" = 1 ] || fail "$new is not later than $old"
        ! rpm -q cra-browser >/dev/null || fail "cra-browser is still installed" ;;
      arch) pacman -Udd --noconfirm /from/cra-browser-*.pkg.tar.zst >/dev/null 2>&1; old="$(pacman -Q cra-browser | cut -d" " -f2)"; pacman -Udd /from/yor-browser-*.pkg.tar.zst < <(yes) >/tmp/log 2>&1 || { cat /tmp/log; fail "does not install"; }
        new="$(pacman -Q yor-browser | cut -d" " -f2)"; [ "$(vercmp "$new" "$old")" = 1 ] || fail "$new is not later than $old"
        [ "$(vercmp "$new" 0.1.0-1)" = -1 ] || fail "$new is not before 0.1.0"
        ! pacman -Qq | grep -qx cra-browser || fail "cra-browser is still installed" ;;
    esac
    [ "$(cat /usr/bin/yor-browser)" = 0.1.0-beta.1 ] && [ ! -e /opt/cra ] && [ ! -e /usr/bin/cra-browser ] || fail "the files"
    grep -q "Exec=/opt/yor/yor-browser" /usr/share/applications/cra.desktop && grep -q NoDisplay=true /usr/share/applications/cra.desktop || fail "docks lose it"
    echo "ok: $KIND"'
done
