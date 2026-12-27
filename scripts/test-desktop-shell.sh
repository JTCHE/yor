#!/bin/bash
# test-desktop-shell.sh: the desktop shell (desktop/shell) on Linux, driven from C++ through its C API: tabs and spaces
# made in one process are there in the next.
# SWIFT_FLAGS below must be those of assemble-desktop-linux.sh, which then only relinks: Ubuntu 22.04, so the shell runs
# on any distribution since, and CRA_DESKTOP, which leaves out what would need libxml2 (UpdateChannel.swift).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
"$REPO/scripts/fetch-sqlite.sh"
"$REPO/scripts/fetch-quickjs.sh"
# With zstd, for the updates.
IMAGE=cra-shell-linux:swift-6.4.4-jammy
podman image exists "$IMAGE" || podman build -t "$IMAGE" - <<'END'
FROM docker.io/library/swift:6.4.4-jammy
RUN apt-get update && apt-get install -y --no-install-recommends zstd && rm -rf /var/lib/apt/lists/*
END
# NETWORK=1: the real block lists' servers.
NET=(--network none --tmpfs /etc/ssl/certs:mode=1777,notmpcopyup); [ -z "${NETWORK:-}" ] || NET=()
podman run --rm --init "${NET[@]}" -e NETWORK="${NETWORK:-}" --userns=keep-id -e HOME=/tmp -e CRA_RESOURCES=/src/resources -v "$REPO":/src:z -w /src "$IMAGE" bash -euo pipefail -c '
  flags=(--scratch-path .build/desktop -Xswiftc -DCRA_DESKTOP -Xswiftc -no-toolchain-stdlib-rpath)
  swift build "${flags[@]}" --product YorShell
  swift build "${flags[@]}" --product YorPluginHost
  lib="$(swift build "${flags[@]}" --show-bin-path)"
  export LD_LIBRARY_PATH="$(dirname "$(dirname "$(readlink -f "$(command -v swift)")")")/lib/swift/linux"
  test_dir="$(mktemp -d)"
  clang++ -std=c++20 -Wall -Werror desktop/tests/shell_test.cc -L"$lib" -lYorShell -Wl,-rpath,"$lib" -o "$test_dir/shell_test"
  clang++ -std=c++20 -Wall -Wextra -Werror desktop/tests/bridge_test.cc -o "$test_dir/bridge_test"
  "$test_dir/bridge_test"
  export CRA_DATA_DIR="$test_dir/data" CRA_TEST_CLOUD_FILES="in the cloud" CRA_TEST_DOWNLOADS_DIR="$test_dir/downloads"
  mkdir "$CRA_TEST_DOWNLOADS_DIR"; echo other > "$CRA_TEST_DOWNLOADS_DIR/other.txt"; echo other > "$CRA_TEST_DOWNLOADS_DIR/in the cloud.exe"
  if [ -z "$NETWORK" ]; then
  # Lists that do arrive, from a server of its own.
  openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj /CN=localhost -addext subjectAltName=DNS:localhost -keyout "$test_dir/key" -out "$test_dir/cert" 2>/dev/null
  cat "$test_dir/key" "$test_dir/cert" > "$test_dir/both"; cp "$test_dir/cert" /etc/ssl/certs/ca-certificates.crt
  python3 desktop/tests/make_update.py "$test_dir/releases"
  python3 desktop/tests/make_translation.py "$test_dir/releases"
  python3 desktop/tests/list_server.py "$test_dir/both" "$test_dir/releases" 2> "$test_dir/asked" & server=$!; trap "kill $server" EXIT
  export CRA_STANDARD_YOUTUBE_LISTS="https://localhost:8099/1,https://localhost:8099/2" CRA_STANDARD_POPUP_LISTS="https://localhost:8099/3,https://localhost:8099/4"
  fi
  clang -shared -fPIC -O2 -w -Idesktop/signature/include desktop/signature/cra_signature.c -o "$test_dir/signature.so"
  python3 desktop/tests/signature_test.py "$test_dir/signature.so"
  python3 desktop/tests/make_home.py "$test_dir/home"
  # The desktop, whose links go to another browser.
  printf "%s\n" "#!/bin/sh" "case \$1 in get) echo other.desktop;; set) [ \$3 = other.desktop ];; esac" > "$test_dir/xdg-settings"; chmod +x "$test_dir/xdg-settings"
  printf "\377\330\377\340 a wallpaper" > "$test_dir/wallpaper.jpg"
  export CRA_TEST_WALLPAPER="$test_dir/wallpaper.jpg"
  export CRA_TEST_XDG_SETTINGS="$test_dir/xdg-settings"
  export XDG_DATA_HOME="$test_dir/share"
  CRA_DATA_DIR="$test_dir/first" XDG_CONFIG_HOME="$test_dir/config" CRA_IMPORT_HOME="$test_dir/home" CRA_IMPORT_KEYRING="a secret in the keyring" "$test_dir/shell_test" onboarding
  CRA_PANELS=1 CRA_DATA_DIR="$test_dir/panels" XDG_CONFIG_HOME="$test_dir/config-panels" CRA_IMPORT_HOME="$test_dir/home" CRA_IMPORT_KEYRING="" "$test_dir/shell_test" panels
  for each in data import live kept sidebar privacy library reading extensions plugins developer containers sleep easels translate; do mkdir -p "$test_dir/$each"; echo "{\"hasSeenImportPrompt\": true}" > "$test_dir/$each/settings.json"; done
  export XDG_CONFIG_HOME="$test_dir/config-make"
  mkdir -p "$test_dir/translation/ui"; ln -s /src/resources/* "$test_dir/translation"; ln -s /src/desktop/ui/public/translator "$test_dir/translation/ui/translator"
  "$test_dir/shell_test" make
  # A sidebar cut short, as by a full disk: the one before it is back with its windows, and is saved again.
  cp -r "$CRA_DATA_DIR" "$test_dir/damaged"; (cd "$test_dir/damaged"; mv sidebar.json sidebar.json.bak; head -c 300 sidebar.json.bak > sidebar.json; rm -f sidebar.json.recovery*; touch -d 2020-01-01 windows.json)
  cp -r "$test_dir/damaged" "$test_dir/damaged-fresh"
  CRA_TEST_DAMAGED=1 CRA_WINDOW_BUTTONS=circles CRA_DATA_DIR="$test_dir/damaged" "$test_dir/shell_test" check
  grep -q Travail "$test_dir/damaged/sidebar.json" && [ "$test_dir/damaged/windows.json" -nt "$test_dir/data/settings.json" ] && ls "$test_dir/damaged"/sidebar.json.corrupt "$test_dir/damaged"/sidebar.json.recovery || { echo "FAILED: the sidebar and its windows are not saved after it"; exit 1; }
  CRA_WINDOW_BUTTONS=circles CRA_DATA_DIR="$test_dir/damaged-fresh" "$test_dir/shell_test" fresh
  grep -q Travail "$test_dir/damaged-fresh/sidebar.json.recovery" && ! grep -q Travail "$test_dir/damaged-fresh/sidebar.json" || { echo "FAILED: Start Fresh, with the backup kept"; exit 1; }
  CRA_WINDOW_BUTTONS=circles "$test_dir/shell_test" check
  CRA_DATA_DIR="$test_dir/sidebar" "$test_dir/shell_test" sidebar
  python3 desktop/tests/make_history.py "$test_dir/privacy"
  CRA_DATA_DIR="$test_dir/privacy" "$test_dir/shell_test" privacy
  python3 desktop/tests/lock_space.py "$test_dir/privacy" Family
  cp -r "$test_dir/privacy" "$test_dir/behind"
  CRA_DATA_DIR="$test_dir/privacy" "$test_dir/shell_test" locked
  CRA_DATA_DIR="$test_dir/behind" "$test_dir/shell_test" behind
  CRA_DATA_DIR="$test_dir/library" "$test_dir/shell_test" library
  CRA_DATA_DIR="$test_dir/reading" "$test_dir/shell_test" reading
  hosts="$test_dir/config-hosts"; mkdir -p "$hosts"/{google-chrome,chromium}/NativeMessagingHosts
  for each in com.locker com.openai.codexextension com.anthropic.claude_code_browser_extension; do echo "{\"description\": \"from Chrome\"}" > "$hosts/google-chrome/NativeMessagingHosts/$each.json"; done
  for each in com.locker com.kelp; do echo "{\"description\": \"from Chromium\"}" > "$hosts/chromium/NativeMessagingHosts/$each.json"; done
  XDG_CONFIG_HOME="$hosts" CRA_DATA_DIR="$test_dir/extensions" "$test_dir/shell_test" extensions
  # A plugin of the person’s own, with the program that runs it beside the shell as in a package.
  mkdir "$test_dir/apart"; ln -s /src/resources/l10n /src/resources/blocklist "$test_dir/apart"; cp -r /src/resources/live-folder-plugins "$lib/YorPluginHost" "$test_dir/apart"
  python3 desktop/tests/make_plugin.py "$test_dir/zips"
  CRA_RESOURCES="$test_dir/apart" CRA_DATA_DIR="$test_dir/plugins" "$test_dir/shell_test" plugins "$test_dir/zips"
  CRA_DATA_DIR="$test_dir/developer" "$test_dir/shell_test" developer
  CRA_DATA_DIR="$test_dir/containers" "$test_dir/shell_test" containers
  # With the desktop entry a package would have installed.
  mkdir -p "$test_dir/entries/applications"; sed "s|@PROGRAM@|/opt/yor/yor-browser|" desktop/linux/yor.desktop > "$test_dir/entries/applications/yor.desktop"
  mkdir "$test_dir/system"; echo "{\"hasSeenImportPrompt\": true}" > "$test_dir/system/settings.json"
  CRA_DATA_DIR="$test_dir/system" CRA_LAUNCHER_FOLDER=/opt/yor XDG_DATA_DIRS="$test_dir/entries" CRA_TEST_ENTRY="$XDG_DATA_HOME/applications/yor.desktop" "$test_dir/shell_test" system
  CRA_DATA_DIR="$test_dir/easels" "$test_dir/shell_test" easels
  # The folders of one who had Cra: while it is open, then once it is closed, and at the start after.
  moved="$test_dir/moved"; mkdir -p "$moved/config/cra/Chromium/Default" "$moved/config/autostart" "$moved/data/Cra" "$moved/data/applications" "$moved/cache/cra"
  cp "$test_dir/data/"*.json "$moved/data/Cra/"; sed -i "0,/\"title\" *: *\"[^\"]*\"/s//\"title\":\"Kept from Cra\"/" "$moved/data/Cra/sidebar.json"
  printf cookies > "$moved/config/cra/Chromium/Default/Cookies"; ln -s "$(hostname)-$$" "$moved/config/cra/Chromium/SingletonLock"
  printf "[Desktop Entry]\nType=Application\nName=Cra\nExec=\"/opt/cra/cra-browser\"\nIcon=cra\n" > "$moved/config/autostart/cra.desktop"
  printf "[Default Applications]\nx-scheme-handler/https=cra.desktop\n" > "$moved/config/mimeapps.list"; touch "$moved/data/applications/yor.desktop"
  printf "[Desktop Entry]\nName=Chat\nExec=/opt/cra/cra-browser --app-id=abc\n" > "$moved/data/applications/chrome-abc-Default.desktop"
  for each in open closed again; do
    env -u CRA_DATA_DIR HOME="$moved" XDG_CONFIG_HOME="$moved/config" XDG_DATA_HOME="$moved/data" XDG_CACHE_HOME="$moved/cache" "$test_dir/shell_test" moved $each
    [ $each != open ] || rm "$moved/config/cra/Chromium/SingletonLock"
  done
  # Two runs: the languages and the choices are kept.
  if [ -z "$NETWORK" ]; then
    for each in translate translate-again; do
      CRA_DATA_DIR="$test_dir/translate" CRA_TRANSLATION_MODELS="$test_dir/releases/translation.json" CRA_TRANSLATION_IDLE=1 CRA_RESOURCES="$test_dir/translation" "$test_dir/shell_test" $each
    done
  fi
  # An agent, with the program it starts beside the library as a package has them.
  mkdir -p "$test_dir/agents" "$test_dir/agents-home/.codex" "$test_dir/agents-home/.config/Code/User" "$test_dir/with-mcp"; ln -s /src/resources/* "$test_dir/with-mcp"; chmod 700 "$test_dir/agents"
  echo "{\"hasSeenImportPrompt\": true}" > "$test_dir/agents/settings.json"
  clang -O2 -Wall -Wextra -Werror desktop/mcp/yor_mcp.c -o "$test_dir/with-mcp/yor-mcp" -ldl; ln -s "$lib/libYorShell.so" "$test_dir/with-mcp/"
  (cd "$test_dir/agents"; export CRA_DATA_DIR="$test_dir/agents" CRA_RESOURCES="$test_dir/with-mcp" CRA_AGENT_CONFIG_HOME="$test_dir/agents-home"
   PORTS_BEFORE="$(cat /proc/net/tcp /proc/net/tcp6 2>/dev/null | awk "\$4 == \"0A\" {print \$2}" | tr "\n" " ")" python3 /src/desktop/tests/agents_client.py "$test_dir/with-mcp/yor-mcp" "$test_dir/agents" "$test_dir/control" & client=$!
   "$test_dir/shell_test" agents "$test_dir/control"; wait $client)
  # The computer in a language Cra has, and in one it does not.
  mkdir -p "$test_dir/package/yor" "$test_dir/package/locales"; ln -s /src/resources/* "$test_dir/package/yor"; touch "$test_dir/package/locales"/{en-US,fr,fr_FEMININE,nl}.pak
  cp desktop/linux/update.sh "$test_dir/package/yor/"; mkdir "$test_dir/reopened"; printf "#!/bin/sh\ntouch \"\${0%%/*}/open\"\n" > "$test_dir/reopened/yor-browser"; chmod 755 "$test_dir/reopened/yor-browser"
  for each in "french fr_FR.UTF-8" "other nl_NL.UTF-8"; do
    set -- $each; mkdir "$test_dir/$1"; echo "{\"hasSeenImportPrompt\": true}" > "$test_dir/$1/settings.json"
    CRA_UPDATE_TEST="{\"feed\":\"https://localhost:1/none\",\"key\":\"\",\"version\":\"1.0.0\",\"install\":\"folder\",\"target\":\"$test_dir/reopened\"}" LC_ALL="$2" LANGUAGE= CRA_RESOURCES="$test_dir/package/yor" CRA_DATA_DIR="$test_dir/$1" "$test_dir/shell_test" "$1"
  done
  # French chosen in the second one, in Settings: it quits, opens again, and speaks it.
  for _ in $(seq 50); do [ ! -e "$test_dir/reopened/open" ] || break; sleep 0.1; done
  [ -e "$test_dir/reopened/open" ] || { echo "Restart Cra did not open it again" >&2; exit 1; }
  LC_ALL=nl_NL.UTF-8 LANGUAGE= CRA_RESOURCES="$test_dir/package/yor" CRA_DATA_DIR="$test_dir/other" "$test_dir/shell_test" chosen
  # Tabs put to sleep, ten minutes going by in a second.
  CRA_DATA_DIR="$test_dir/sleep" CRA_SLEEP_SPEED=600 "$test_dir/shell_test" sleep
  # Live folders, on feeds of that server.
  [ -n "$NETWORK" ] || for each in live live-again; do CRA_DATA_DIR="$test_dir/live" "$test_dir/shell_test" $each; done
  # An update each way, the last ones put in place by desktop/linux/update.sh once the shell has ended.
  if [ -z "$NETWORK" ]; then
    export UPDATES="$test_dir/releases"; mkdir "$test_dir/resources"; ln -s /src/resources/* "$test_dir/resources"; cp desktop/linux/update.sh desktop/linux/install-package.sh "$test_dir/resources"
    updates() {  # <what> <releases> <version> <install> <replaced>
      CRA_DATA_DIR="$test_dir/update-$4" CRA_RESOURCES="$test_dir/resources" CRA_UPDATE_TEST="{\"feed\":\"https://localhost:8099/updates-$2\",\"key\":\"$(cat "$UPDATES/key.pub")\",\"version\":\"$3\",\"install\":\"$4\",\"target\":\"$5\",\"asks\":\"$UPDATES/asks\"}" "$test_dir/shell_test" update "$1"
    }
    for each in folder appImage package deb; do mkdir "$test_dir/update-$each"; echo "{\"hasSeenImportPrompt\": true}" > "$test_dir/update-$each/settings.json"; done
    updates package good 0.1.0-alpha.2 package /nowhere
    # Our .deb, on a computer whose apt has our repository: told as well, and nothing more. Switched off, Yor updates it itself.
    mkdir -p "$test_dir/computer/etc/apt/sources.list.d" "$test_dir/computer/var/lib/dpkg/info" "$test_dir/packaged/yor"
    touch "$test_dir/computer/var/lib/dpkg/info/yor-browser.list" "$test_dir/packaged/yor/install-package.sh"
    repository() {  # <Enabled> <what>
      printf "Enabled: %s\nTypes: deb\nURIs: https://packages.yorbrowser.com/apt\nSuites: stable\nComponents: main\n" "$1" > "$test_dir/computer/etc/apt/sources.list.d/yor.sources"
      rm -rf "$test_dir/update-repository"; mkdir "$test_dir/update-repository"; echo "{\"hasSeenImportPrompt\": true}" > "$test_dir/update-repository/settings.json"
      CRA_DATA_DIR="$test_dir/update-repository" CRA_RESOURCES="$test_dir/resources" CRA_UPDATE_TEST="{\"feed\":\"https://localhost:8099/updates-good\",\"key\":\"$(cat "$UPDATES/key.pub")\",\"version\":\"0.1.0-alpha.2\",\"install\":\"deb\",\"target\":\"$test_dir/packaged\",\"asks\":\"$UPDATES/asks\",\"root\":\"$test_dir/computer\"}" "$test_dir/shell_test" update "$2"
    }
    repository yes package; repository no offered
    # What root runs, on managers that only say what they were given: a copy of the package, and only the one of the list.
    mkdir -p "$test_dir/managers"; for each in apt-get dnf pacman; do printf "#!/bin/sh\necho \"\${0##*/} \$*\"; for last; do :; done; cat \"\$last\"\n" > "$test_dir/managers/$each"; done; chmod 755 "$test_dir"/managers/*
    sed "s|^PATH=|PATH=$test_dir/managers:|" desktop/linux/install-package.sh > "$test_dir/install-package.sh"
    echo a package > "$test_dir/some.package"; sum="$(sha256sum "$test_dir/some.package" | cut -d" " -f1)"
    for each in "deb apt-get install -y .*/yor.deb" "rpm dnf install -y .*/yor.rpm" "arch pacman -U --noconfirm .*/yor.pkg.tar.zst"; do
      said="$(sh "$test_dir/install-package.sh" "${each%% *}" "$test_dir/some.package" "$sum" | tr "\n" "|")"
      [[ "$said" =~ ^${each#* }.a.package.$ ]] || { echo "FAILED: installing a package: $said"; exit 1; }
    done
    said=0; sh "$test_dir/install-package.sh" deb "$test_dir/some.package" "${sum//[0-9]/0}" 2>/dev/null || said=$?
    [ "$said" = 3 ] || { echo "FAILED: a package that is not the list’s was given to the manager"; exit 1; }
    updates deb good 0.1.0-alpha.2 deb "$UPDATES/installed"
    [ "$(cat "$UPDATES/asked-root")" = "deb a package of the new version $(sha256sum "$UPDATES/updates-good/yor-browser_0.1.0-alpha.3_amd64.deb" | cut -d" " -f1)" ] || { echo "FAILED: what root was asked"; cat "$UPDATES/asked-root"; exit 1; }
    for n in $(seq 100); do [ ! -e "$UPDATES/opened" ] || break; sleep 0.1; done
    [ "$(cat "$UPDATES/opened")" = 0.1.0-alpha.2 ] || { echo "FAILED: Cra did not open again"; exit 1; }; rm "$UPDATES/opened"
    for each in unsigned forged old damaged; do rm -f "$test_dir/update-folder/update.json"; updates $each $each 0.1.0-alpha.2 folder "$UPDATES/installed"; done
    [ "$(cat "$UPDATES/installed/yor/version")" = 0.1.0-alpha.2 ] || { echo "FAILED: a refused update was installed"; exit 1; }
    for each in folder appImage; do
      target="$UPDATES/installed"; [ $each = folder ] || target="$UPDATES/Yor of mine.AppImage"
      rm -f "$test_dir/update-$each/update.json"
      updates good good 0.1.0-alpha.2 $each "$target"
      for n in $(seq 100); do [ ! -e "$UPDATES/opened" ] || break; sleep 0.1; done
      [ "$(cat "$UPDATES/opened")" = 0.1.0-alpha.3 ] || { echo "FAILED: the new $each did not open"; exit 1; }
      rm "$UPDATES/opened"; [ -z "$(ls -d "$target".yor-* 2>/dev/null)" ] || { echo "FAILED: something is left beside it"; exit 1; }
      updates after good 0.1.0-alpha.3 $each "$target"
      updates off good 0.1.0-alpha.2 $each "$target"
    done
    # By itself with nobody there, after a download the network ended twice.
    rm -f "$test_dir/update-folder/update.json"; sed -i s/alpha.3/alpha.2/ "$UPDATES/installed/yor/version"
    CRA_UPDATE_IDLE_SECONDS=1 updates away broken 0.1.0-alpha.2 folder "$UPDATES/installed"
    for n in $(seq 100); do [ ! -e "$UPDATES/opened" ] || break; sleep 0.1; done
    [ "$(cat "$UPDATES/opened")" = 0.1.0-alpha.3 ] || { echo "FAILED: the new version did not open by itself"; exit 1; }
    [ "$(grep -c "GET /updates-broken/there/yor-linux-x64.tar.zst.* 206" "$test_dir/asked")" = 2 ] || { echo "FAILED: the download began again"; grep broken "$test_dir/asked"; exit 1; }
    grep -q "\"away\" *: *true" "$test_dir/update-folder/update.json" || { echo "FAILED: it is not known that Cra restarted by itself"; exit 1; }
    echo "updates put in place: ok"
  fi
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
