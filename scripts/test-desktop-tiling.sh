#!/bin/bash
# test-desktop-tiling.sh <package> [folder] [sway|hyprland|i3...]: Yor's small windows on real desktops that lay windows out
# themselves (desktop/tests/tiling_test.mjs), each in a container with no screen. The package: scripts/package-linux.sh's <folder>/yor.
# The folder (default: a new one) keeps the logs and pictures. Hyprland draws with the computer's graphics card only.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "${1:-}/.yor-package" ] || { sed -n '2,4s/^# //p' "$0" >&2; exit 2; }
PACKAGE="$(cd "$1" && pwd)"; OUT="${2:-$(mktemp -d)}"; shift; [ $# = 0 ] || shift
[ $# -gt 0 ] || set -- sway hyprland i3
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"; echo "$OUT"
IMAGE=yor-tiling-desktops:1
# Without their file capabilities, which a container has none of to give: they would not start.
podman image inspect "$IMAGE" >/dev/null 2>&1 || podman build -t "$IMAGE" - <<'IMAGE_FILE'
FROM docker.io/library/archlinux:latest
RUN pacman -Syu --noconfirm --needed sway hyprland i3-wm i3status labwc foot grim jq nodejs dbus nss gtk3 alsa-lib libxkbcommon ttf-dejavu imagemagick \
    xorg-server-xvfb egl-wayland egl-gbm mesa nvidia-utils && pacman -Scc --noconfirm
RUN for each in sway Hyprland labwc; do cp "/usr/bin/$each" /tmp/copy && mv /tmp/copy "/usr/bin/$each"; done
IMAGE_FILE

one() {
  local wm="$1" to="$OUT/$1" card=()
  mkdir "$to"
  if [ "$wm" = hyprland ]; then for each in /dev/dri /dev/nvidia0 /dev/nvidiactl /dev/nvidia-modeset /dev/nvidia-uvm; do [ ! -e "$each" ] || card+=(--device "$each"); done; fi
  podman run --rm --init --network none --userns=keep-id --security-opt label=disable --shm-size=1g "${card[@]}" \
    -v "$REPO/desktop/tests":/t:ro -v "$PACKAGE":/yor:ro -v "$to":/result -e WM="$wm" -e CRA_PANELS=1 -e HOME=/tmp/home -e CHROME_FLAGS=--no-sandbox "$IMAGE" bash -euo pipefail -c '
    mkdir -p "$HOME/.config/hypr" /tmp/run; chmod 700 /tmp/run
    export XDG_RUNTIME_DIR=/tmp/run WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 XDG_CURRENT_DESKTOP="$WM"
    # The first socket of that name, once it is there.
    socket() { for i in $(seq 100); do for each in $1; do [ ! -S "$each" ] || { echo "$each"; return; }; done; sleep .1; done; echo "no $1" >&2; return 1; }
    case "$WM" in
      sway)
        printf "xwayland disable\noutput HEADLESS-1 mode --custom 1600x900 position 0 0\nbar {\n position top\n}\n" > /tmp/config
        WLR_RENDERER=pixman sway -c /tmp/config > /result/desktop.log 2>&1 &
        SWAYSOCK="$(socket "/tmp/run/sway-ipc.*")"; WAYLAND_DISPLAY="$(basename "$(socket "/tmp/run/wayland-?")")"; export SWAYSOCK WAYLAND_DISPLAY;;
      hyprland)
        # In a window of another desktop, as it has no way to go without a screen.
        printf "hl.monitor({output=\"\",mode=\"preferred\",position=\"0x0\",scale=\"1\"})\nhl.config({animations={enabled=false},ecosystem={no_update_news=true,no_donation_nag=true},misc={disable_xdg_env_checks=true,disable_watchdog_warning=true}})\n" > "$HOME/.config/hypr/hyprland.lua"
        labwc > /result/around.log 2>&1 &
        around="$(basename "$(socket /tmp/run/wayland-0)")"
        WAYLAND_DISPLAY="$around" Hyprland > /result/desktop.log 2>&1 &
        WAYLAND_DISPLAY="$(basename "$(socket /tmp/run/wayland-1)")"; answers="$(socket "/tmp/run/hypr/*/.socket.sock")"
        HYPRLAND_INSTANCE_SIGNATURE="$(basename "$(dirname "$answers")")"; export WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE;;
      i3)
        Xvfb :7 -screen 0 1600x900x24 -extension GLX > /dev/null 2>&1 &
        socket /tmp/.X11-unix/X7 > /dev/null; export DISPLAY=:7
        printf "font pango:DejaVu Sans 9\nbar {\n position top\n}\n" > /tmp/config
        i3 -c /tmp/config > /result/desktop.log 2>&1 &
        I3SOCK="$(socket "/tmp/run/i3/ipc-socket.*")"; export I3SOCK;;
    esac
    [ "$WM" = i3 ] || foot > /dev/null 2>&1 &
    sleep 1
    timeout 100 dbus-run-session -- node /t/tiling_test.mjs /yor/yor-browser /result' > "$to/log.txt" 2>&1
}
pids=(); for wm in "$@"; do one "$wm" & pids+=($!); done
failed=0; for wm in "$@"; do wait "${pids[0]}" && echo "$wm: ok" || { failed=1; echo "$wm: FAILED"; grep -a "^ok:\|FAILED" "$OUT/$wm/log.txt" | tail -3 | cut -c1-900; }; pids=("${pids[@]:1}"); done
exit $failed
