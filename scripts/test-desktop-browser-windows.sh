#!/bin/bash
# test-desktop-browser-windows.sh <Yor's folder> [test] [new output folder]: the whole browser for Windows under Wine on a virtual
# screen with no network, through the tests of the Linux one (desktop/tests/*_test.mjs; default browser_test). The output folder keeps
# the data, the log and pictures. A first look before a Windows PC, not in its place: Wine has no sandbox for Chromium, draws
# without a graphics card and has windows of X11's. LOCALE=fr-FR and TIMEZONE=Europe/Paris make it a PC of elsewhere, DOWNLOADS=<a
# Windows path> puts that folder there. SCREEN=1280x1024 is the size Wine says the screen has: tuck_test needs it true. Run scripts/test-desktop-shell-windows.sh first: it makes userenv.dll.
# Wine lists windows in another order than they are in on the screen: Chromium then takes a popup for covered, and doesn't draw it.
set -euo pipefail
FROM="$(cd "${1:?usage: $0 <folder with yor.exe> [test] [output folder]}" && pwd)"; TEST="${2:-browser_test}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$FROM/yor.exe" ] && [ -f "$FROM/yor/YorShell.dll" ] || { echo "no Yor in $FROM" >&2; exit 2; }
[ -f "$REPO/desktop/tests/$TEST.mjs" ] || { echo "no test $TEST" >&2; exit 2; }
OUT="${3:-$(mktemp -d)}"; mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
[ -z "$(ls -A "$OUT")" ] || { echo "$OUT is not empty: the test starts from nothing" >&2; exit 2; }
echo "$OUT"
IMAGE=cra-wine-screen:2
podman image exists "$IMAGE" || podman build -t "$IMAGE" - <<'END'
FROM docker.io/library/archlinux:latest
RUN pacman -Syu --noconfirm wine nodejs python python-xlib xorg-server-xvfb xorg-xprop xdotool openbox scrot ttf-liberation ttf-dejavu && pacman -Scc --noconfirm
END
# french_test: Wine speaks what the computer does, and the image has English alone.
SPEAKS=()
if [ "$TEST" = french_test ]; then
  WORDS="$(mktemp -d)"; trap 'rm -rf "$WORDS"' EXIT
  localedef -i fr_FR -f UTF-8 "$WORDS/fr_FR.UTF-8"
  SPEAKS=(-v "$WORDS":/words:ro -e LOCPATH=/words -e LANG=fr_FR.UTF-8 -e LC_ALL=fr_FR.UTF-8)
fi
podman run --rm --init --network none --userns=keep-id --security-opt label=disable --shm-size=2g -v "$FROM":/yor:ro -v "$OUT":/result -v "$REPO":/src:ro "${SPEAKS[@]}" \
  -e HOME=/tmp/home -e WINEPREFIX=/tmp/home/wine -e WINEDEBUG="${WINEDEBUG:--all}" -e WINEDLLOVERRIDES="userenv=n,b;mscoree,mshtml=" -e TEST="$TEST" \
  -e LOCALE="${LOCALE:-}" -e TZ="${TIMEZONE:-UTC}" -e DOWNLOADS="${DOWNLOADS:-}" -e GPU="${GPU:-}" -e BARE="${BARE:-}" -e SCREEN="${SCREEN:-1240x800}" -e CHROME_FLAGS="${CHROME_FLAGS:---no-sandbox --disable-features=CalculateNativeWinOcclusion}" "$IMAGE" bash -euo pipefail -c '
  mkdir -p /tmp/home; Xvfb :7 -screen 0 "${SCREEN}x24" >/dev/null 2>&1 & export DISPLAY=:7; sleep 1; openbox >/dev/null 2>&1 &
  wineboot -i >/dev/null 2>&1; wineserver -w
  [ -z "$LOCALE" ] || for each in LocaleName:$LOCALE sShortDate:dd/MM/yyyy sDecimal:, sTimeFormat:HH:mm:ss; do wine reg add "HKCU\\Control Panel\\International" /v "${each%%:*}" /d "${each#*:}" /f >/dev/null; done
  [ -z "$DOWNLOADS" ] || wine reg add "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\User Shell Folders" /v "{374DE290-123F-4565-9164-39C4925E467B}" /t REG_EXPAND_SZ /d "$DOWNLOADS" /f >/dev/null
  wineserver -w
  cp -r /yor /tmp/Yor; cp /src/.build/desktop-windows/wine/userenv.dll /tmp/Yor/
  # The tests start it as they start the Linux one.
  printf "#!/bin/bash\nCRA_DATA_DIR=\"Z:\${CRA_DATA_DIR//\\//\\\\\\\\}\" exec wine /tmp/Yor/yor.exe \"\$@\"\n" > /tmp/yor-in-wine; chmod 755 /tmp/yor-in-wine
  timeout "${LIMIT:-170}" node "/src/desktop/tests/$TEST.mjs" /tmp/yor-in-wine /result 2> >(tee /result/log.txt >&2)'
! grep -a "Check failed" "$OUT/log.txt" || { echo "FAILED: a check of Chromium's"; exit 1; }
