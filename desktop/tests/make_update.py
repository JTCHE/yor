#!/usr/bin/env python3
"""make_update.py <folder> [setup of the new version]: releases to update to, as GitHub has them (list_server.py), signed with a key made here for this run:
updates-good, and updates-unsigned, -forged, -old and -damaged that must be refused. Beside them, an installed folder and an AppImage.
The setup is Windows' (scripts/made-up-setups-windows.sh)."""
import hashlib
import json
import os
import pathlib
import shutil
import subprocess
import sys

at = pathlib.Path(sys.argv[1])
at.mkdir()
OLD, NEW = "0.1.0-alpha.2", "0.1.0-alpha.3"


def run(*command):
    return subprocess.run(command, check=True, capture_output=True).stdout


def program(path, version):
    path.write_text(f"#!/bin/sh\necho {version} > '{at}/opened.new'; mv '{at}/opened.new' '{at}/opened'\n")
    path.chmod(0o755)


def package(folder, version):
    (folder / "yor").mkdir(parents=True)
    (folder / ".yor-package").touch()
    (folder / "yor/version").write_text(version + "\n")
    program(folder / "yor-browser", version)


SCRIPT = pathlib.Path(__file__).resolve().parents[2] / "scripts/update-key.sh"


def key(name):
    """As the person who publishes makes theirs; what it prints is UpdateKey.swift's line."""
    line = run(SCRIPT, "make", at / name).decode().splitlines()[-1].strip()
    (at / f"{name}.swift").write_text(line + "\n")
    return line.split('"')[1]


def sign(folder, name):
    """As the release workflow."""
    subprocess.run([SCRIPT, "sign", folder], check=True, capture_output=True, env={**os.environ, "UPDATE_KEY_FILE": str(at / f"{name}.swift"), "DESKTOP_UPDATE_KEY": (at / name).read_text()})


(at / "key.pub").write_text(key("key"))
key("other")
package(at / "installed", OLD)
program(at / "Yor of mine.AppImage", OLD)

good = at / "updates-good"
good.mkdir()
package(at / "new/yor", NEW)
run("tar", "-C", at / "new", "--zstd", "-cf", good / "yor-linux-x64.tar.zst", "yor")
program(good / f"Yor-{NEW}-x86_64.AppImage", NEW)
(good / f"yor-browser_{NEW}_amd64.deb").write_text("a package of the new version\n")
# pkexec: closed the first time, then the password is given. What it was asked to run is kept.
asks = at / "asks"
asks.write_text(f"""#!/bin/sh
[ -e '{at}/closed' ] || {{ touch '{at}/closed'; exit 126; }}
echo "$2 $(cat "$3") $4" > '{at}/asked-root'
""")
asks.chmod(0o755)
if len(sys.argv) > 2:
    shutil.copy(sys.argv[2], good / f"Yor-Setup-{NEW}.exe")
listed = [{"tag_name": f"desktop-v{NEW}", "draft": False, "prerelease": True, "body": "An alpha.\n\n- **What** is new\n"}]
(good / "releases").write_text(json.dumps(listed))


def sums(folder, named=NEW):
    files = sorted(p for p in folder.iterdir() if p.name.endswith((".zst", ".AppImage", ".exe", ".deb")))
    (folder / "SHA256SUMS").write_text("".join(f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.name.replace(NEW, named)}\n" for p in files))


sums(good)
sign(good, "key")
for kind in ["unsigned", "forged", "old", "damaged"]:
    shutil.copytree(good, at / f"updates-{kind}")
(at / "updates-unsigned/SHA256SUMS.sig").unlink()
sign(at / "updates-forged", "other")
sums(at / "updates-old", OLD)
sign(at / "updates-old", "key")
for each in (at / "updates-damaged").iterdir():
    if each.name.endswith((".zst", ".exe")):
        with open(each, "ab") as file:
            file.write(b"x")
