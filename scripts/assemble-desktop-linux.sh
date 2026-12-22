#!/bin/bash
# assemble-desktop-linux.sh [folder]: Yor's `yor` folder beside the browser (default: the Chromium build's): the shell with
# the Swift libraries it needs, the built interface and the block lists. Without that folder the browser is plain Chromium.
# Run scripts/desktop-ui.sh build first; SHELL_CONFIG=debug takes the shell scripts/test-desktop-shell.sh made.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
"$REPO/scripts/fetch-sqlite.sh"
"$REPO/scripts/fetch-quickjs.sh"
IMAGE=docker.io/library/swift:6.4.4-jammy
TO="${1:-${CHROMIUM_ROOT:-$HOME/chromium-cra}/src/out/Cra_linux_x64}/yor"
[ -f "$REPO/desktop/ui/dist/index.html" ] || { echo "run scripts/desktop-ui.sh build first" >&2; exit 2; }
[ -z "$(find "$REPO"/desktop/ui/{src,index.html,vite.config.ts} -newer "$REPO/desktop/ui/dist/index.html" -print -quit)" ] || { echo "the interface changed since: run scripts/desktop-ui.sh build again" >&2; exit 2; }
podman image exists "$IMAGE" || podman pull "$IMAGE"
mkdir -p "$TO/ui"
podman run --rm --init --network none --userns=keep-id -e HOME=/tmp -e CONFIG="${SHELL_CONFIG:-release}" \
  -v "$REPO":/src:z -v "$TO":/yor:z -w /src "$IMAGE" bash -euo pipefail -c '
  flags=(--scratch-path .build/desktop -Xswiftc -DCRA_DESKTOP -Xswiftc -no-toolchain-stdlib-rpath)  # its own copies only, not a Swift of the system
  swift build -c "$CONFIG" "${flags[@]}" --product YorShell
  swift build -c "$CONFIG" "${flags[@]}" --product YorPluginHost
  lib="$(swift build -c "$CONFIG" "${flags[@]}" --show-bin-path)/libYorShell.so"
  runtime="$(dirname "$(dirname "$(readlink -f "$(command -v swift)")")")/lib/swift/linux"
  # The optimiser drops an entry point that is not public.
  exported="$(nm -D --defined-only "$lib")"
  for name in $(grep -oE "cra_shell_[a-z]+\(" desktop/include/cra_shell.h | tr -d "(" | sort -u); do
    grep -q " T $name\$" <<< "$exported" || { echo "libYorShell.so has no $name" >&2; exit 1; }
  done
  rm -f /yor/*.so
  # What an added live folder plugin runs in: C alone, with none of the libraries of Swift.
  install -m 755 "$(dirname "$lib")/YorPluginHost" /yor/YorPluginHost
  ! ldd /yor/YorPluginHost | grep -i swift || { echo "YorPluginHost needs Swift" >&2; exit 1; }
  install -m 755 "$lib" /yor/libYorShell.so.new
  # What it loads from the toolchain, and what those load.
  LD_LIBRARY_PATH="$runtime" ldd "$lib" | sed -n "s|.* => \($runtime/[^ ]*\) .*|\1|p" | while read -r each; do install -m 755 "$each" /yor/; done
  mv /yor/libYorShell.so.new /yor/libYorShell.so
  # The program agents start (docs/mcp.md).
  clang -O2 -Wall -Wextra -Werror desktop/mcp/yor_mcp.c -o /yor/yor-mcp -ldl
  readelf -d /yor/libYorShell.so | grep -E "RUNPATH|RPATH"
  LD_LIBRARY_PATH= ldd /yor/libYorShell.so | { ! grep "not found"; }
  # Only libraries every desktop has, and no newer glibc than Ubuntu 22.04 has.
  if LD_LIBRARY_PATH= ldd /yor/*.so | grep -E "libxml2|libicu"; then echo "needs a library that differs between distributions" >&2; exit 1; fi'
rm -rf "$TO/ui" "$TO/blocklist" "$TO/live-folder-plugins" "$TO/l10n"
cp -r "$REPO/desktop/ui/dist" "$TO/ui"
"$REPO/scripts/fetch-bergamot.sh" "$TO/ui/translator"
cp "$REPO/resources/translation/models.json" "$TO/ui/translator/"
# The block lists and their page scripts, without the Mac's helper extension.
mkdir -p "$TO/blocklist/chromium"
cp "$REPO"/resources/blocklist/{adaway.txt,anudeep.txt,NOTICE.txt,page-recovery.js,procedural.js,scriptlet-host-gate.js,scriptlets.js} "$TO/blocklist/"
cp "$REPO/resources/blocklist/chromium/adshield.js" "$TO/blocklist/chromium/"
mkdir -p "$TO/live-folder-plugins"; cp -r "$REPO"/resources/live-folder-plugins/{azure-devops,documents,github,gitlab,jira,rss} "$TO/live-folder-plugins/"
# Its text in other languages.
cp -r "$REPO/resources/l10n" "$TO/l10n"
du -sh "$TO"
