#!/bin/bash
# build-desktop-windows.sh [folder]: Yor's `yor` folder for Windows, made on Linux: the shell (YorShell.dll) with the Swift
# libraries it needs, the interface and the block lists. Default: beside the browser of build-chromium-windows.sh.
# scripts/build-desktop-windows.ps1 does the same on a Windows PC.
#
# Swift's compiler for Linux makes Windows code too, given Windows' Swift libraries (swift.org's installer for Windows, unpacked
# here, nothing in it is run) and Microsoft's (build-chromium-windows.sh tools, toolchain). Needs scripts/desktop-ui.sh build.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
ROOT="${CHROMIUM_WIN_ROOT:-$HOME/chromium-cra-win}"
TO="${1:-$ROOT/src/out/Cra_win_x64}/yor"
SWIFT=6.4.4
KIT="$ROOT/swift/$SWIFT"
BASE=docker.io/library/swift:$SWIFT-jammy
IMAGE=cra-swift-win:$SWIFT
TOOLS="$ROOT/src/third_party/depot_tools/win_toolchain/vs_files.ciopfs"
"$REPO/scripts/fetch-sqlite.sh"
"$REPO/scripts/fetch-quickjs.sh"
[ -f "$REPO/desktop/ui/dist/index.html" ] || { echo "run scripts/desktop-ui.sh build first" >&2; exit 2; }
[ -z "$(find "$REPO"/desktop/ui/{src,index.html,vite.config.ts} -newer "$REPO/desktop/ui/dist/index.html" -print -quit)" ] || { echo "the interface changed since: run scripts/desktop-ui.sh build again" >&2; exit 2; }
[ -d "$TOOLS" ] || { echo "run scripts/build-chromium-windows.sh toolchain first" >&2; exit 2; }
podman image exists "$IMAGE" || podman build -t "$IMAGE" - <<END
FROM $BASE
RUN apt-get update && apt-get install -y fuse msitools cabextract && rm -rf /var/lib/apt/lists/*
END

if [ ! -d "$KIT" ]; then
  mkdir -p "$ROOT/swift"
  installer="$ROOT/swift/swift-$SWIFT.exe"
  if [ ! -f "$installer" ]; then
    curl -fL --retry 3 -C - -o "$installer.part" "https://download.swift.org/swift-$SWIFT-release/windows10/swift-$SWIFT-RELEASE/swift-$SWIFT-RELEASE-windows10.exe"
    mv "$installer.part" "$installer"
  fi
  rm -rf "$KIT.new"; mkdir "$KIT.new"
  podman run -i --rm --init --network none --userns=keep-id --security-opt label=disable -e HOME=/tmp -v "$installer":/swift.exe:ro -v "$KIT.new":/kit \
    "$IMAGE" python3 -I - <<'END'
import glob, hashlib, os, re, shutil, subprocess, sys
os.mkdir("/tmp/all"); os.mkdir("/tmp/in")
subprocess.run(["cabextract", "-q", "-d", "/tmp/all", "/swift.exe"], check=True)
wanted = {"windows.msi", "windows.cab", "sdk.windows.x64.cab", "sdk.windows.x86.cab", "sdk.windows.arm64.cab", "rtl.amd64.msi", "rtl.amd64.cab"}
for tag in re.findall("<Payload [^>]*>", open("/tmp/all/0", encoding="utf-8-sig").read()):
    it = dict(re.findall(r'(\w+)="([^"]*)"', tag))
    if it["FilePath"] in wanted:
        source = "/tmp/all/" + it["SourcePath"]
        if hashlib.sha512(open(source, "rb").read()).hexdigest().upper() != it["Hash"]:
            sys.exit(it["FilePath"] + ": wrong hash")
        os.rename(source, "/tmp/in/" + it["FilePath"]); wanted.remove(it["FilePath"])
if wanted:
    sys.exit(f"not in the installer: {wanted}")
for name in ("windows", "rtl.amd64"):
    subprocess.run(["msiextract", "-C", "/tmp/out-" + name, f"/tmp/in/{name}.msi"], check=True, stdout=subprocess.DEVNULL)
shutil.move(glob.glob("/tmp/out-windows/**/Windows.sdk", recursive=True)[0], "/kit/Windows.sdk")
os.mkdir("/kit/bin")
for dll in glob.glob("/tmp/out-rtl.amd64/**/*.dll", recursive=True):
    shutil.move(dll, "/kit/bin/")
END
  [ -f "$KIT.new/bin/swiftCore.dll" ] && mv "$KIT.new" "$KIT"
fi

mkdir -p "$TO" "$REPO/.build/desktop-windows"
podman run --rm --init --network none --userns=keep-id --security-opt label=disable --device /dev/fuse --cap-add SYS_ADMIN -e HOME=/tmp \
  -e CONFIG="${SHELL_CONFIG:-release}" -v "$REPO":/src -v "$KIT":/kit:ro -v "$TOOLS":/tools -v "$ROOT/src/build/ciopfs":/ciopfs:ro -v "$TO":/yor -w /src "$IMAGE" bash -euo pipefail -c '
  mkdir /tmp/ms; /ciopfs -o use_ino /tools /tmp/ms
  root=("/tmp/ms/"??????????); root="${root[0]}"
  vc="$(echo "$root"/vc/tools/msvc/14.*)"; kits="$root/windows kits/10"; version="$(ls "$kits/include")"
  out=/src/.build/desktop-windows; sdk=/kit/Windows.sdk
  optimise=(-O); [ "$CONFIG" = release ] || optimise=(-Onone -DDEBUG)
  swift=(swiftc -target x86_64-unknown-windows-msvc -sdk "$sdk" -resource-dir "$sdk/usr/lib/swift" -visualc-tools-root "$vc" -windows-sdk-root "$kits"
         -windows-sdk-version "$version" -libc MD -swift-version 5 -wmo -num-threads 8 -module-cache-path $out/cache "${optimise[@]}" -DCRA_DESKTOP
         -I $out -Xcc -fmodule-map-file=/src/vendor/sqlite/include/module.modulemap -Xcc -I/src/vendor/sqlite/include
         -Xcc -fmodule-map-file=/src/desktop/plugin-engine/include/module.modulemap -Xcc -I/src/desktop/plugin-engine/include
         -Xcc -fmodule-map-file=/src/desktop/signature/include/module.modulemap -Xcc -I/src/desktop/signature/include
         -Xcc -fmodule-map-file=/src/desktop/unlock/include/module.modulemap -Xcc -I/src/desktop/unlock/include)
  # As SwiftPM: a module of the library itself, not another DLL.
  # Its objects land in the folder it runs in.
  module() {
    local name="$1"; shift
    # Again only when a source or the kind of build changed; remove .build/desktop-windows for other flags.
    [ "$(cat $out/$name.made 2>/dev/null)" != "$CONFIG" ] || [ -n "$(find "${@/#//src/}" -newer $out/$name.made)" ] || return 0
    echo "$name"; rm -rf $out/$name; mkdir -p $out/$name; cd $out/$name; "${swift[@]}" -parse-as-library -static -module-name "$name" -emit-module -emit-module-path $out/$name.swiftmodule -c "${@/#//src/}"; cd /src
    echo "$CONFIG" > $out/$name.made
  }
  mkdir -p $out; rm -f $out/*.obj $out/*.dll
  c=(clang -target x86_64-unknown-windows-msvc -c -O2 -w -fms-runtime-lib=dll
     -isystem "$vc/include" -isystem "$kits/include/$version/ucrt" -isystem "$kits/include/$version/um" -isystem "$kits/include/$version/shared")
  "${c[@]}" -DSQLITE_OMIT_LOAD_EXTENSION -DSQLITE_THREADSAFE=1 -Ivendor/sqlite/include vendor/sqlite/sqlite3.c -o $out/SQLite3.obj
  "${c[@]}" -Ivendor/quickjs/include vendor/quickjs/quickjs-amalgam.c -o $out/QuickJS.obj
  "${c[@]}" -Ivendor/quickjs/include -Idesktop/plugin-engine/include desktop/plugin-engine/cra_plugin_engine.c -o $out/PluginEngine.obj
  "${c[@]}" -Idesktop/plugin-engine/include desktop/plugin-engine/cra_plugin_apart.c -o $out/PluginApart.obj
  "${c[@]}" -Idesktop/signature/include desktop/signature/cra_signature.c -o $out/Signature.obj
  "${c[@]}" -Idesktop/unlock/include desktop/unlock/cra_unlock.c -o $out/Unlock.obj
  module Compression Packages/CraCore/Sources/Compression/*.swift
  for each in SwiftUI AppKit CraEngine CryptoKit IOKit; do module $each desktop/stand-ins/$each/*.swift; done
  mapfile -t core < <(find Packages/CraCore/Sources/CraCore -name "*.swift" | sort)
  module CraCore "${core[@]}"
  # Package.swift has the list of the shared files; BundleDirectory is WindowsBundleDirectory.swift here.
  mapfile -t shared < <(python3 -I -c "import re; print(*re.findall(r\"\\\"([^\\\"]+)\\\"\", open(\"Package.swift\").read().split(\"let shared = [\")[1].split(\"]\")[0]), sep=chr(10))" | grep -v "Services/BundleDirectory" | sed "s|.*|Sources/Cra/&.swift|")
  echo CraShell
  "${swift[@]}" -parse-as-library -module-name CraShell -emit-library -use-ld=lld "${shared[@]}" desktop/shell/*.swift $out/*.obj $out/*/*.o -o $out/YorShell.dll \
    -L "$vc/lib/x64" -L "$kits/lib/$version/um/x64" -L "$kits/lib/$version/ucrt/x64"
  # The program agents start (docs/mcp.md), with the C runtime inside it.
  clang -target x86_64-unknown-windows-msvc -O2 -fuse-ld=lld -fms-runtime-lib=static "${c[@]:7}" desktop/mcp/yor_mcp.c -o /yor/yor-mcp.exe \
    -L "$vc/lib/x64" -L "$kits/lib/$version/um/x64" -L "$kits/lib/$version/ucrt/x64"
  # Every entry point of the C API, and only names Windows has or that come along.
  exported="$(llvm-objdump -p $out/YorShell.dll)"
  for name in $(grep -oE "cra_shell_[a-z_]+\(" desktop/include/cra_shell.h | tr -d "(" | sort -u); do
    grep -qE " $name\$" <<< "$exported" || { echo "YorShell.dll has no $name" >&2; exit 1; }
  done
  rm -f /yor/*.dll; cp $out/YorShell.dll /yor/
  queue=(/yor/YorShell.dll)
  while [ ${#queue[@]} -gt 0 ]; do
    file="${queue[0]}"; queue=("${queue[@]:1}")
    for dll in $(llvm-objdump -p "$file" | sed -n "s/.*DLL Name: //p"); do
      [ ! -e "/yor/$dll" ] || continue
      from="$(find /kit/bin -iname "$dll")"
      if [ -n "$from" ]; then cp "$from" /yor/; queue+=("/yor/$(basename "$from")"); else echo "$dll"; fi
    done
  done | sort -fu | tr "\n" " " | sed "s/^/of Windows: /"; echo'
rm -rf "$TO/ui" "$TO/blocklist" "$TO/live-folder-plugins" "$TO/l10n"
cp -r "$REPO/desktop/ui/dist" "$TO/ui"
"$REPO/scripts/fetch-bergamot.sh" "$TO/ui/translator"
cp "$REPO/resources/translation/models.json" "$TO/ui/translator/"
mkdir -p "$TO/blocklist/chromium"
cp "$REPO"/resources/blocklist/{adaway.txt,anudeep.txt,NOTICE.txt,page-recovery.js,procedural.js,scriptlet-host-gate.js,scriptlets.js} "$TO/blocklist/"
cp "$REPO/resources/blocklist/chromium/adshield.js" "$TO/blocklist/chromium/"
mkdir -p "$TO/live-folder-plugins"; cp -r "$REPO"/resources/live-folder-plugins/{azure-devops,documents,github,gitlab,jira,rss} "$TO/live-folder-plugins/"
# Its text in other languages.
cp -r "$REPO/resources/l10n" "$TO/l10n"
du -sh "$TO"
