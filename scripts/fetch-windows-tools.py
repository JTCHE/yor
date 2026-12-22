#!/usr/bin/env python3
"""fetch-windows-tools.py <folder> --accept-license: Microsoft's tools for compiling Chromium for Windows, straight from
Microsoft, as the archive Chromium's win_toolchain/package_from_installed.py makes on a Windows PC (docs/windows-engine.md).

Runs in the container of build-chromium-windows.sh (its `tools` step). <folder> gets downloads/ (kept, so a second run
resumes) and <hash>.zip. The files are Microsoft's: by --accept-license the person says they accept the terms of Visual Studio
(https://go.microsoft.com/fwlink/?LinkId=2327616). The archive stays on this computer: never in the repository, never shared."""
import argparse
import concurrent.futures
import glob
import hashlib
import io
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree
import zipfile

CHANNEL = "https://aka.ms/vs/18/stable/channel"
# The toolset Visual Studio 2026 came with: what Chromium's VC145 is. Newer ones may want a newer clang.
TOOLSET = "14.50.18.0"
SDK = "10.0.28000"
VC = ["ATL.Headers", "ATL.Source", "ATL.X64", "ATL.X86", "CRT.Headers", "CRT.Redist.X64", "CRT.Redist.X86", "CRT.Source",
      "CRT.x64.Desktop", "CRT.x86.Desktop", "CRT.x64.Store", "CRT.x86.Store", "MFC.Headers", "MFC.X64", "MFC.X86",
      "Tools.HostX64.TargetX64", "Tools.HostX64.TargetX86"]
# The SDK's installers for other uses than compiling a desktop program.
SKIPPED = re.compile(r"arm64|Intellisense|Certification Kit|Extension SDK|Application Verifier|Orca|MsiVal|Remote|EULA|WinAppDeploy|"
                     r"UAPSDKAddOn|Kits Configuration|MSI Development|Managed Apps", re.I)
DEBUGGERS = ("X64 Debuggers And Tools-x64_en-us.msi", "X86 Debuggers And Tools-x86_en-us.msi")


def get(url, to, algorithm=None, digest=None):
    """The file, downloaded once, with the hash its catalogue gives."""
    def right():
        with open(to, "rb") as f:
            return digest is None or hashlib.file_digest(f, algorithm).hexdigest().lower() == digest.lower()
    if to.exists() and right():
        return to
    to.parent.mkdir(parents=True, exist_ok=True)
    part = to.with_name(to.name + ".part")
    for left in (2, 1, 0):
        try:
            with urllib.request.urlopen(url, timeout=60) as f, open(part, "wb") as out:
                shutil.copyfileobj(f, out)
            break
        except OSError:
            if not left:
                raise
    part.replace(to)
    if not right():
        to.unlink()
        sys.exit(f"{to.name}: not the file Microsoft's catalogue names")
    return to


def payload(folder, p):
    return get(p["url"], folder / p["sha256"][:12].lower() / p["fileName"].replace("\\", "/").split("/")[-1], "sha256", p["sha256"])


def find(root, *parts):
    """A path below `root` whatever the case of its names."""
    for part in parts:
        named = [each for each in root.iterdir() if re.fullmatch(part, each.name, re.I)] if root.is_dir() else []
        if len(named) != 1:
            sys.exit(f"{root}: {len(named)} of {part}")
        root = named[0]
    return root


def debuggers(setup, folder):
    """The two debugger installers, which Visual Studio's catalogue leaves out: from the SDK's own setup, which has their hashes
    and where they are."""
    with tempfile.TemporaryDirectory() as temp:
        subprocess.run(["cabextract", "-q", "-d", temp, setup], check=True)
        manifest = pathlib.Path(temp, "0").read_text(encoding="utf-8-sig")
        root = None
        for each in pathlib.Path(temp).iterdir():
            text = each.read_bytes()
            for coding in ("utf-8", "utf-16-le"):
                if found := re.search("<DownloadRoot>(.*?)</DownloadRoot>", text.decode(coding, "ignore")):
                    root = found[1].replace("&amp;", "&")
    if not root:
        sys.exit("the SDK's setup doesn't say where its files are")
    try:
        with urllib.request.urlopen(root.replace("http:", "https:"), timeout=60) as f:
            root = f.url
    except urllib.error.HTTPError as e:
        root = e.url   # a folder, which has no page of its own
    root = root.rstrip("/") + "/"
    if not urllib.parse.urlparse(root).hostname.endswith(".microsoft.com"):
        sys.exit(f"the SDK's files aren't at Microsoft: {root}")
    known = {}
    for tag in re.findall("<Payload [^>]*>", manifest):
        it = xml.etree.ElementTree.fromstring(tag if tag.endswith("/>") else tag[:-1] + "/>").attrib
        known[it["FilePath"].split("\\")[-1]] = it
    out = []
    for name in DEBUGGERS:
        it = known[name]
        out.append(get(root + urllib.parse.quote(it["FilePath"].replace("\\", "/")), folder / name, "sha1", it["Hash"]))
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=pathlib.Path)
    parser.add_argument("--depot-tools", type=pathlib.Path, required=True)
    parser.add_argument("--accept-license", action="store_true")
    args = parser.parse_args()
    if not args.accept_license:
        sys.exit(__doc__)
    folder = args.folder.resolve()
    downloads = folder / "downloads"
    with urllib.request.urlopen(CHANNEL, timeout=60) as f:
        channel = json.load(f)
    manifest = next(i for i in channel["channelItems"] if i["type"] == "Manifest")["payloads"][0]
    with urllib.request.urlopen(manifest["url"], timeout=120) as f:
        packages = json.load(f)["packages"]
    by_id = {}
    for p in packages:
        if p.get("language", "en-US") in ("en-US", "neutral"):
            by_id.setdefault(p["id"].lower(), p)
    print("Visual Studio", channel["info"]["productDisplayVersion"], "toolset", TOOLSET, flush=True)

    vsix, missing = [], []
    for name in [f"Microsoft.VC.{TOOLSET}.{n}.base" for n in VC] + ["Microsoft.VisualCpp.DIA.SDK"]:
        p = by_id.get(name.lower())
        if p:
            vsix += p["payloads"]
        else:
            missing.append(name)
    if missing:
        sys.exit(f"not in Microsoft's catalogue: {missing}")
    sdk = by_id[f"win11sdk_{SDK}"]["payloads"]
    msis = [p for p in sdk if p["fileName"].endswith(".msi") and not SKIPPED.search(p["fileName"])]
    setup = next(p for p in sdk if p["fileName"] == "winsdksetup.exe")
    cabs = {p["fileName"].replace("\\", "/").split("/")[-1].encode(): p for p in sdk if p["fileName"].endswith(".cab")}

    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        def fetch(all_of_them):
            return list(pool.map(lambda p: payload(downloads, p), all_of_them))
        print(f"{sum(p['size'] for p in vsix) >> 20} MB of Visual Studio", flush=True)
        vsix = fetch(vsix)
        msis = fetch(msis)
        needed = {}
        for msi in msis:
            data = msi.read_bytes()
            needed[msi] = [p for name, p in cabs.items() if name in data]
        used = {p["sha256"]: p for each in needed.values() for p in each}
        print(f"{sum(p['size'] for p in used.values()) >> 20} MB of the SDK", flush=True)
        fetch(used.values())
        debug = debuggers(payload(downloads, setup), downloads / "debuggers")

    with tempfile.TemporaryDirectory(dir=folder) as temp:
        temp = pathlib.Path(temp)
        vs, kit, tree = temp / "vs", temp / "kit", temp / "tree"
        for each in vsix:
            with zipfile.ZipFile(each) as z:
                for name in z.namelist():
                    if name.startswith("Contents/") and not name.endswith("/"):
                        to = vs / urllib.parse.unquote(name[len("Contents/"):])
                        if vs not in to.resolve().parents:
                            sys.exit(f"{each.name}: {name}")
                        to.parent.mkdir(parents=True, exist_ok=True)
                        to.write_bytes(z.read(name))
        print("unpacking the SDK", flush=True)

        def unpack(msi):
            # The installer finds its cabinets beside it.
            with tempfile.TemporaryDirectory(dir=temp) as at:
                shutil.copy(msi, at)
                for p in needed.get(msi, []):
                    os.symlink(payload(downloads, p), pathlib.Path(at, p["fileName"].replace("\\", "/").split("/")[-1]))
                out = temp / "msi" / str(msis.index(msi) if msi in msis else msi.stem)
                out.mkdir(parents=True)
                subprocess.run(["msiextract", "-C", out, pathlib.Path(at, msi.name)], check=True, stdout=subprocess.DEVNULL)
                return out
        with concurrent.futures.ThreadPoolExecutor(4) as pool:
            unpacked = list(pool.map(unpack, msis + debug))
        for out in unpacked:
            for file in out.rglob("*"):
                parts = file.relative_to(out).parts
                lower = [x.lower() for x in parts]
                if file.is_file() and "windows kits" in lower:
                    to = kit.joinpath(*parts[lower.index("windows kits") + 2:])
                    to.parent.mkdir(parents=True, exist_ok=True)
                    file.replace(to)

        # What package_from_installed.py's BuildFileList takes, and where it puts it.
        files = {}

        def take(source, to, skip=lambda path: False):
            for file in sorted(source.rglob("*")):
                path = "/".join([to, *file.relative_to(source).parts]) if to else "/".join(file.relative_to(source).parts)
                if file.is_file() and not skip(path.lower()):
                    files.setdefault(path.lower(), (path, file))

        tools = find(vs, "VC", "Tools", "MSVC", r"14\..*")
        redist = find(vs, "VC", "Redist", "MSVC", r"14\..*")
        tools_at = f"VC/Tools/MSVC/{tools.name}"

        def unwanted(path):
            return "arm/" in path or "arm64/" in path or "samples/" in path or path.endswith((".msi", ".msm", "vctip.exe"))
        take(find(vs, "DIA SDK"), "DIA SDK", unwanted)
        take(tools, tools_at, unwanted)
        take(redist, f"VC/Redist/MSVC/{redist.name}", unwanted)
        for cpu, places in (("x86", ("sys32", "Windows Kits/10/bin/x86")),
                            ("x64", ("sys64", "VC/bin/amd64_x86", "VC/bin/amd64", "Windows Kits/10/bin/x64"))):
            for place in places:
                take(find(redist, cpu, r"Microsoft\.VC\d+\.CRT"), place)
        for part in sorted(kit.iterdir()):
            versioned = part.name.lower() in ("include", "lib", "source", "bin")
            if part.name.lower() not in ("references", "windows performance toolkit", "testing", "app certification kit", "extension sdks"):
                take(part, f"Windows Kits/10/{part.name}", lambda p: unwanted(p) or versioned and f"{SDK}.0" not in p)
        for cpu, places in (("x86", ("Windows Kits/10/bin/x86", "sys32")),
                            ("x64", ("VC/bin/amd64_x86", "VC/bin/amd64", "Windows Kits/10/bin/x64", "sys64"))):
            ucrt = [p for p in kit.rglob("*") if p.is_dir() and "/".join(p.parts[-3:]).lower() == f"ucrt/dlls/{cpu}"]
            if not ucrt:
                sys.exit(f"no ucrt for {cpu}")
            for place in places:
                take(ucrt[0], place)

        # SetEnv's files, from Chromium's own code, which writes them with Windows' separators.
        sys.path[:0] = [str(args.depot_tools / "win_toolchain")]
        import get_toolchain_if_necessary
        import package_from_installed as package
        package._vs_version, package._win_version, package._vc_tools = "2026", f"{SDK}.0", tools_at
        environment = temp / "environment"
        (environment / "Windows Kits/10/bin").mkdir(parents=True)
        package.open = lambda name, *a, **k: io.open(name.replace("\\", "/"), *a, **k)
        package.GenerateSetEnvCmd(str(environment))
        (environment / "VS_VERSION").write_text("2026\n")
        take(environment, "")

        wanted = ["DIA SDK/bin/amd64/msdia140.dll", "DIA SDK/include/dia2.h", "DIA SDK/lib/amd64/diaguids.lib", f"{tools_at}/include/vector", f"{tools_at}/lib/x64/libcmt.lib",
                  f"{tools_at}/atlmfc/include/atlbase.h", f"{tools_at}/atlmfc/include/afxres.h", f"{tools_at}/atlmfc/lib/x64/atls.lib", f"{tools_at}/bin/HostX64/x64/undname.exe",
                  f"Windows Kits/10/Include/{SDK}.0/um/windows.h", f"Windows Kits/10/Include/{SDK}.0/um/winres.h", f"Windows Kits/10/Include/{SDK}.0/ucrt/stdio.h",
                  f"Windows Kits/10/Include/{SDK}.0/winrt/windows.foundation.h", f"Windows Kits/10/Lib/{SDK}.0/um/x64/kernel32.lib",
                  f"Windows Kits/10/Lib/{SDK}.0/um/x86/user32.lib", f"Windows Kits/10/Lib/{SDK}.0/ucrt/x64/libucrt.lib",
                  "Windows Kits/10/Debuggers/x64/dbghelp.dll", "Windows Kits/10/Debuggers/x86/dbghelp.dll",
                  "Windows Kits/10/Redist/D3D/x64/d3dcompiler_47.dll", f"Windows Kits/10/UnionMetadata/{SDK}.0/Windows.winmd",
                  "sys64/vcruntime140_1.dll", "sys32/msvcp140.dll"]
        if gone := [w for w in wanted if w.lower() not in files]:
            sys.exit("missing:\n  " + "\n  ".join(gone))

        # Its name: the hash Chromium checks it by, of the unpacked files.
        for path, file in files.values():
            to = tree / "vs_files" / path.lower()
            to.parent.mkdir(parents=True, exist_ok=True)
            os.link(file, to)
        os.chdir(tree)
        name = get_toolchain_if_necessary.CalculateHash("vs_files", None)[:10]
        print(f"{len(files)} files, {sum(f.stat().st_size for _, f in files.values()) >> 20} MB; writing {name}.zip", flush=True)
        with zipfile.ZipFile(temp / "out.zip", "w", zipfile.ZIP_DEFLATED, compresslevel=1) as z:
            for path, file in sorted(files.values()):
                z.write(file, path)
        for old in glob.glob(str(folder / "*.zip")):
            if os.path.basename(old) != f"{name}.zip":
                sys.exit(f"{old} is there already: move it first")
        os.replace(temp / "out.zip", folder / f"{name}.zip")


if __name__ == "__main__":
    main()
