#!/bin/bash
# test-core-linux.sh [swift test arguments]: builds CraCore and runs its tests on Linux, in a container (podman or docker).
# Python is in the image because the app icon tests run scripts/make-layered-app-icons.py.
#   scripts/test-core-linux.sh --filter PortableFoundationTests
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE=cra-core-linux:swift-6.4.4
if command -v podman >/dev/null; then ENGINE=podman; USER_ARGS=(--userns=keep-id)
elif command -v docker >/dev/null; then ENGINE=docker; USER_ARGS=(--user "$(id -u):$(id -g)")
else echo "needs podman or docker" >&2; exit 2; fi
"$ENGINE" image inspect "$IMAGE" >/dev/null 2>&1 || "$ENGINE" build -t "$IMAGE" - <<'IMAGE_FILE'
FROM docker.io/library/swift:6.4.4
RUN apt-get update && apt-get install -y python3 python3-pil && rm -rf /var/lib/apt/lists/*
IMAGE_FILE
exec "$ENGINE" run --rm --init "${USER_ARGS[@]}" -e HOME=/tmp -e CRA_UPDATE_LOOK -v "$REPO":/src:z -w /src "$IMAGE" \
  swift test --package-path Packages/CraCore "$@"
