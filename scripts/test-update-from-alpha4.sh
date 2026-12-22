#!/bin/bash
# test-update-from-alpha4.sh [version]: what the last version called Cra, 0.1.0-alpha.4, does with a release of Yor's (docs/yor-name.md).
# Its own code, built from its own commit, finds, downloads, checks and installs a made-up one that has the real one's names and scripts
# (scripts/for-installed-cra.sh): installed for one person, unpacked by hand, and as an AppImage. Windows' part is
# scripts/test-desktop-installer-windows.sh, with alpha 4's own installer.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"; VERSION="${1:-0.1.0-beta.1}"
ALPHA4=c0b9fcd0e
OLD="$REPO/.build/alpha4"
if [ ! -d "$OLD/desktop" ]; then
  rm -rf "$OLD"; mkdir -p "$OLD"; git -C "$REPO" archive "$ALPHA4" | tar -xC "$OLD"
fi
"$OLD/scripts/fetch-sqlite.sh"; "$OLD/scripts/fetch-quickjs.sh"
IMAGE=cra-shell-linux:swift-6.4.4-jammy
podman image exists "$IMAGE" || { echo "run scripts/test-desktop-shell.sh first: it makes the image" >&2; exit 2; }
podman run --rm --init --network none --tmpfs /etc/ssl/certs:mode=1777,notmpcopyup --userns=keep-id -e HOME=/tmp -e VERSION="$VERSION" -v "$REPO":/new:ro,z -v "$OLD":/old:z -w /old "$IMAGE" bash -euo pipefail -c '
  flags=(--scratch-path .build/desktop -Xswiftc -DCRA_DESKTOP -Xswiftc -no-toolchain-stdlib-rpath)
  swift build "${flags[@]}" --product CraShell
  lib="$(swift build "${flags[@]}" --show-bin-path)"
  export LD_LIBRARY_PATH="$(dirname "$(dirname "$(readlink -f "$(command -v swift)")")")/lib/swift/linux"
  t="$(mktemp -d)"; mkdir "$t/work"
  mkdir "$t/desktop"; cp -r desktop/include "$t/desktop/include"; mkdir "$t/desktop/tests"; cp /new/desktop/tests/alpha4_update.cc "$t/desktop/tests/"
  clang++ -std=c++20 -Wall -Werror "$t/desktop/tests/alpha4_update.cc" -L"$lib" -lCraShell -Wl,-rpath,"$lib" -o "$t/alpha4"
  openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj /CN=localhost -addext subjectAltName=DNS:localhost -keyout "$t/key" -out "$t/cert" 2>/dev/null
  cat "$t/key" "$t/cert" > "$t/both"; cp "$t/cert" /etc/ssl/certs/ca-certificates.crt

  # The release: a browser that only says where it is, in the real folder with the real scripts.
  program() { printf "#!/bin/sh\nreadlink -f \"\$0\" > %s/opened.new; mv %s/opened.new %s/opened\n" "$t" "$t" "$t" > "$1"; chmod 755 "$1"; }
  files="$t/releases/updates-good"; mkdir -p "$files" "$t/yor/yor" "$t/yor/linux/icons"
  program "$t/yor/yor-browser"; echo "$VERSION" > "$t/yor/yor/version"; touch "$t/yor/.yor-package"
  cp /new/desktop/linux/install.sh "$t/yor/"; cp /new/desktop/linux/yor.desktop "$t/yor/linux/"; cp /new/engine/chromium/branding/desktop/{48,256}.png "$t/yor/linux/icons/"; cp /new/desktop/linux/update.sh "$t/yor/yor/"
  tar -C "$t" --zstd -cf "$files/yor-linux-x64.tar.zst" yor
  program "$files/Yor-$VERSION-x86_64.AppImage"; echo setup > "$files/Yor-Setup-$VERSION.exe"
  bash /new/scripts/for-installed-cra.sh "$files" "$VERSION"
  (cd "$files" && sha256sum -- * > SHA256SUMS)
  # Signed as the release is, with a key of this run; the alphas have no other check.
  bash /new/scripts/update-key.sh make "$t/signing" | tail -1 | sed "s/^ *//" > "$t/key.swift"
  UPDATE_KEY_FILE="$t/key.swift" DESKTOP_UPDATE_KEY="$(cat "$t/signing")" bash /new/scripts/update-key.sh sign "$files"
  printf "[{\"tag_name\":\"desktop-v0.1.0-alpha.4\",\"draft\":false,\"prerelease\":true,\"body\":\"\"},{\"tag_name\":\"desktop-v%s\",\"draft\":false,\"prerelease\":true,\"body\":\"- Yor\"}]" "$VERSION" > "$files/releases"
  python3 /new/desktop/tests/list_server.py "$t/both" "$t/releases" 2> "$t/asked" & server=$!; trap "kill $server" EXIT
  export CRA_STANDARD_YOUTUBE_LISTS=https://localhost:8099/1 CRA_STANDARD_POPUP_LISTS=https://localhost:8099/3

  # Alpha 4 where people have it, by its own install.sh.
  export HOME="$t/home" XDG_CONFIG_HOME="$t/home/.config" XDG_DATA_HOME="$t/home/.local/share"
  mkdir -p "$HOME/.config" "$t/cra/cra" "$t/cra/linux/icons"; program "$t/cra/cra-browser"; echo 0.1.0-alpha.4 > "$t/cra/cra/version"; touch "$t/cra/.cra-package"
  cp desktop/linux/install.sh "$t/cra/"; cp desktop/linux/cra.desktop "$t/cra/linux/"; cp engine/chromium/branding/desktop/{48,256}.png "$t/cra/linux/icons/"
  bash "$t/cra/install.sh" >/dev/null
  printf "[Default Applications]\nx-scheme-handler/http=cra.desktop\nx-scheme-handler/https=firefox.desktop;cra.desktop;\n" > "$XDG_CONFIG_HOME/mimeapps.list"
  mkdir "$t/unpacked"; cp -r "$t/cra" "$t/unpacked/cra"; program "$t/Cra of mine.AppImage"
  mkdir "$t/resources"; ln -s /old/resources/* "$t/resources"; cp desktop/linux/update.sh "$t/resources/"
  fail() { echo "FAILED: $*"; [ ! -e "$t/opened" ] || cat "$t/opened"; ls -laR "$HOME/.local" | head -40; exit 1; }
  takes() {  # <kind> <where> <what opens after>
    data="$t/data-$1-$RANDOM"; mkdir "$data"; echo "{\"hasSeenImportPrompt\": true}" > "$data/settings.json"; rm -f "$t/opened"
    CRA_DATA_DIR="$data" CRA_RESOURCES="$t/resources" CRA_UPDATE_TEST="{\"feed\":\"https://localhost:8099/updates-good\",\"key\":\"$(cut -d\" -f2 "$t/key.swift")\",\"version\":\"0.1.0-alpha.4\",\"install\":\"$1\",\"target\":\"$2\"}" "$t/alpha4" "$VERSION"
    for n in $(seq 200); do [ ! -e "$t/opened" ] || break; sleep 0.1; done
    [ "$(cat "$t/opened" 2>/dev/null)" = "$3" ] || fail "$2 does not open $3"
  }
  takes folder "$HOME/.local/opt/cra" "$HOME/.local/opt/yor/yor-browser"
  [ ! -e "$HOME/.local/opt/cra" ] && [ ! -L "$HOME/.local/bin/cra-browser" ] && [ ! -e "$XDG_DATA_HOME/applications/cra.desktop" ] && [ -z "$(find "$HOME/.local" -name "cra*")" ] || fail "something of Cra is left"
  [ "$(readlink "$HOME/.local/bin/yor-browser")" = "$HOME/.local/opt/yor/yor-browser" ] && grep -q "Name=Yor" "$XDG_DATA_HOME/applications/yor.desktop" && [ -f "$XDG_DATA_HOME/icons/hicolor/48x48/apps/yor.png" ] || fail "Yor is not installed"
  [ ! -e "$HOME/.local/opt/yor/cra-browser" ] && [ ! -e "$HOME/.local/opt/yor/cra" ] || fail "what was only for Cra stays"
  [ "$(cat "$XDG_CONFIG_HOME/mimeapps.list")" = "$(printf "[Default Applications]\nx-scheme-handler/http=yor.desktop\nx-scheme-handler/https=firefox.desktop;yor.desktop;")" ] || { cat "$XDG_CONFIG_HOME/mimeapps.list"; fail "no longer the default browser"; }
  echo "ok: installed by install.sh, Cra becomes Yor"
  takes folder "$t/unpacked/cra" "$t/unpacked/cra/yor-browser"
  echo "ok: unpacked by hand, it is Yor in the same folder"
  # The next update of that one, by Yor, whose archive has no cra-browser.
  rm "$t/opened"; mkdir "$t/next"; tar -C "$t/next" --zstd -xf "$files/yor-linux-x64.tar.zst"; sh "$t/unpacked/cra/yor/update.sh" 999999 "$t/next/yor" "$t/unpacked/cra" 1
  "$t/unpacked/cra/cra-browser"; [ "$(cat "$t/opened")" = "$t/unpacked/cra/yor-browser" ] || fail "its launcher opens nothing after the next update"
  echo "ok: and what opened it still does after the next"
  takes appImage "$t/Cra of mine.AppImage" "$t/Cra of mine.AppImage"
  cmp -s "$t/Cra of mine.AppImage" "$files/Yor-$VERSION-x86_64.AppImage" || fail "the AppImage is not the new one"
  echo "ok: the AppImage is the new one, under its own name"'
