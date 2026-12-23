#!/bin/bash
# test-package-repositories.sh <older version> <its folder> <newer version> <its folder> [debian] [debian12] [ubuntu] [ubuntu22] [fedora] [opensuse]: the
# repositories of scripts/package-repositories.sh, made of two published releases downloaded already and signed with a key made for the
# run, served by their own Dockerfile. In a container of each distribution: Yor installed by apt, dnf or zypper, updated to the newer
# release, and refused when the lists or the package aren't those signed. A second server stands for GitHub; GITHUB=1: GitHub itself, without the
# refusals.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -ge 4 ] || { sed -n '2,5p' "$0" >&2; exit 2; }
OLD="$1" OLD_AT="$(cd "$2" && pwd)" NEW="$3" NEW_AT="$(cd "$4" && pwd)"; shift 4
[ $# != 0 ] || set -- debian ubuntu fedora opensuse
WORK="$(mktemp -d "${TMPDIR:-/var/tmp}/yor-test-repositories.XXXXXX")"; POD="yor-repositories-$$"
end() { podman pod rm -f "$POD" >/dev/null 2>&1 || true; podman rmi -f "$POD" >/dev/null 2>&1 || true; gpgconf --homedir "$WORK/gpg" --kill all 2>/dev/null || true; rm -rf "$WORK"; }
trap end EXIT
fail() { echo "FAILED: $*" >&2; exit 1; }

mkdir -m 700 "$WORK/gpg"; export GNUPGHOME="$WORK/gpg"
for each in test other; do gpg --batch --quiet --quick-gen-key --passphrase '' "$each" ed25519 sign never 2>/dev/null; done
key() { gpg --batch --with-colons --list-secret-keys "=$1" | awk -F: '$1 == "fpr" { print $10; exit }'; }
make() { RELEASE="$2" SITE=http://localhost:8080 "$REPO/scripts/package-repositories.sh" "$1" "$3" "$(key "${4:-test}")" > /dev/null; }  # <version> <release> <folder> [key]
make "$OLD" "$OLD_AT" "$WORK/old"
cp -r "$WORK/old" "$WORK/new"; make "$NEW" "$NEW_AT" "$WORK/new"
make "$NEW" "$NEW_AT" "$WORK/other" other
# dnf fetches the key by its address, and with -y takes any it finds there: the one people have stays.
cp "$WORK/new/site/yor.asc" "$WORK/other/site/yor.asc"
! grep -rlq "PRIVATE KEY" "$WORK/new" || fail "the private key is in what is published"
[ -f "$(find "$WORK/new/site/apt" -name "$(basename "$(find "$WORK/old/site/apt" -path '*by-hash*' -type f | head -1)")")" ] || fail "the last list is gone"
if make "$OLD" "$OLD_AT" "$WORK/new" 2>/dev/null; then fail "an older version took a newer one's place"; fi
if make "$NEW" "$NEW_AT" "$WORK/new" other 2>/dev/null; then fail "another key signed the same repository"; fi
echo "ok: made, with the last list kept, and an older version and another key refused"
# The same lists over another package.
mkdir -p "$WORK/github/desktop-v$OLD" "$WORK/github/desktop-v$NEW"
for each in "$OLD_AT"/yor-browser*.{deb,rpm}; do cp --reflink=auto "$each" "$WORK/github/desktop-v$OLD/"; done
for each in "$NEW_AT"/yor-browser*.{deb,rpm}; do cp --reflink=auto "$each" "$WORK/github/desktop-v$NEW/"; done
cp -r --reflink=auto "$WORK/github" "$WORK/tampered"
for each in "$WORK"/tampered/*/*; do printf x | dd of="$each" bs=1 seek=100000000 conv=notrunc status=none; done

podman pod create --name "$POD" > /dev/null
serve() {  # <folder> <github's folder>: the site, then what stands for GitHub
  rm -rf "$WORK/context"; cp -r "$1" "$WORK/context"
  sed -i "s/listen 80;/listen 8080;/" "$WORK/context/nginx.conf"
  [ -n "${GITHUB:-}" ] || sed -i "s|https://github.com/yorbrowser/yor/releases/download/|http://localhost:8081/|" "$WORK/context/nginx.conf"
  podman build -q -t "$POD" "$WORK/context" > /dev/null
  podman rm -f "$POD-site" "$POD-github" > /dev/null 2>&1 || true
  podman run -d --pod "$POD" --name "$POD-site" "$POD" > /dev/null
  printf 'server { listen 8081; root /github; }\n' > "$WORK/github.conf"
  podman run -d --pod "$POD" --name "$POD-github" --security-opt label=disable -v "$2":/github:ro -v "$WORK/github.conf":/etc/nginx/conf.d/default.conf:ro docker.io/library/nginx:stable-alpine > /dev/null
}
inside() { podman exec "$POD-$1" bash -euo pipefail -c "$2"; }

for each in "$@"; do
  case "$each" in
    debian) image=debian:trixie-slim kind=apt ;;
    debian12) image=debian:bookworm-slim kind=apt ;;
    ubuntu) image=ubuntu:24.04 kind=apt ;;
    ubuntu22) image=ubuntu:22.04 kind=apt ;;
    fedora) image=fedora:latest kind=dnf ;;
    opensuse) image=opensuse/tumbleweed:latest kind=zypper ;;
    *) fail "no $each" ;;
  esac
  case "$image" in opensuse/*) from="registry.opensuse.org/$image" ;; *) from="docker.io/library/$image" ;; esac
  case $kind in
    apt) add='apt-get update -q >/dev/null; apt-get install -yq curl >/dev/null 2>&1; curl -fsSo /etc/apt/sources.list.d/yor.sources http://localhost:8080/apt/yor.sources'
      install='apt-get -o Acquire::Retries=0 update -q 2>&1 && ! apt-get update 2>&1 | grep "^[WE]:.*localhost" && DEBIAN_FRONTEND=noninteractive apt-get install -yq yor-browser 2>&1'
      update='apt-get update -q 2>&1 && DEBIAN_FRONTEND=noninteractive apt-get upgrade -yq 2>&1'
      installed='dpkg-query -W -f "\${Version}" yor-browser' remove='apt-get purge -yq yor-browser && apt-get clean' ;;
    dnf) add='curl -fsSo /etc/yum.repos.d/yor.repo http://localhost:8080/rpm/yor.repo'
      install='dnf install --refresh -y yor-browser 2>&1' update='dnf upgrade --refresh -y yor-browser 2>&1'
      installed='rpm -q --qf "%{VERSION}" yor-browser' remove='dnf remove -y yor-browser && dnf clean all' ;;
    zypper) add='curl -fsSo /etc/zypp/repos.d/yor.repo http://localhost:8080/rpm/yor.repo'
      install='zypper --non-interactive --gpg-auto-import-keys refresh --force 2>&1 && zypper --non-interactive install -y yor-browser 2>&1' update='zypper --non-interactive refresh 2>&1 && zypper --non-interactive update -y yor-browser 2>&1'
      installed='rpm -q --qf "%{VERSION}" yor-browser' remove='zypper --non-interactive remove yor-browser && zypper clean --all' ;;
  esac
  must() { inside "$each" "$1" > "$WORK/log" 2>&1 || { tail -40 "$WORK/log"; fail "$each: $2"; }; }
  has() { [ "$(inside "$each" "$installed" 2>/dev/null || true)" = "${1/-/\~}" ] || fail "$each has $(inside "$each" "$installed" 2>&1 || true) and not $1"; }
  serve "$WORK/old" "$WORK/github"
  podman run -d --init --pod "$POD" --name "$POD-$each" "$from" sleep infinity > /dev/null
  must "$add" "the repository can't be added"
  must "$install" "does not install"; has "$OLD"
  [ -n "${GITHUB:-}" ] || podman logs "$POD-github" 2>&1 | grep -q "GET /desktop-v$OLD/yor-browser.* 20[06]" || fail "the package didn't come from where the site sends"
  serve "$WORK/new" "$WORK/github"
  must "$update" "does not update"; has "$NEW"
  # The program is what the release has.
  must '[ "$(cat /opt/yor/yor/version)" = '"$NEW"' ] && ! ldd /opt/yor/yor-browser | grep "not found"' "the installed files"
  echo "ok: $each installs $OLD, then updates to $NEW"
  [ -z "${GITHUB:-}" ] || { podman rm -f -t 0 "$POD-$each" > /dev/null; continue; }
  must "$remove" "does not remove"
  serve "$WORK/new" "$WORK/tampered"
  if inside "$each" "$install" > "$WORK/log" 2>&1 || inside "$each" "$installed" 2>/dev/null | grep -q "^[0-9]"; then tail -20 "$WORK/log"; fail "$each installed a package that isn't the signed list's"; fi
  grep -qiE "hash sum mismatch|checksum|digest" "$WORK/log" || { tail -20 "$WORK/log"; fail "$each refused another package for another reason"; }
  serve "$WORK/other" "$WORK/github"
  if inside "$each" "$install" > "$WORK/log" 2>&1 || inside "$each" "$installed" 2>/dev/null | grep -q "^[0-9]"; then tail -20 "$WORK/log"; fail "$each took lists signed with another key"; fi
  grep -qiE "missing key|NO_PUBKEY|signature|signing key" "$WORK/log" || { tail -20 "$WORK/log"; fail "$each refused another key for another reason"; }
  echo "ok: $each refuses another package and another key"
  podman rm -f -t 0 "$POD-$each" > /dev/null
done
