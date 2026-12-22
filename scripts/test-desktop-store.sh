#!/bin/bash
# test-desktop-store.sh: the Mac's own store and sync tests (Tests/StoreTests.swift) on Linux, against the desktop shell's build of
# the same files.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
"$REPO/scripts/fetch-sqlite.sh"
"$REPO/scripts/fetch-quickjs.sh"
mkdir -p "$REPO/build/store-tests"
python3 "$REPO/desktop/tests/store_tests.py" "$REPO/Tests/StoreTests.swift" "$REPO/build/store-tests/StoreTests.swift"
IMAGE=docker.io/library/swift:6.4.4-jammy
podman image exists "$IMAGE" || podman pull "$IMAGE"
podman run --rm --init --network none --userns=keep-id -e HOME=/tmp -e CRA_STORE_TESTS=1 -e CRA_RESOURCES=/src/resources -v "$REPO":/src:z -w /src "$IMAGE" bash -euo pipefail -c '
  flags=(--scratch-path .build/desktop-store -Xswiftc -DCRA_DESKTOP)
  swift build "${flags[@]}" --product StoreTests
  tests="$(swift build "${flags[@]}" --show-bin-path)/StoreTests"
  [ $# = 0 ] || exec "$tests" "$@"
  # As scripts/test-store.sh: the slowest in processes of their own, beside the rest.
  logs="$(mktemp -d)"; pids=(); failed=0
  for r in 1 2 3 4 5 6; do "$tests" --rest $r/6 > "$logs/rest-$r" 2>&1 & pids+=($!); done
  for p in $("$tests" --parts); do "$tests" --part $p > "$logs/$p" 2>&1 & pids+=($!); done
  for p in "${pids[@]}"; do wait "$p" || { echo "FAIL: a process ended with $?"; failed=1; }; done
  cat "$logs"/*
  [ $failed = 0 ] && echo "desktop store tests: ok"' -- "$@"
