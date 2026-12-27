#!/bin/bash
# desktop-release-flags.sh <version>: what `gh release create` is told about it. A stable Yor never takes a release
# marked as a prerelease (DesktopUpdate), so only alphas and betas are marked so.
[[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-z]+\.[0-9]+)?$ ]] || { echo "$1 isn't like 1.0.0 or 1.0.0-beta.1" >&2; exit 2; }
[[ "$1" == *-* ]] && echo "--prerelease --latest=false" || echo "--latest"
