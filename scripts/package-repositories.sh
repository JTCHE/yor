#!/bin/bash
# package-repositories.sh <version> <folder> <key>: apt's and dnf's repositories of Yor, for a published release: what packages.yorbrowser.com
# serves, with its Dockerfile (docs/package-repositories.md). It publishes nothing. <key>: the fingerprint of a gpg key of this computer;
# only gpg here ever has it. <folder>: the one of the last time, whose lists are replaced, or a new one.
# RELEASE=<folder>: a release downloaded already. SITE=<address>: another place than https://packages.yorbrowser.com, for a try.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
usage() { sed -n '2,3p' "$0" >&2; exit 2; }
VERSION="${1:-}" KEY="${3:-}"; [ -n "$VERSION" ] && [ -n "${2:-}" ] && [ -n "$KEY" ] || usage
mkdir -p "$2"; TO="$(cd "$2" && pwd)"
SITE="${SITE:-https://packages.yorbrowser.com}"
fail() { echo "$*" >&2; exit 1; }
[ -z "$(ls -A "$TO")" ] || [ -d "$TO/site" ] || [ "$(ls -A "$TO")" = .git ] || fail "$TO has something else in it"

# What people who have the repository could not follow.
fingerprint() { gpg --batch --with-colons "$@" 2>/dev/null | awk -F: '$1 == "fpr" { print $10; exit }'; }
mine="$(fingerprint --list-secret-keys "$KEY")"
[ -n "$mine" ] || fail "gpg has no private key $KEY"
if [ -f "$TO/site/yor.asc" ]; then
  [ "$(fingerprint --show-keys "$TO/site/yor.asc")" = "$mine" ] || fail "the last lists have another key: every computer that has the repository would refuse these"
  last="$(cat "$TO/site/version")"
  # A ~ comes before the end, for sort as for the managers.
  [ "$(printf '%s\n' "${last/-/\~}" "${VERSION/-/\~}" | sort -V | tail -1)" = "${VERSION/-/\~}" ] || fail "$last is there already, and later than $VERSION"
  # Whoever has the repository gets what is in it.
  case "$last/$VERSION" in *-*/*) ;; */*-*) fail "$VERSION is a prerelease, and people here have $last" ;; esac
fi

IMAGE=yor-repositories:2
podman image exists "$IMAGE" || podman build -t "$IMAGE" - <<'END'
FROM docker.io/library/debian:trixie-slim
RUN apt-get update && apt-get install -y --no-install-recommends apt-utils createrepo-c rpm-common && rm -rf /var/lib/apt/lists/*
END
WORK="$(mktemp -d "${TMPDIR:-/var/tmp}/yor-repositories.XXXXXX")"; trap 'rm -rf "$WORK"' EXIT
"$REPO/scripts/release-sums.sh" "$VERSION" "$WORK"
new="$WORK/site"
for kind in deb rpm; do
  [ $kind = deb ] && root="$new/apt" || root="$new/rpm"
  pool="$root/pool/desktop-v$VERSION"; mkdir -p "$pool"
  grep -E "  yor-browser[-_][0-9A-Za-z._-]+\.$kind\$" "$WORK/SHA256SUMS" > "$WORK/$kind.sums" || fail "that release has no .$kind"
  while read -r _ name; do
    if [ -n "${RELEASE:-}" ]; then cp --reflink=auto "$RELEASE/$name" "$pool/$name"
    else curl -fL --retry 3 --progress-bar -o "$pool/$name" "https://github.com/yorbrowser/yor/releases/download/desktop-v$VERSION/$name"; fi
  done < "$WORK/$kind.sums"
  (cd "$pool" && sha256sum -c --quiet "$WORK/$kind.sums") || fail "a package isn't the one the release's list has"
done

podman run --rm --init --network none --userns=keep-id --security-opt label=disable -e HOME=/tmp -v "$new":/site "$IMAGE" bash -euo pipefail -c '
  cd /site/apt
  # yor-browser_<version>_<architecture>.deb
  architectures="$(ls pool/*/*.deb | sed "s/.*_\(.*\)\.deb$/\1/" | sort -u | tr "\n" " ")"
  for each in $architectures; do
    to="dists/stable/main/binary-$each"; mkdir -p "$to"
    apt-ftparchive --arch "$each" packages pool > "$to/Packages"
    gzip -9nk "$to/Packages"
    mkdir -p "$to/by-hash/SHA256"
    for file in "$to/Packages" "$to/Packages.gz"; do cp "$file" "$to/by-hash/SHA256/$(sha256sum "$file" | cut -d" " -f1)"; done
  done
  apt-ftparchive -o APT::FTPArchive::Release::Origin=Yor -o APT::FTPArchive::Release::Label=Yor -o APT::FTPArchive::Release::Suite=stable \
    -o APT::FTPArchive::Release::Codename=stable -o APT::FTPArchive::Release::Components=main -o APT::FTPArchive::Release::Architectures="${architectures% }" \
    -o APT::FTPArchive::Release::Acquire-By-Hash=yes -o APT::FTPArchive::Release::Patterns::="Packages*" release dists/stable > /tmp/Release
  cp /tmp/Release dists/stable/Release
  echo "$architectures" > /site/architectures
  createrepo_c --quiet --general-compress-type gz /site/rpm'
rm -rf "$new/apt/pool" "$new/rpm/pool"

sign() { gpg --batch --yes --local-user "$mine!" --digest-algo SHA512 "$@"; }
sign --clearsign --output "$new/apt/dists/stable/InRelease" "$new/apt/dists/stable/Release"
sign --armor --detach-sign --output "$new/apt/dists/stable/Release.gpg" "$new/apt/dists/stable/Release"
sign --armor --detach-sign --output "$new/rpm/repodata/repomd.xml.asc" "$new/rpm/repodata/repomd.xml"
gpg --batch --armor --export-options export-minimal --export "$mine" > "$new/yor.asc"

# One file each to add the repository, apt's with the key in it.
{
  printf '%s\n' "Types: deb" "URIs: $SITE/apt" "Suites: stable" "Components: main" "Architectures: $(sed 's/ $//' "$new/architectures")" "Signed-By:"
  sed 's/^$/./; s/^/ /' "$new/yor.asc"
} > "$new/apt/yor.sources"
# The packages have no signature of their own: the signed list has their sums.
printf '%s\n' "[yor]" "name=Yor" "baseurl=$SITE/rpm" "enabled=1" "gpgcheck=0" "repo_gpgcheck=1" "gpgkey=$SITE/yor.asc" > "$new/rpm/yor.repo"
rm "$new/architectures"; echo "$VERSION" > "$new/version"

# A computer that read the last list a moment ago still finds what it names.
if [ -d "$TO/site" ]; then
  (cd "$TO/site" && find apt -path '*/by-hash/*' -type f; cd "$TO/site" && find rpm/repodata -type f ! -name 'repomd.xml*') | while read -r each; do
    [ -e "$new/$each" ] || install -Dm644 "$TO/site/$each" "$new/$each"
  done
fi
find "$new" -type d -exec chmod 755 {} +; find "$new" -type f -exec chmod 644 {} +
cp "$REPO/desktop/repositories/Dockerfile" "$REPO/desktop/repositories/nginx.conf" "$TO/"
rm -rf "$TO/site.old"; [ ! -d "$TO/site" ] || mv "$TO/site" "$TO/site.old"
cp -r "$new" "$TO/site"; rm -rf "$TO/site.old"
echo "$TO: Yor $VERSION for apt and dnf, $(du -sh "$TO/site" | cut -f1), signed by $mine"
