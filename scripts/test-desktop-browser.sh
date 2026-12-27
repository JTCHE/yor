#!/bin/bash
# test-desktop-browser.sh [folder] [test]: the whole desktop browser on a virtual screen, with no network: browser_test, or
# another of desktop/tests/*_test.mjs. NETWORK=1 gives it one, for widevine_test.
# FILM=1 keeps the gestures' pictures in <folder>/film.
# BROWSER=<folder> tries a packaged one (scripts/package-linux.sh) in place of the build.
# Needs the built Chromium and scripts/assemble-desktop-linux.sh. The folder (default: a new one) keeps the data, the
# log and pictures of the window.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${CHROMIUM_ROOT:-$HOME/chromium-cra}/src"
TEST="${2:-browser_test}"; [ -f "$REPO/desktop/tests/$TEST.mjs" ] || { echo "no test $TEST" >&2; exit 2; }
OUT="${1:-$(mktemp -d)}"; mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
[ -z "$(ls -A "$OUT")" ] || { echo "$OUT is not empty: the test starts from nothing" >&2; exit 2; }
echo "$OUT"
PROGRAM=/chromium/out/Cra_linux_x64/chrome; MORE=()
[ -z "${BROWSER:-}" ] || { PROGRAM=/browser/yor-browser; MORE=(-v "$(cd "$BROWSER" && pwd)":/browser:ro); }
NET=(--network none); [ -z "${NETWORK:-}" ] || NET=()
# What the browser asks for by itself is only asked with a network there: one that leads nowhere.
if [ "$TEST" = network_test ]; then
  NET=(--network "cra-nowhere-$$"); podman network create --internal "cra-nowhere-$$" >/dev/null
  trap 'podman network rm "cra-nowhere-$$" >/dev/null' EXIT
fi
podman run --rm --init "${NET[@]}" --userns=keep-id --security-opt label=disable --shm-size=1g \
  -v "$REPO":/src:ro -v "$SRC":/chromium:ro -v "$OUT":/result "${MORE[@]}" -e PROGRAM="$PROGRAM" -e HOME=/tmp/home -e TEST="$TEST" -e CRA_TEST_LANGUAGE -e LIMIT -e PART -e FILM -e CHROME_FLAGS="${CHROME_FLAGS:---no-sandbox}" \
  "cra-chromium-deps:${CHROMIUM_TAG:-159.0.8154.113}" bash -euo pipefail -c '
  mkdir -p "$HOME"
  Xvfb :7 -screen 0 1240x800x24 >/dev/null 2>&1 & export DISPLAY=:7
  sed "s/button=\"A-/button=\"W-A-/" /etc/xdg/openbox/rc.xml > "$HOME/rc.xml"  # Alt-click is the pages’
  sleep 1; openbox --config-file "$HOME/rc.xml" >/dev/null 2>&1 &
  timeout "${LIMIT:-110}" dbus-run-session -- /chromium/third_party/node/linux/node-linux-x64/bin/node "/src/desktop/tests/$TEST.mjs" \
    "$PROGRAM" /result 2> >(tee /result/log.txt >&2)'
# A CHECK Chromium lets pass today ends the browser in a version to come.
! grep -a "Check failed" "$OUT/log.txt" || { echo "FAILED: a check of Chromium's"; exit 1; }
