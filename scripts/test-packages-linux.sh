#!/bin/bash
# test-packages-linux.sh debian|ubuntu|fedora|arch|appimage [folder]: the package of scripts/package-linux-distros.sh in <folder> (default
# build/linux), installed by that distribution's own tools with nothing else, started on a virtual screen, and removed.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"; FROM="$(cd "${2:-$REPO/build/linux}" && pwd)"
case "${1:-}" in
  debian) image=debian:trixie-slim ;;
  ubuntu) image=ubuntu:24.04 ;;
  fedora|appimage) image=fedora:latest ;;
  arch) image=archlinux:latest ;;
  *) sed -n 2p "$0" >&2; exit 2 ;;
esac
podman run --rm --init --security-opt label=disable --shm-size=1g -v "$FROM":/from:ro -e KIND="$1" "docker.io/library/$image" bash -euo pipefail -c '
  quiet() { "$@" > /tmp/out 2>&1 || { tail -30 /tmp/out; echo "FAILED: $*"; exit 1; }; }
  program=/usr/bin/yor-browser
  case $KIND in
    debian|ubuntu) export DEBIAN_FRONTEND=noninteractive; quiet apt-get update; quiet apt-get install -y --no-install-recommends /from/yor-browser_*.deb ;;
    fedora) quiet dnf install -y --setopt=install_weak_deps=False /from/yor-browser-*.rpm ;;
    arch) quiet pacman -Sy --noconfirm; quiet pacman -U --noconfirm /from/yor-browser-*.pkg.tar.zst ;;
  esac
  if [ $KIND != appimage ]; then
    # Before the test adds anything of its own.
    ! ldd /opt/yor/yor-browser /opt/yor/yor/*.so | grep "not found" || { echo "FAILED: a library no dependency brings"; exit 1; }
    [ -f /usr/share/applications/yor.desktop ] && [ -f /usr/share/icons/hicolor/256x256/apps/yor.png ]
    echo "ok: installed, with every library"
  fi
  case $KIND in
    debian|ubuntu) quiet apt-get install -y --no-install-recommends xvfb curl procps ;;
    fedora) quiet dnf install -y xorg-x11-server-Xvfb curl procps-ng ;;
    # What any desktop has: an AppImage brings no system libraries.
    appimage) quiet dnf install -y xorg-x11-server-Xvfb curl procps-ng gtk3 nss alsa-lib mesa-libgbm cups-libs at-spi2-atk libXcomposite libXdamage libXrandr libxkbcommon
      program=$(ls /from/Yor-*.AppImage); export APPIMAGE_EXTRACT_AND_RUN=1 ;;
    arch) quiet pacman -S --noconfirm --needed xorg-server-xvfb curl ;;
  esac
  Xvfb :7 -screen 0 1240x800x24 > /dev/null 2>&1 & sleep 2; export DISPLAY=:7 CRA_DATA_DIR=/tmp/data
  # As root in a container Chromium has no sandbox to make.
  "$program" --no-sandbox --remote-debugging-port=9333 --user-data-dir=/tmp/profile > /tmp/log 2>&1 &
  for n in $(seq 60); do
    curl -s http://127.0.0.1:9333/json/list > /tmp/list 2>/dev/null || true
    ! grep -q "chrome://yor" /tmp/list || break
    [ $n != 60 ] || { tail -30 /tmp/log; cat /tmp/list; echo "FAILED: no interface"; exit 1; }
    sleep 1
  done
  ! grep -a "Check failed\|cannot open shared" /tmp/log
  echo "ok: starts, with its interface and its shell"
  pkill -TERM -f "^[^ ]*yor-browser .*remote-debugging-port" || true
  for n in $(seq 15); do pgrep -f remote-debugging-port > /dev/null || break; sleep 1; done
  [ -f /tmp/data/settings.json ] || { ls -R /tmp/data | head -20; tail -20 /tmp/log; echo "FAILED: the shell keeps nothing"; exit 1; }
  echo "ok: quits, its settings kept"
  case $KIND in
    debian|ubuntu) quiet apt-get remove -y yor-browser ;; fedora) quiet dnf remove -y yor-browser ;; arch) quiet pacman -R --noconfirm yor-browser ;;
  esac
  [ ! -e /opt/yor ] && [ ! -e /usr/bin/yor-browser ]
  echo "ok: '"$1"'"'
