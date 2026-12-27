#!/bin/bash
# desktop-engine.sh id | pack linux|windows <new folder> | publish linux|windows | fetch linux|windows <new folder>
# The compiled Chromium with Cra's bridge, for the release workflow (.github/workflows/desktop-release.yml): too big to compile
# on GitHub's machines, so it is built here and kept as a prerelease, desktop-engine-<id>. The id is Chromium's tag and what the
# bridge is made of, so a release can't take an engine older than its sources.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
CHROMIUM_TAG="${CHROMIUM_TAG:-159.0.8154.113}"
cd "$REPO"
id() {
  local sum
  sum="$(git ls-files -z engine/chromium/cra_desktop engine/chromium/apply-desktop.py engine/chromium/boost_tint.py engine/chromium/drag_edits.py engine/chromium/glass_edits.py engine/chromium/mac_patches.py engine/chromium/page_edits.py engine/chromium/webext_edits.py engine/chromium/yor_name.py engine/chromium/rebrand_strings.py engine/chromium/safe_browsing_edits.py engine/chromium/hooks/yor_data_folder.h engine/chromium/hooks/cra_engine_hooks.h $(python3 -I engine/chromium/mac_patches.py) engine/chromium/windows_icon.py Sources/CraEngine/CraContentBlocker.h Sources/CraEngine/CraSafeBrowsingUpdate.h engine/chromium/branding desktop/brand/yor-mark-mono.svg desktop/include | LC_ALL=C sort -z | xargs -0 sha256sum | sha256sum)"
  echo "$CHROMIUM_TAG-${sum:0:12}"
}
platform() { case "${1:-}" in linux|windows) ;; *) echo "linux or windows?" >&2; exit 2 ;; esac; }
empty() { mkdir -p "$1"; [ -z "$(ls -A "$1")" ] || { echo "$1 is not empty" >&2; exit 2; }; }

pack() {
  local to="$2" from each
  empty "$to"
  if [ "$1" = linux ]; then
    from="${CHROMIUM_ROOT:-$HOME/chromium-cra}/src"
    python3 engine/chromium/apply-desktop.py "$from" --check || { echo "the engine is older than its sources: build it first" >&2; exit 2; }
    from="$from/out/Cra_linux_x64"; mkdir "$to/locales"
    # As Chrome's own Linux packages (chrome/installer/linux/BUILD.gn, packaging_files).
    # Not named yor: the folder of the shell and the interface is.
    strip -o "$to/yor-browser" "$from/chrome"
    for each in chrome_crashpad_handler libEGL.so libGLESv2.so libvk_swiftshader.so libvulkan.so.1 libqt5_shim.so libqt6_shim.so; do strip -o "$to/$each" "$from/$each"; done
    cp "$from"/{chrome_100_percent.pak,chrome_200_percent.pak,resources.pak,icudtl.dat,v8_context_snapshot.bin,vk_swiftshader_icd.json} "$to/"
    cp "$from"/locales/*.pak "$to/locales/"
    cp -r "$from/Dictionaries" "$to/"
    chmod 755 "$to/yor-browser" "$to/chrome_crashpad_handler"
  else
    from="${CHROMIUM_WIN_ROOT:-$HOME/chromium-cra-win}"
    python3 engine/chromium/apply-desktop.py "$from/src" --check || { echo "the engine is older than its sources: build it first" >&2; exit 2; }
    [ "$from/yor-win-x64.zip" -nt "$from/src/out/Cra_win_x64/chrome.dll" ] || { echo "run scripts/build-chromium-windows.sh zip first" >&2; exit 2; }
    # Without the shell and the interface, which the release makes.
    python3 -I -c '
import pathlib, sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    for name in z.namelist():
        inner = name.removeprefix("Yor/")
        if not inner.startswith("yor/"):
            to = pathlib.Path(sys.argv[2]) / inner; to.parent.mkdir(parents=True, exist_ok=True); to.write_bytes(z.read(name))' "$from/yor-win-x64.zip" "$to"
  fi
  id > "$to/ENGINE"
}

# The engines' release, made once: GitHub would make two of one tag for both systems published at the same time.
release() {
  (flock 9; gh release view "$1" >/dev/null 2>&1 || gh release create "$1" --prerelease --latest=false --target "$(git rev-parse HEAD)" \
    --title "Engine $(id)" --notes "Chromium $CHROMIUM_TAG with Yor's bridge, compiled, for the desktop releases. Not a browser to install: see the desktop-v releases.") 9> "${TMPDIR:-/var/tmp}/cra-engine-release.lock"
}

case "${1:-}" in
  id) id ;;
  pack) platform "${2:-}"; pack "$2" "${3:?folder}" ;;
  publish)
    platform "${2:-}"; work="$(mktemp -d "${TMPDIR:-/var/tmp}/cra-engine.XXXXXX")"; trap 'rm -rf "$work"' EXIT
    pack "$2" "$work/engine"
    # Safe Browsing's lists come only with Yor's key (engine/chromium/safe_browsing_edits.py): an engine without it isn't published.
    grep -rqaE 'AIza[0-9A-Za-z_-]{35}' "$work/engine" || { echo "this engine has no Safe Browsing key: build it where the key's file is" >&2; exit 1; }
    tag="desktop-engine-$(id)"
    tar -C "$work/engine" --zstd -cf "$work/engine-$2-x64.tar.zst" .
    release "$tag"
    gh release upload "$tag" "$work/engine-$2-x64.tar.zst" --clobber
    echo "$tag" ;;
  fetch)
    platform "${2:-}"; to="${3:?folder}"; empty "$to"; tag="desktop-engine-$(id)"
    gh release download "$tag" --pattern "engine-$2-x64.tar.zst" --output - | tar -C "$to" --zstd -xf - ||
      { echo "no $2 engine for these sources ($tag): scripts/desktop-engine.sh publish $2" >&2; exit 1; }
    [ "$(cat "$to/ENGINE")" = "$(id)" ] ;;
  *) sed -n '2p' "$0" >&2; exit 2 ;;
esac
