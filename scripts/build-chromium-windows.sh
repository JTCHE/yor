#!/bin/bash
# build-chromium-windows.sh [sync|deps|tools|toolchain|gen|bridge|build|zip|shell|plain]: Chromium for Windows x64 at Cra's tag, compiled on
# Linux (docs/windows-engine.md), in the container of build-chromium-linux.sh.
#
#   sync       the tag with its Linux and Windows deps, then hooks; again to resume. The first time it starts from the Linux
#              checkout when there is one
#   deps       the image: the Linux one, with what mounts a folder that ignores case, as Microsoft's headers need
#   tools --accept-license
#              the archive of Microsoft's tools, from Microsoft (scripts/fetch-windows-tools.py)
#   toolchain  Microsoft's tools, unpacked from the archive: toolchain/<hash>.zip. Never in the repository, never pushed
#   gen        args.gn and the ninja files
#   bridge     Cra's bridge into the checkout (engine/chromium/apply-desktop.py)
#   build      chrome, or the ninja targets in TARGETS; JOBS limits the parallel compiles
#   zip        what a Windows PC needs to run it, beside the checkout
#   shell      a shell in the container
#   plain      sync, toolchain, gen, build and zip: Chromium alone
#
# Chromium alone first, then with the bridge: both in out/Cra_win_x64, so the bridge recompiles only what it changes.
# CHROMIUM_WIN_ROOT (default ~/chromium-cra-win) holds a checkout of its own, so the Linux build is never touched.
set -euo pipefail
CHROMIUM_TAG="${CHROMIUM_TAG:-159.0.8154.113}"
LINUX_ROOT="${CHROMIUM_ROOT:-$HOME/chromium-cra}"
ROOT="${CHROMIUM_WIN_ROOT:-$HOME/chromium-cra-win}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT=out/Cra_win_x64
BASE="cra-chromium-deps:$CHROMIUM_TAG"
IMAGE="cra-chromium-win:$CHROMIUM_TAG-2"
mkdir -p "$ROOT/home" "$ROOT/toolchain"

# The one archive in toolchain/; its name is the hash gclient checks it by.
archive() {
  local all=("$ROOT"/toolchain/*.zip)
  [ -f "${all[0]}" ] || { echo "no archive in $ROOT/toolchain: run $0 tools --accept-license" >&2; return 1; }
  [ "${#all[@]}" = 1 ] || { echo "more than one archive in $ROOT/toolchain" >&2; return 1; }
  basename "${all[0]}" .zip
}

# inside <command>: as this user, with the checkout at /chromium. Microsoft's tools are mounted first (not with TOOLS=0); the
# mount goes with the container.
inside() {
  local tty=() key="" hash=none tools=0
  [ -t 0 ] && tty=(-it)
  if [ "${TOOLS:-1}" = 1 ]; then
    key="$(sed -n "s/^TOOLCHAIN_HASH = '\(.*\)'/\1/p" "$ROOT/src/build/vs_toolchain.py")"
    hash="$(archive)"
    tools=1
  fi
  podman run --rm --init "${tty[@]}" --userns=keep-id --security-opt label=disable --pids-limit=-1 --shm-size=2g \
    --device /dev/fuse --cap-add SYS_ADMIN -v "$ROOT":/chromium -w /chromium -e HOME=/chromium/home \
    -e DEPOT_TOOLS_UPDATE=0 -e DEPOT_TOOLS_METRICS=0 -e DEPOT_TOOLS_WIN_TOOLCHAIN="$tools" \
    -e DEPOT_TOOLS_WIN_TOOLCHAIN_BASE_URL=/chromium/toolchain -e "GYP_MSVS_HASH_$key=$hash" \
    -e PATH=/chromium/depot_tools:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    "$IMAGE" bash -euo pipefail -c '
      if [ "$DEPOT_TOOLS_WIN_TOOLCHAIN" = 1 ]; then
        tools=/chromium/src/third_party/depot_tools/win_toolchain/vs_files
        mkdir -p "$tools" "$tools.ciopfs"
        /chromium/src/build/ciopfs -o use_ino "$tools.ciopfs" "$tools"
      fi
      '"$*"
}

sync() {
  deps
  if [ ! -d "$ROOT/src" ] && [ -d "$LINUX_ROOT/src/.git" ]; then
    # On Btrfs and XFS the copy shares its blocks: seconds, and next to no space.
    local each
    for each in depot_tools home .cipd .gclient_entries .gcs_entries; do
      [ ! -e "$LINUX_ROOT/$each" ] || cp -a --reflink=auto "$LINUX_ROOT/$each" "$ROOT/"
    done
    mkdir "$ROOT/src"
    find "$LINUX_ROOT/src" -mindepth 1 -maxdepth 1 ! -name out -exec cp -a --reflink=auto {} "$ROOT/src/" \;
    git -C "$ROOT/src" checkout -q -- .
    rm -rf "$ROOT/src/cra_desktop" "$ROOT/src/chrome/browser/cra_desktop_hooks.h"
  fi
  [ -d "$ROOT/depot_tools" ] || git clone --depth=1 https://chromium.googlesource.com/chromium/tools/depot_tools.git "$ROOT/depot_tools"
  # Linux too: the build's own tools run here.
  cat > "$ROOT/.gclient" <<'EOF'
solutions = [{
  "name": "src",
  "url": "https://chromium.googlesource.com/chromium/src.git",
  "managed": False,
  "custom_deps": {},
  "custom_vars": {"checkout_pgo_profiles": True},
}]
target_os = ["linux", "win"]
EOF
  # The hook that fetches Microsoft's tools does nothing here; the toolchain step does it.
  TOOLS=0 inside "
    ensure_bootstrap
    mkdir -p src; cd src
    [ -d .git ] || { git init -q; git remote add origin https://chromium.googlesource.com/chromium/src.git; }
    git rev-parse -q --verify refs/tags/$CHROMIUM_TAG >/dev/null ||
      git fetch --depth=1 --no-tags origin +refs/tags/$CHROMIUM_TAG:refs/tags/$CHROMIUM_TAG
    [ \"\$(git rev-parse -q --verify HEAD || true)\" = \"\$(git rev-parse refs/tags/$CHROMIUM_TAG^{commit})\" ] ||
      git -c advice.detachedHead=false checkout -q $CHROMIUM_TAG
    rev=\$(git rev-parse HEAD); cd ..
    gclient sync --no-history --nohooks -r src@\$rev
    gclient runhooks"
  echo "$CHROMIUM_TAG" > "$ROOT/.cra-tag"
}

deps() {
  podman image exists "$IMAGE" && return
  podman image exists "$BASE" || "$REPO/scripts/build-chromium-linux.sh" deps
  podman build -t "$IMAGE" - <<EOF
FROM $BASE
RUN apt-get update && apt-get install -y fuse msitools cabextract && rm -rf /var/lib/apt/lists/*
EOF
}

toolchain() {
  archive > /dev/null
  inside "cd src && python3 build/vs_toolchain.py update --force && python3 build/vs_toolchain.py get_toolchain_dir"
}

gen() {
  mkdir -p "$ROOT/src/$OUT"
  # The Linux build's, for Windows.
  cat > "$ROOT/src/$OUT/args.gn" <<'EOF'
# Written by Cra's scripts/build-chromium-windows.sh.
target_os = "win"
target_cpu = "x64"
is_official_build = true
is_debug = false
is_component_build = false
use_thin_lto = false
is_cfi = false
chrome_pgo_phase = 0
symbol_level = 0
blink_symbol_level = 0
v8_symbol_level = 0
proprietary_codecs = true
ffmpeg_branding = "Chrome"
enable_widevine = true
disable_fieldtrial_testing_config = true
clang_use_chrome_plugins = false
use_remoteexec = false
use_siso = false
EOF
  inside "cd src && gn gen $OUT"
}

bridge() { python3 "$REPO/engine/chromium/apply-desktop.py" "$ROOT/src"; }

build() {
  # With the bridge in it, never an older one than this repository's.
  [ ! -d "$ROOT/src/cra_desktop" ] || python3 "$REPO/engine/chromium/apply-desktop.py" "$ROOT/src" --check || { echo "run $0 bridge first" >&2; exit 2; }
  local cpus mem jobs
  cpus="$(($(nproc) * 2 / 3))"; mem="$(awk '/MemAvailable/ {print int($2 / 1363149)}' /proc/meminfo)"
  jobs="${JOBS:-$((mem < cpus ? mem : cpus))}"
  inside "cd src && nice -n 15 ninja -k ${KEEP_GOING:-1} -j $((jobs > 0 ? jobs : 1)) -C $OUT ${TARGETS:-chrome}"
}

# The files Chrome's own installer takes (chrome.release), and Yor's folder. Its programs get their names here: ninja's are Chrome's,
# and Chromium's code looks for these (engine/chromium/yor_name.py).
package() {
  local to="$ROOT/chromium-win-x64.zip"
  [ ! -d "$ROOT/src/cra_desktop" ] || to="$ROOT/yor-win-x64.zip"
  rm -f "$to"
  python3 -I - "$ROOT/src/$OUT" "$to" <<'EOF'
import pathlib, sys, zipfile
out, to = pathlib.Path(sys.argv[1]), sys.argv[2]
names, part = set(), ""
yors = {"chrome.exe": "yor.exe", "chrome_proxy.exe": "yor_proxy.exe", "chrome_pwa_launcher.exe": "yor_pwa_launcher.exe"}
for line in (out.parents[1] / "chrome/installer/mini_installer/chrome.release").read_text().splitlines():
    if line.startswith("["):
        part = line
    elif ": " in line and not line.startswith("#") and part != "[GOOGLE_CHROME]":
        names |= {str(path.relative_to(out)) for path in out.glob(line.split(": ")[0].replace("\\", "/")) if path.is_file()}
bridged = (out.parents[1] / "cra_desktop").is_dir()
if not bridged:
    yors = {}
elif (out / "yor").is_dir():
    names.add("yor")
with zipfile.ZipFile(to, "w", zipfile.ZIP_DEFLATED) as z:
    for name in sorted(names):
        path = out / name
        if not name or name.startswith("..") or name.endswith(".pdb") or not path.exists():
            continue
        for file in sorted(path.rglob("*")) if path.is_dir() else [path]:
            if file.is_file():
                inner = str(file.relative_to(out))
                z.write(file, pathlib.Path("Yor") / yors.get(inner, inner))
    if "Yor/" + yors.get("chrome.exe", "chrome.exe") not in z.namelist():
        sys.exit("no chrome.exe in " + str(out))
EOF
  ls -lh "$to"
}

case "${1:-}" in
  sync|deps|toolchain|gen|bridge|build) "$1" ;;
  zip) package ;;
  shell) inside bash ;;
  tools)
    [ "${2:-}" = --accept-license ] || { python3 -I "$REPO/scripts/fetch-windows-tools.py" "$ROOT/toolchain" --depot-tools x; exit 2; }
    deps
    podman run --rm --init --userns=keep-id --security-opt label=disable -e HOME=/tmp -v "$ROOT/toolchain":/toolchain \
      -v "$ROOT/depot_tools":/depot_tools:ro -v "$REPO/scripts/fetch-windows-tools.py":/fetch.py:ro \
      "$IMAGE" python3 /fetch.py /toolchain --depot-tools /depot_tools --accept-license ;;
  plain) sync; toolchain; gen; build; package ;;
  *) echo "usage: $0 [sync|deps|tools|toolchain|gen|bridge|build|zip|shell|plain]" >&2; exit 2 ;;
esac
