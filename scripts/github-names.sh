#!/bin/bash
# github-names.sh <folder>: the packages of <folder> by the names GitHub gives them, which has no ~: yor-browser_0.1.0-beta.4_amd64.deb.
# A stable version's have none to begin with.
set -euo pipefail
shopt -s nullglob
for each in "${1:?usage: $0 <folder>}"/yor-browser*~*; do name="$(basename "$each")"; mv "$each" "$1/${name//\~/-}"; done
