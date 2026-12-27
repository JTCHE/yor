#!/bin/bash
# test-desktop-shell-windows.sh: desktop/tests/shell_test.cc for Windows, on the YorShell.dll of build-desktop-windows.sh, under
# Wine: a first look before a Windows PC, not a replacement for one. Its last part is an update of Cra's own, downloaded from a
# server here, that an installer of a made-up Cra puts in place. Tests that need a keyring or live folders are Linux's.
# CRA_FOLDER: another folder given to build-desktop-windows.sh. SHELL_CONFIG=debug, given to it too: a locked space with a test's password,
# which a released shell doesn't take.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
ROOT="${CHROMIUM_WIN_ROOT:-$HOME/chromium-cra-win}"
YOR="${CRA_FOLDER:-$ROOT/src/out/Cra_win_x64}/yor"
OUT="$REPO/.build/desktop-windows"
podman image exists cra-wine || podman build -t cra-wine - <<END
FROM docker.io/library/archlinux:latest
RUN pacman -Syu --noconfirm wine python openssl && pacman -Scc --noconfirm
END
podman run --rm --init --network none --userns=keep-id --security-opt label=disable --device /dev/fuse --cap-add SYS_ADMIN -e HOME=/tmp \
  -v "$REPO":/src -v "$ROOT/src/third_party/depot_tools/win_toolchain/vs_files.ciopfs":/tools -v "$ROOT/src/build/ciopfs":/ciopfs:ro -w /src cra-swift-win:6.4.4 bash -euo pipefail -c '
  mkdir /tmp/ms; /ciopfs -o use_ino /tools /tmp/ms
  root=("/tmp/ms/"??????????); root="${root[0]}"; vc="$(echo "$root"/vc/tools/msvc/14.*)"; kits="$root/windows kits/10"; version="$(ls "$kits/include")"
  build=(clang++ -target x86_64-unknown-windows-msvc -std=c++20 -Wall -Werror -D_CRT_SECURE_NO_WARNINGS -fms-runtime-lib=dll -isystem "$(clang++ -print-resource-dir)/include" -isystem "$vc/include"
    -isystem "$kits/include/$version/ucrt" -isystem "$kits/include/$version/um" -isystem "$kits/include/$version/shared" -fuse-ld=lld
    -L"$vc/lib/x64" -L"$kits/lib/$version/um/x64" -L"$kits/lib/$version/ucrt/x64")
  "${build[@]}" desktop/tests/shell_test.cc .build/desktop-windows/YorShell.lib -ladvapi32 -lcrypt32 -o .build/desktop-windows/shell_test.exe
  mkdir -p .build/desktop-windows/wine; "${build[@]}" -shared desktop/tests/wine_userenv.cc -lkernel32 -o .build/desktop-windows/wine/userenv.dll'
SETUPS="$(mktemp -d)"; trap 'rm -rf "$SETUPS"' EXIT
SAYS=1 "$REPO/scripts/made-up-setups-windows.sh" "$SETUPS" 0.1.0-alpha.2 0.1.0-alpha.3
podman run --rm --init --network none --userns=keep-id --security-opt label=disable -v "$SETUPS":/setups:ro -v "$REPO/scripts":/src/scripts:ro -v "$YOR":/yor:ro -v "$OUT/shell_test.exe":/shell_test.exe:ro -v "$OUT/wine/userenv.dll":/userenv.dll:ro -v "$REPO/resources":/resources:ro \
  -v "$REPO/desktop/tests":/tests:ro -v "$REPO/desktop/tests":/src/desktop/tests:ro -v "$REPO/Tests/Fixtures":/src/Tests/Fixtures:ro -e HOME=/tmp/home -e CONFIG="${SHELL_CONFIG:-release}" -e WINEDEBUG="${WINEDEBUG:--all}" -e WINEPREFIX=/tmp/home/wine -e WINEDLLOVERRIDES="userenv=n,b;mscoree,mshtml=" cra-wine timeout 600 bash -euo pipefail -c '
  mkdir -p /tmp/home /tmp/run; cp /yor/*.dll /shell_test.exe /userenv.dll /tmp/run/; cp -r /yor/ui /yor/blocklist /yor/live-folder-plugins /yor/l10n /tmp/run/
  wineboot -i >/dev/null 2>&1; wineserver -w
  run() { local data="$1"; shift; mkdir -p "/tmp/$data"; [ -f "/tmp/$data/settings.json" ] || echo "{\"hasSeenImportPrompt\": true}" > "/tmp/$data/settings.json"
    CRA_DATA_DIR="Z:/tmp/$data" CRA_TEST_CLOUD_FILES="in the cloud" CRA_TEST_DOWNLOADS_DIR="Z:/tmp/downloads" CRA_IMPORT_HOME="Z:/tmp/${HOME_OF:-none}" wine /tmp/run/shell_test.exe "$@"; }
  mkdir /tmp/downloads /tmp/shared; echo other > /tmp/downloads/other.txt; echo other > "/tmp/downloads/in the cloud.exe"
  mkdir /tmp/locales; touch /tmp/locales/{en-US,fr,fr_FEMININE}.pak
  CRA_L10N_LANGUAGE=fr run french french
  run data make; run data check; run sidebar sidebar; mkdir -p /tmp/privacy; python3 /tests/make_history.py /tmp/privacy; run privacy privacy; python3 /tests/lock_space.py /tmp/privacy Family; cp -r /tmp/privacy /tmp/behind
  if [ "$CONFIG" = debug ]; then run privacy locked; run behind behind; else run behind released; fi
  run library library; run reading reading; run system system; CRA_SLEEP_SPEED=600 run sleep sleep
  for each in desk laptop desk-again; do
    device="${each%-again}"; CRA_SYNC_DEVICE="${device^}" run "sync-$device" "sync-$each" "Z:/tmp/shared"
  done
  sed -i -E "s/(\"timeLastActiveAt\" *: *\")20[0-9]{2}/\12020/g" /tmp/data/sidebar.json
  run data archive
  # An agent, through the pipe.
  cp /yor/yor-mcp.exe /tmp/run/; mkdir -p /tmp/agents-home/.codex /tmp/agents-home/AppData/Roaming/Code/User
  AGENTS_WINE="wine /tmp/run/shell_test.exe start" CRA_AGENT_CONFIG_HOME=/tmp/agents-home python3 /tests/agents_client.py Z:/tmp/run/yor-mcp.exe /tmp/agents /tmp/control & client=$!
  CRA_AGENT_CONFIG_HOME=Z:/tmp/agents-home run agents agents Z:/tmp/control; wait $client
  # Another browser, its key and an older password protected for this person by the Windows of Wine.
  protect() { wine /tmp/run/shell_test.exe protect "$1"; }
  python3 /tests/make_kept_home.py /tmp/kept-home windows "$(protect 000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f)" "$(protect 6f6c64657220686f727365)"
  HOME_OF=kept-home run kept kept
  # The browsers in Windows'"'"' places, open meanwhile, and the first launch with them.
  key="$(protect 000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f)"
  for each in windows store; do
    browsers="$(python3 /src/desktop/tests/make_browsers.py "/tmp/$each-home" "$each" "$key")"
    HOME_OF="$each-home" run "places-$each" places $browsers
  done
  python3 /src/desktop/tests/make_home.py /tmp/linux-home
  mkdir -p /tmp/first-home/AppData/Local/Google/Chrome /tmp/first-home/AppData/Roaming/Mozilla
  mv /tmp/linux-home/.config/google-chrome "/tmp/first-home/AppData/Local/Google/Chrome/User Data"
  mv /tmp/linux-home/.mozilla/firefox /tmp/first-home/AppData/Roaming/Mozilla/Firefox
  mkdir /tmp/first; echo "{}" > /tmp/first/settings.json
  HOME_OF=first-home run first onboarding
  # Updates: refused, then put in place by the new version'"'"'s installer once the shell has ended, which opens it.
  openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj /CN=localhost -addext subjectAltName=DNS:localhost -keyout /tmp/key -out /tmp/cert 2>/dev/null
  cat /tmp/key /tmp/cert > /tmp/both; openssl x509 -in /tmp/cert -outform DER -out /tmp/cert.der; wine /tmp/run/shell_test.exe trust Z:/tmp/cert.der
  python3 /src/desktop/tests/make_update.py /tmp/releases /setups/out2/yor-setup-x64.exe
  python3 /src/desktop/tests/list_server.py /tmp/both /tmp/releases 2> /tmp/asked & server=$!
  wine /setups/out1/yor-setup-x64.exe /S; wineserver -w
  yor="$(echo /tmp/home/wine/drive_c/users/*/AppData/Local/Programs/Yor)"; [ "$(cat "$yor/yor/version")" = 0.1.0-alpha.2 ]
  update() {  # <what> <releases> <version>
    CRA_UPDATE_TEST="{\"feed\":\"https://localhost:8099/updates-$2\",\"key\":\"$(cat /tmp/releases/key.pub)\",\"version\":\"$3\",\"install\":\"setup\",\"target\":\"C:/${yor#*drive_c/}\"}" run update update "$1"
  }
  for each in unsigned forged old damaged; do rm -f /tmp/update/update.json; update $each $each 0.1.0-alpha.2; done
  wineserver -w; [ "$(cat "$yor/yor/version")" = 0.1.0-alpha.2 ] || { echo "FAILED: a refused update was installed"; exit 1; }
  rm /tmp/update/update.json; update good good 0.1.0-alpha.2
  for n in $(seq 60); do [ ! -e "$yor/opened" ] || break; sleep 1; done
  [ -e "$yor/opened" ] || { echo "FAILED: the new Yor did not open"; exit 1; }
  [ "$(cat "$yor/yor/version")" = 0.1.0-alpha.3 ] && [ -f "$yor/locales/new.pak" ] && [ ! -e "$yor/locales/old one.pak" ] || { echo "FAILED: the update is not in place"; exit 1; }
  [ -z "$(ls -d "$yor".yor-* 2>/dev/null)" ] || { echo "FAILED: something is left beside it"; exit 1; }
  update after good 0.1.0-alpha.3
  update off good 0.1.0-alpha.2
  kill $server; echo "an update put in place by its installer: ok"
  ls /tmp/data'
