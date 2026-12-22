#!/bin/bash
# test-desktop-shell-windows.sh: desktop/tests/shell_test.cc for Windows, on the CraShell.dll of build-desktop-windows.sh, under
# Wine: a first look before a Windows PC, not a replacement for one. Tests that need a keyring or their own servers are Linux's.
# CRA_FOLDER: another folder given to build-desktop-windows.sh.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
ROOT="${CHROMIUM_WIN_ROOT:-$HOME/chromium-cra-win}"
CRA="${CRA_FOLDER:-$ROOT/src/out/Cra_win_x64}/cra"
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
  "${build[@]}" desktop/tests/shell_test.cc .build/desktop-windows/CraShell.lib -ladvapi32 -lcrypt32 -o .build/desktop-windows/shell_test.exe
  mkdir -p .build/desktop-windows/wine; "${build[@]}" -shared desktop/tests/wine_userenv.cc -lkernel32 -o .build/desktop-windows/wine/userenv.dll'
podman run --rm --init --network none --userns=keep-id --security-opt label=disable -v "$CRA":/cra:ro -v "$OUT/shell_test.exe":/shell_test.exe:ro -v "$OUT/wine/userenv.dll":/userenv.dll:ro -v "$REPO/resources":/resources:ro \
  -v "$REPO/desktop/tests":/tests:ro -v "$REPO/desktop/tests":/src/desktop/tests:ro -v "$REPO/Tests/Fixtures":/src/Tests/Fixtures:ro -e HOME=/tmp/home -e WINEDEBUG="${WINEDEBUG:--all}" -e WINEPREFIX=/tmp/home/wine -e WINEDLLOVERRIDES="userenv=n;mscoree,mshtml=" cra-wine timeout 400 bash -euo pipefail -c '
  mkdir -p /tmp/home /tmp/run; cp /cra/*.dll /shell_test.exe /userenv.dll /tmp/run/; cp -r /cra/ui /cra/blocklist /cra/live-folder-plugins /cra/l10n /tmp/run/
  wineboot -i >/dev/null 2>&1; wineserver -w
  run() { local data="$1"; shift; mkdir -p "/tmp/$data"; [ -f "/tmp/$data/settings.json" ] || echo "{\"hasSeenImportPrompt\": true}" > "/tmp/$data/settings.json"
    CRA_DATA_DIR="Z:/tmp/$data" CRA_TEST_CLOUD_FILES="in the cloud" CRA_TEST_DOWNLOADS_DIR="Z:/tmp/downloads" CRA_IMPORT_HOME="Z:/tmp/${HOME_OF:-none}" wine /tmp/run/shell_test.exe "$@"; }
  mkdir /tmp/downloads /tmp/shared; echo other > /tmp/downloads/other.txt; echo other > "/tmp/downloads/in the cloud.exe"
  mkdir /tmp/locales; touch /tmp/locales/{en-US,fr,fr_FEMININE}.pak
  CRA_L10N_LANGUAGE=fr run french french
  run data make; run data check; run sidebar sidebar; CRA_SLEEP_SPEED=600 run sleep sleep
  for each in desk laptop desk-again; do
    device="${each%-again}"; CRA_SYNC_DEVICE="${device^}" run "sync-$device" "sync-$each" "Z:/tmp/shared"
  done
  sed -i -E "s/(\"timeLastActiveAt\" *: *\")20[0-9]{2}/\12020/g" /tmp/data/sidebar.json
  run data archive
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
  ls /tmp/data'
