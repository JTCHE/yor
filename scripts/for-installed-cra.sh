#!/bin/bash
# for-installed-cra.sh <folder> <version>: beside a release's files, the same ones under the names an installed Cra (Yor until
# 0.1.0-alpha.4) looks for, so that it updates itself to Yor (docs/yor-name.md). Before SHA256SUMS is made: that Cra wants its names in it.
# Every release needs them for as long as somebody may still have an alpha.
#   Cra-Setup-<version>.exe, Cra-<version>-x86_64.AppImage   Yor's own, which take Cra's place by themselves
#   cra-linux-x64.tar.zst   Yor's folder, called cra, with what that Cra checks (cra/version) and opens (cra-browser)
set -euo pipefail
FILES="$(cd "${1:?usage: $0 <folder> <version>}" && pwd)"; VERSION="${2:?usage: $0 <folder> <version>}"
cp --reflink=auto "$FILES/Yor-Setup-$VERSION.exe" "$FILES/Cra-Setup-$VERSION.exe"
cp --reflink=auto "$FILES/Yor-$VERSION-x86_64.AppImage" "$FILES/Cra-$VERSION-x86_64.AppImage"
WORK="$(mktemp -d "$FILES/.work.XXXXXX")"; trap 'rm -rf "$WORK"' EXIT
tar -C "$WORK" --zstd -xf "$FILES/yor-linux-x64.tar.zst"
mv "$WORK/yor" "$WORK/cra"
[ "$(cat "$WORK/cra/yor/version")" = "$VERSION" ] || { echo "yor-linux-x64.tar.zst isn't $VERSION" >&2; exit 1; }
mkdir "$WORK/cra/cra"; echo "$VERSION" > "$WORK/cra/cra/version"; touch "$WORK/cra/.cra-package"
cat > "$WORK/cra/cra-browser" <<'END'
#!/bin/sh
# What an updated Cra opens: it is Yor from here on. In the place Cra's install.sh gave it, Yor's own takes over, launcher and command
# included, and this folder goes; anywhere else yor-browser is beside this file.
here="$(dirname "$(readlink -f "$0")")"
if [ "$here" = "$(readlink -f "$HOME/.local/opt/cra")" ] && [ -f "$here/.cra-package" ]; then
  bash "$here/install.sh" >/dev/null 2>&1; [ ! -x "$HOME/.local/opt/yor/yor-browser" ] || here="$HOME/.local/opt/yor"
fi
exec "$here/yor-browser" "$@"
END
chmod 755 "$WORK/cra/cra-browser"
tar -C "$WORK" --zstd -cf "$FILES/cra-linux-x64.tar.zst" cra
