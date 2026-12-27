#!/bin/bash
# package-linux-distros.sh <version> [folder]: Yor for Linux as each distribution has its programs, from the package of
# scripts/package-linux.sh (<folder>/yor, default build/linux): .deb (Debian, Ubuntu, Mint), .rpm (Fedora, openSUSE), .pkg.tar.zst
# (Arch) and an AppImage for the others. <version> is a semantic one: 0.1.0-alpha.1.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:?usage: $0 <version> [folder]}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-z]+\.[0-9]+)?$ ]] || { echo "$VERSION isn't like 0.1.0-alpha.1" >&2; exit 2; }
OUT="$(cd "${2:-$REPO/build/linux}" && pwd)"
[ -f "$OUT/yor/.yor-package" ] || { echo "run scripts/package-linux.sh first" >&2; exit 2; }
IMAGE=cra-packages:1
podman image exists "$IMAGE" || podman build -t "$IMAGE" - <<'END'
FROM docker.io/goreleaser/nfpm:latest AS nfpm
FROM docker.io/library/debian:trixie-slim
COPY --from=nfpm /usr/bin/nfpm /usr/bin/nfpm
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl desktop-file-utils file squashfs-tools zstd && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL --retry 6 --retry-all-errors --retry-delay 10 -o /runtime https://github.com/AppImage/type2-runtime/releases/download/continuous/runtime-x86_64
END

STAGE="$(mktemp -d "$OUT/stage.XXXXXX")"; trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/opt" "$STAGE/usr/share/applications" "$STAGE/usr/share/doc/yor-browser"
cp -a --reflink=auto "$OUT/yor" "$STAGE/opt/yor"
# Those are for the person's own folders (install.sh); a package has its places.
rm -rf "$STAGE/opt/yor/install.sh" "$STAGE/opt/yor/linux"
sed 's|@PROGRAM@|/opt/yor/yor-browser|' "$REPO/desktop/linux/yor.desktop" > "$STAGE/usr/share/applications/yor.desktop"
cp "$REPO/desktop/linux/packages/cra.desktop" "$STAGE/usr/share/applications/"
# With whose password a locked space opens.
install -Dm 644 "$REPO/desktop/linux/packages/com.yorbrowser.yor.policy" "$STAGE/usr/share/polkit-1/actions/com.yorbrowser.yor.policy"
for icon in "$OUT"/yor/linux/icons/*.png; do
  size="$(basename "$icon" .png)"; install -Dm 644 "$icon" "$STAGE/usr/share/icons/hicolor/${size}x$size/apps/yor.png"
done
cp "$REPO/LICENSE" "$STAGE/usr/share/doc/yor-browser/copyright"

rm -f "$OUT"/yor-browser[_-]* "$OUT"/Yor-*.AppImage
podman run --rm --init --network none --userns=keep-id --security-opt label=disable -v "$STAGE":/stage -v "$REPO/desktop/linux":/linux:ro -v "$REPO/desktop/linux/packages":/packages:ro \
  -v "$OUT":/out -e VERSION="$VERSION" -e MAINTAINER="Yor for Linux and Windows <noreply@github.com>" "$IMAGE" bash -euo pipefail -c '
  desktop-file-validate /stage/usr/share/applications/*.desktop
  for kind in deb rpm; do nfpm package --config /packages/nfpm.yaml --packager $kind --target /out/ & done
  # nfpm leaves "beta.1" out of the version pacman is told, and each would be the same one: written as pacman orders them, before 0.1.0.
  sed "s/^version_schema: semver/version_schema: none/" /packages/nfpm.yaml > /tmp/arch.yaml
  VERSION="${VERSION/-/}" nfpm package --config /tmp/arch.yaml --packager archlinux --target /out/ & wait
  # The AppImage: the folder, a launcher and an icon, behind the runtime that mounts it.
  dir=/tmp/Yor.AppDir; mkdir $dir; cp -r /stage/opt/yor $dir/yor; cp /stage/usr/share/icons/hicolor/256x256/apps/yor.png $dir/yor.png; ln -s yor.png $dir/.DirIcon
  sed "s|@PROGRAM@|AppRun|" /linux/yor.desktop > $dir/yor.desktop
  # An agent starts the AppImage itself as its helper, whose own place is only there while one runs.
  printf "#!/bin/sh\nhere=\"\$(dirname \"\$(readlink -f \"\$0\")\")\"\ncase \"\$1\" in --mcp|--cli) for each in \"\$here\"/*/*/yor-mcp; do exec \"\$each\" \"\$@\"; done ;; esac\nexec \"\$here/yor/yor-browser\" \"\$@\"\n" > $dir/AppRun; chmod 755 $dir/AppRun
  mksquashfs $dir /tmp/fs -root-owned -noappend -comp zstd -Xcompression-level 15 -quiet -no-progress
  cat /runtime /tmp/fs > "/out/Yor-$VERSION-x86_64.AppImage"; chmod 755 "/out/Yor-$VERSION-x86_64.AppImage"'
"$REPO/scripts/github-names.sh" "$OUT"
ls -lh "$OUT" | grep -E 'yor-browser|AppImage'
