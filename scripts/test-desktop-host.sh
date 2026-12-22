#!/bin/bash
# test-desktop-host.sh: the assembled desktop shell against this system's own libraries, with its network and a real keyring:
# what a container can't show. It once ended here, with a newer libcurl, on the first list it fetched (BlockLists.swift `web`).
# The home folder, the bus and the keyring are the test's own; nothing of the person's is read.
# Needs scripts/assemble-desktop-linux.sh's output, a C++ compiler, python3, dbus-run-session, gnome-keyring-daemon and secret-tool.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
LIB="${CRA_LIB:-${CHROMIUM_ROOT:-$HOME/chromium-cra}/src/out/Cra_linux_x64/cra}"
for tool in g++ python3 dbus-run-session gnome-keyring-daemon secret-tool; do command -v "$tool" >/dev/null || { echo "needs $tool" >&2; exit 2; }; done
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
g++ -std=c++20 "$REPO/desktop/tests/shell_test.cc" -L"$LIB" -lCraShell -Wl,-rpath,"$LIB" -Wl,--allow-shlib-undefined -o "$T/shell_test"
mkdir -m 700 "$T/me" "$T/run"
env -i PATH="$PATH" HOME="$T/me" XDG_RUNTIME_DIR="$T/run" LANG=C.UTF-8 T="$T" REPO="$REPO" timeout 90 dbus-run-session -- bash -euo pipefail -c '
  printf test | gnome-keyring-daemon --unlock --components=secrets >/dev/null 2>&1
  for i in $(seq 50); do printf "a secret in the keyring" | secret-tool store --label="Chrome Safe Storage" application chrome 2>/dev/null && break; sleep 0.1; done
  python3 "$REPO/desktop/tests/make_home.py" "$T/home"
  mkdir "$T/data"; echo "{\"hasSeenImportPrompt\": true}" > "$T/data/settings.json"
  CRA_RESOURCES="$REPO/resources" CRA_DATA_DIR="$T/data" CRA_IMPORT_HOME="$T/home" "$T/shell_test" import > "$T/log" 2>&1 || { tail -5 "$T/log" | cut -c1-600; exit 1; }
  tail -1 "$T/log"'
echo "test-desktop-host: ok"
