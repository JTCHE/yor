#!/bin/bash
# test-desktop-shell.sh: the desktop shell (desktop/shell) on Linux, driven from C++ through its C API: tabs and spaces
# made in one process are there in the next.
# SWIFT_FLAGS below must be those of assemble-desktop-linux.sh, which then only relinks: Ubuntu 22.04, so the shell runs
# on any distribution since, and CRA_DESKTOP, which leaves out what would need libxml2 (UpdateChannel.swift).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
"$REPO/scripts/fetch-sqlite.sh"
"$REPO/scripts/fetch-quickjs.sh"
IMAGE=docker.io/library/swift:6.4.4-jammy
podman image exists "$IMAGE" || podman pull "$IMAGE"
# NETWORK=1: the real block lists' servers.
NET=(--network none --tmpfs /etc/ssl/certs:mode=1777,notmpcopyup); [ -z "${NETWORK:-}" ] || NET=()
podman run --rm --init "${NET[@]}" -e NETWORK="${NETWORK:-}" --userns=keep-id -e HOME=/tmp -e CRA_RESOURCES=/src/resources -v "$REPO":/src:z -w /src "$IMAGE" bash -euo pipefail -c '
  flags=(--scratch-path .build/desktop -Xswiftc -DCRA_DESKTOP -Xswiftc -no-toolchain-stdlib-rpath)
  swift build "${flags[@]}" --product CraShell
  lib="$(swift build "${flags[@]}" --show-bin-path)"
  export LD_LIBRARY_PATH="$(dirname "$(dirname "$(readlink -f "$(command -v swift)")")")/lib/swift/linux"
  test_dir="$(mktemp -d)"
  clang++ -std=c++20 -Wall -Werror desktop/tests/shell_test.cc -L"$lib" -lCraShell -Wl,-rpath,"$lib" -o "$test_dir/shell_test"
  clang++ -std=c++20 -Wall -Wextra -Werror desktop/tests/bridge_test.cc -o "$test_dir/bridge_test"
  "$test_dir/bridge_test"
  export CRA_DATA_DIR="$test_dir/data" CRA_TEST_CLOUD_FILES="in the cloud" CRA_TEST_DOWNLOADS_DIR="$test_dir/downloads"
  mkdir "$CRA_TEST_DOWNLOADS_DIR"; echo other > "$CRA_TEST_DOWNLOADS_DIR/other.txt"; echo other > "$CRA_TEST_DOWNLOADS_DIR/in the cloud.exe"
  if [ -z "$NETWORK" ]; then
  # Lists that do arrive, from a server of its own.
  openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj /CN=localhost -addext subjectAltName=DNS:localhost -keyout "$test_dir/key" -out "$test_dir/cert" 2>/dev/null
  cat "$test_dir/key" "$test_dir/cert" > "$test_dir/both"; cp "$test_dir/cert" /etc/ssl/certs/ca-certificates.crt
  python3 desktop/tests/list_server.py "$test_dir/both" 2> "$test_dir/asked" & server=$!; trap "kill $server" EXIT
  export CRA_STANDARD_YOUTUBE_LISTS="https://localhost:8099/1,https://localhost:8099/2" CRA_STANDARD_POPUP_LISTS="https://localhost:8099/3,https://localhost:8099/4"
  fi
  python3 desktop/tests/make_home.py "$test_dir/home"
  CRA_DATA_DIR="$test_dir/first" XDG_CONFIG_HOME="$test_dir/config" CRA_IMPORT_HOME="$test_dir/home" CRA_IMPORT_KEYRING="a secret in the keyring" "$test_dir/shell_test" onboarding
  for each in data import live kept sidebar; do mkdir -p "$test_dir/$each"; echo "{\"hasSeenImportPrompt\": true}" > "$test_dir/$each/settings.json"; done
  export XDG_CONFIG_HOME="$test_dir/config-make"
  "$test_dir/shell_test" make
  CRA_WINDOW_BUTTONS=windows "$test_dir/shell_test" check
  CRA_DATA_DIR="$test_dir/sidebar" "$test_dir/shell_test" sidebar
  # The computer in a language Cra has, and in one it does not.
  for each in "french fr_FR.UTF-8" "other nl_NL.UTF-8"; do
    set -- $each; mkdir "$test_dir/$1"; echo "{\"hasSeenImportPrompt\": true}" > "$test_dir/$1/settings.json"
    LC_ALL="$2" LANGUAGE= CRA_DATA_DIR="$test_dir/$1" "$test_dir/shell_test" "$1"
  done
  # Live folders, on feeds of that server.
  [ -n "$NETWORK" ] || for each in live live-again; do CRA_DATA_DIR="$test_dir/live" "$test_dir/shell_test" $each; done
  # One folder, two computers.
  mkdir "$test_dir/shared"
  for each in desk laptop desk-again; do
    data="$test_dir/sync-${each%-again}"; mkdir -p "$data"; echo "{\"hasSeenImportPrompt\": true}" > "$data/settings.json"
    device="${each%-again}"; CRA_DATA_DIR="$data" CRA_SYNC_DEVICE="${device^}" "$test_dir/shell_test" "sync-$each" "$test_dir/shared"
  done
  # Every tab last used long ago.
  sed -i -E "s/(\"timeLastActiveAt\" *: *\")20[0-9]{2}/\12020/g" "$CRA_DATA_DIR/sidebar.json"
  "$test_dir/shell_test" archive
  ls "$CRA_DATA_DIR"
  CRA_DATA_DIR="$test_dir/import" CRA_IMPORT_HOME="$test_dir/home" CRA_IMPORT_KEYRING="a secret in the keyring" "$test_dir/shell_test" import
  python3 desktop/tests/make_kept_home.py "$test_dir/kept-home" linux
  CRA_DATA_DIR="$test_dir/kept" CRA_IMPORT_HOME="$test_dir/kept-home" CRA_IMPORT_KEYRING="a secret in the keyring" "$test_dir/shell_test" kept
  # The browsers where each system puts them.
  for each in linux flatpak snap; do
    mkdir "$test_dir/places-$each"; echo "{\"hasSeenImportPrompt\": true}" > "$test_dir/places-$each/settings.json"
    browsers="$(python3 desktop/tests/make_browsers.py "$test_dir/$each-home" "$each")"
    CRA_DATA_DIR="$test_dir/places-$each" CRA_IMPORT_HOME="$test_dir/$each-home" CRA_IMPORT_KEYRING="a secret in the keyring" "$test_dir/shell_test" places $browsers
  done
  [ -n "$NETWORK" ] || [ "$(grep -c "GET /.*200" "$test_dir/asked")" -ge 4 ] || { echo "FAILED: the lists were not fetched"; cat "$test_dir/asked"; exit 1; }
  echo "lists fetched: ok"'
