#!/bin/bash
# build-chromium-linux.sh [sync|deps|gen|bridge|build|shell|all]: Chromium for Linux at Cra's tag (docs/windows-linux-plan.md,
# step 1), in an Ubuntu container (podman), since Chromium supports few other distributions.
#
#   sync   the tag at depth 1 with its Linux deps and PGO profiles, then hooks; again to resume
#   deps   the image with the packages Chromium's own install-build-deps.py asks for
#   gen    out/Cra_linux_x64/args.gn
#   bridge  Cra's bridge into the checkout (engine/chromium/apply-desktop.py)
#   build  chrome, or the ninja targets in TARGETS; JOBS limits the parallel compiles (default: one per 1.3 GB of free memory, at most two for three CPUs)
#   shell  a shell in the container
#
# CHROMIUM_ROOT (default ~/chromium-cra) holds the checkout, depot_tools and the build. None of the Mac's patches yet.
set -euo pipefail
CHROMIUM_TAG="${CHROMIUM_TAG:-159.0.8154.113}"
ROOT="${CHROMIUM_ROOT:-$HOME/chromium-cra}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT=out/Cra_linux_x64
BASE=cra-chromium-base:24.04
FULL="cra-chromium-deps:$CHROMIUM_TAG"
mkdir -p "$ROOT/home"

base_image() {
  podman image exists "$BASE" || podman build -t "$BASE" - <<'IMAGE_FILE'
FROM docker.io/library/ubuntu:24.04
RUN apt-get update && apt-get install -y ca-certificates curl file git lsb-release python3 rsync sudo xz-utils zip unzip && rm -rf /var/lib/apt/lists/*
IMAGE_FILE
}

# inside <image> <command>: as this user, with the checkout at /chromium and a home of its own.
inside() {
  local image="$1"; shift
  local tty=(); [ -t 0 ] && tty=(-it)
  podman run --rm --init "${tty[@]}" --userns=keep-id --security-opt label=disable --pids-limit=-1 --shm-size=2g \
    -v "$ROOT":/chromium -w /chromium -e HOME=/chromium/home -e DEPOT_TOOLS_UPDATE=0 -e DEPOT_TOOLS_METRICS=0 \
    -e PATH=/chromium/depot_tools:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    "$image" bash -euo pipefail -c "$*"
}

sync() {
  base_image
  [ -d "$ROOT/depot_tools" ] || git clone --depth=1 https://chromium.googlesource.com/chromium/tools/depot_tools.git "$ROOT/depot_tools"
  cat > "$ROOT/.gclient" <<EOF
solutions = [{
  "name": "src",
  "url": "https://chromium.googlesource.com/chromium/src.git",
  "managed": False,
  "custom_deps": {},
  "custom_vars": {"checkout_pgo_profiles": True},
}]
target_os = ["linux"]
EOF
  # One commit deep: gclient's --with_tags would fetch every Chromium tag (scripts/build-chromium.sh).
  inside "$BASE" "
    ensure_bootstrap
    mkdir -p src; cd src
    [ -d .git ] || { git init -q; git remote add origin https://chromium.googlesource.com/chromium/src.git; }
    git rev-parse -q --verify refs/tags/$CHROMIUM_TAG >/dev/null ||
      git fetch --depth=1 --no-tags origin +refs/tags/$CHROMIUM_TAG:refs/tags/$CHROMIUM_TAG
    [ \"\$(git rev-parse -q --verify HEAD || true)\" = \"\$(git rev-parse refs/tags/$CHROMIUM_TAG^{commit})\" ] ||
      git -c advice.detachedHead=false checkout -q $CHROMIUM_TAG
    rev=\$(git rev-parse HEAD); cd ..
    gclient sync --no-history --nohooks -D -r src@\$rev
    gclient runhooks"
  echo "$CHROMIUM_TAG" > "$ROOT/.cra-tag"
}

deps() {
  base_image
  podman image exists "$FULL" && return
  local context; context="$(mktemp -d)"
  cp "$ROOT"/src/build/install-build-deps.* "$context/"
  podman build -t "$FULL" -f - "$context" <<IMAGE_FILE
FROM $BASE
COPY . /deps/build/
RUN apt-get update && python3 /deps/build/install-build-deps.py --no-prompt --no-arm --no-chromeos-fonts --no-nacl --no-syms && rm -rf /var/lib/apt/lists/*
IMAGE_FILE
  rm -r "$context"
}

gen() {
  mkdir -p "$ROOT/src/$OUT"
  # As the Mac's (scripts/build-chromium.sh), without ThinLTO and PGO while the port is being written: links take less memory.
  cat > "$ROOT/src/$OUT/args.gn" <<'EOF'
# Written by Cra's scripts/build-chromium-linux.sh.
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
  inside "$FULL" "cd src && gn gen $OUT"
}

bridge() { python3 "$REPO/engine/chromium/apply-desktop.py" "$ROOT/src"; }

build() {
  local cpus mem jobs
  cpus="$(($(nproc) * 2 / 3))"; mem="$(awk '/MemAvailable/ {print int($2 / 1363149)}' /proc/meminfo)"
  jobs="${JOBS:-$((mem < cpus ? mem : cpus))}"
  inside "$FULL" "cd src && nice -n 15 ninja -k ${KEEP_GOING:-1} -j $((jobs > 0 ? jobs : 1)) -C $OUT ${TARGETS:-chrome}"
}

case "${1:-all}" in
  sync|deps|gen|bridge|build) "$1" ;;
  shell) inside "$FULL" bash ;;
  all) sync; deps; bridge; gen; build ;;
  *) echo "usage: $0 [sync|deps|gen|bridge|build|shell|all]" >&2; exit 2 ;;
esac
