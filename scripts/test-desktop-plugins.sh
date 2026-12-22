#!/bin/bash
# test-desktop-plugins.sh: the Mac's own tests of the live folder plugins (scripts/test-live-folder-plugins.sh) on Linux, in the
# engine the desktop shell runs them with, and what that engine keeps from them; and of Quick Actions in JavaScript.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
"$REPO/scripts/fetch-quickjs.sh"
IMAGE=docker.io/library/swift:6.4.4-jammy
podman image exists "$IMAGE" || podman pull "$IMAGE"
podman run --rm --init --network none --userns=keep-id -e HOME=/tmp -v "$REPO":/src:z -w /src "$IMAGE" bash -euo pipefail -c '
  out="$(mktemp -d)"
  clang -O1 -w -D_GNU_SOURCE -Ivendor/quickjs/include -c vendor/quickjs/quickjs-amalgam.c -o "$out/quickjs.o"
  clang -O1 -Wall -Wextra -Werror -Ivendor/quickjs/include -Idesktop/plugin-engine/include -c desktop/plugin-engine/cra_plugin_engine.c -o "$out/engine.o"
  clang -O1 -Wall -Wextra -Werror -D_GNU_SOURCE -Idesktop/plugin-engine/include -c desktop/plugin-engine/cra_plugin_apart.c -o "$out/apart.o"
  clang -O1 -Wall -Wextra -Werror -Idesktop/plugin-engine/include desktop/plugin-host/main.c "$out"/*.o -lm -o "$out/YorPluginHost"
  clang -O1 -Wall -Wextra -Werror -D_GNU_SOURCE -Idesktop/plugin-engine/include desktop/tests/plugin_apart_test.c "$out/engine.o" "$out/quickjs.o" -lm -o "$out/apart_test"
  "$out/apart_test" "$out/YorPluginHost"
  # The last test is of the Mac sandbox.
  sed "s/try sandboxed(executable: executable)/try PluginEngineTests.run()/; /    private static func sandboxed/,/^    }/d" Tests/LiveFolderPluginProcessTests.swift > "$out/Main.swift"
  swiftc -swift-version 5 -wmo -parse-as-library -module-name CraCore -suppress-warnings -DCRA_DESKTOP -Xcc -fmodule-map-file=desktop/plugin-engine/include/module.modulemap -Idesktop/plugin-engine/include \
    $(find Packages/CraCore/Sources/CraCore -name "*.swift") desktop/shell/PluginEngine.swift desktop/tests/PluginEngineTests.swift "$out/Main.swift" Tests/LiveFolderProviderTests.swift Tests/QuickActionScriptProcessTests.swift \
    "$out"/*.o -lm -o "$out/plugin-tests"
  "$out/plugin-tests" "$out/YorPluginHost"'
