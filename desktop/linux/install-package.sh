#!/bin/sh
# install-package.sh deb|rpm|arch <package> <sha256>: the new version, put in by the system's package manager. Cra runs it
# through pkexec, which asks for the password (desktop/shell/Updates.swift). As root, it trusts nothing in the person's own
# folder: the package is copied first, and it is the copy that is compared with the signed list's sum and installed.
set -eu
PATH=/usr/sbin:/usr/bin:/sbin:/bin; export PATH
kind="$1" package="$2" sum="$3"
at="$(mktemp -d)"; trap 'rm -rf "$at"' EXIT
chmod 755 "$at"
# The managers tell a file from a name by its ending.
case "$kind" in deb) to="$at/cra.deb" ;; rpm) to="$at/cra.rpm" ;; arch) to="$at/cra.pkg.tar.zst" ;; *) exit 2 ;; esac
cp "$package" "$to"; chmod 644 "$to"
echo "$sum  $to" | sha256sum -c --quiet - || exit 3
case "$kind" in
  deb) DEBIAN_FRONTEND=noninteractive apt-get install -y "$to" ;;
  rpm) if command -v dnf > /dev/null; then dnf install -y "$to"; else zypper --non-interactive install --allow-unsigned-rpm "$to"; fi ;;
  arch) pacman -U --noconfirm "$to" ;;
esac
