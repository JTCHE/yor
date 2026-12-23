#!/usr/bin/env python3
"""installer_test.py <setup of version 1> <setup of version 2> <press.exe>: Yor's installer on a new Wine prefix (scripts/test-desktop-installer-windows.sh)."""
import base64
import hashlib
import importlib.util
import os
import pathlib
import re
import shutil
import subprocess
import sys
import time

spec = importlib.util.spec_from_file_location("registration", pathlib.Path(__file__).resolve().parents[1] / "windows/registration.py")
registration = importlib.util.module_from_spec(spec)
sys.dont_write_bytecode = True
spec.loader.exec_module(registration)

PREFIX = pathlib.Path(os.environ["WINEPREFIX"])
ONE, TWO, PRESS = sys.argv[1:4]
UNINSTALL = r"Software\Microsoft\Windows\CurrentVersion\Uninstall\Yor"
RUN = r"Software\Microsoft\Windows\CurrentVersion\Run"
failed = 0


def check(what, fine):
    global failed
    print(("ok: " if fine else "FAILED: ") + what, flush=True)
    failed += not fine


def wine(*args):
    out = subprocess.run(["wine", *args], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode
    subprocess.run(["wineserver", "-w"])
    return out


def registry():
    """HKCU, as {key: {value name: text or number}}, in lower case keys."""
    out, key = {}, None
    text = re.sub(r"\\\n\s*", "", (PREFIX / "user.reg").read_text(errors="replace"))
    for line in text.splitlines():
        if m := re.match(r"\[(.+?)\](?: \d+)?$", line):
            key = out.setdefault(m[1].replace("\\\\", "\\").lower(), {})
        elif key is not None and (m := re.match(r'(@|"(?:[^"\\]|\\.)*")=(.*)$', line)):
            name = "" if m[1] == "@" else m[1][1:-1].replace('\\"', '"').replace("\\\\", "\\")
            data = m[2]
            if data.startswith("dword:"):
                key[name] = int(data[6:], 16)
            elif t := re.match(r'(?:str\(\d\):)?"(.*)"$', data):
                key[name] = t[1].replace('\\"', '"').replace("\\\\", "\\")
            else:
                key[name] = data
    return out


def reg(key, value, data):
    args = ["/ve"] if value == "" else ["/v", value]
    wine("reg", "add", "HKCU\\" + key, *args, "/d", data, "/f")


user = next(p for p in (PREFIX / "drive_c/users").iterdir() if p.name != "Public")
local = user / "AppData/Local"
home = local / "Programs/Yor"
start = user / "AppData/Roaming/Microsoft/Windows/Start Menu/Programs/Yor.lnk"
desktop = user / "Desktop/Yor.lnk"
folder = rf"C:\users\{user.name}\AppData\Local\Programs\Yor"
exe = folder + r"\yor.exe"
sid = re.search(r"\[Software\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\\\\ProfileList\\\\(S-1-5-21-[\d-]+)\]", (PREFIX / "system.reg").read_text(errors="replace"))[1]
suffix = "." + base64.b32encode(hashlib.md5(sid.encode()).digest()).decode().rstrip("=")
names = registration.names()


def expected():
    return [(k.lower(), v, d.replace("$INSTDIR", folder).replace("$Suffix", suffix) if isinstance(d, str) else d) for k, v, d in registration.entries(names)]


def missing():
    now = registry()
    return [(k, v, d, now.get(k, {}).get(v)) for k, v, d in expected() if str(now.get(k, {}).get(v)).lower() != str(d).lower()]


before = registry()
data = local / "Yor/Chromium/Default/History"
data.parent.mkdir(parents=True)
data.write_text("the person's")
for ext in (".htm",):
    reg(rf"Software\Classes\{ext}\OpenWithProgids", "OtherHTM", "")
reg(r"Software\RegisteredApplications", "Other", r"Software\Other")

# A new install while another program, as Windows' antivirus does, has the new files' folder: for a while, then for good.
def held():
    folder = home.parent / "Yor.yor-new"
    folder.mkdir(parents=True, exist_ok=True)
    holder = subprocess.Popen(["wine", "cmd", "/k"], cwd=folder, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(2)
    return holder


def again():
    subprocess.run(["wineserver", "-w"])
    wine(str(home / "uninstall.exe"), "/S", f"_?={folder}")
    for each in ("Yor", "Yor.yor-new"):
        shutil.rmtree(home.parent / each, ignore_errors=True)


holder = held()
setup = subprocess.Popen(["wine", ONE, "/S"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(3)
check("waits while another program has its new folder", setup.poll() is None and not (home / "yor.exe").exists())
holder.communicate(b"exit\r\n", timeout=20)
check("then installs by itself", setup.wait() == 0 and (home / "yor.exe").is_file() and (home / ".yor-package").is_file())
again()
holder = held()
check("installs all the same when it never lets go", subprocess.run(["wine", ONE, "/S"], stderr=subprocess.DEVNULL).returncode == 0
      and all((home / f).is_file() for f in ("yor.exe", "chrome.dll", "yor/YorShell.dll", "yor/ui/index.html", ".yor-package", "uninstall.exe")))
holder.communicate(b"exit\r\n", timeout=20)
again()

# A new install.
check("installs", wine(ONE, "/S") == 0)
check("the program, its mark, its uninstaller and the licences", all((home / f).is_file() for f in
      ("yor.exe", "chrome.dll", "yor/YorShell.dll", "yor/ui/index.html", "locales/old one.pak", ".yor-package", "uninstall.exe", "LICENSE.txt")) and any((home / "licenses").iterdir()))
check("nothing left beside it", sorted(p.name for p in home.parent.iterdir() if p.name.startswith("Yor")) == ["Yor"])
wrong = missing()
check("every name Chromium looks up", not wrong)
for each in wrong[:5]:
    print("  ", each)
entry = registry().get(UNINSTALL.lower(), {})
check("in Settings > Apps", entry.get("DisplayName") == "Yor" and entry.get("DisplayVersion") == "1.0.0-beta.1" and entry.get("Publisher") == "The Yor Authors"
      and entry.get("UninstallString") == f'"{folder}\\uninstall.exe"' and entry.get("EstimatedSize", 0) > 0)
link = start.read_bytes() if start.is_file() else b""
# Its AppUserModelID isn't there: Wine's shortcuts have no properties (propertystore_SetValue is a stub).
check("in the Start menu", folder.encode("utf-16le") in link and "yor.exe".encode("utf-16le") in link)
check("not on the desktop unasked", not desktop.exists())

# While Yor is open.
running = subprocess.Popen(["wine", str(home / "yor.exe"), "/k"], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(3)
refused = subprocess.run(["wine", TWO, "/S"], stderr=subprocess.DEVNULL).returncode
check("an open Yor isn't updated under the person", refused == 3 and (home / "locales/old one.pak").exists() and not (home / "locales/new.pak").exists())
refused = subprocess.run(["wine", str(home / "uninstall.exe"), "/S", f"_?={folder}"], stderr=subprocess.DEVNULL).returncode
check("nor removed", refused == 3 and (home / "yor.exe").exists() and not missing())
check("nor closed", running.poll() is None)
running.communicate(b"exit\r\n", timeout=20)
subprocess.run(["wineserver", "-w"])

# An update.
check("updates", wine(TWO, "/S", "/DESKTOP=1") == 0)
check("the new version alone", (home / "locales/new.pak").exists() and not (home / "locales/old one.pak").exists()
      and sorted(p.name for p in home.parent.iterdir() if p.name.startswith("Yor")) == ["Yor"])
check("its number", registry()[UNINSTALL.lower()].get("DisplayVersion") == "1.0.1" and not missing())
check("on the desktop when asked", desktop.is_file())
wine(TWO, "/S")
check("and still at the next update", desktop.is_file())
wine(TWO, "/S", "/DESKTOP=0")
check("gone when no longer wanted", not desktop.exists())
wine(TWO, "/S", "/DESKTOP=1")
check("the person's data is as it was", data.read_text() == "the person's")

# As Yor updates itself (desktop/shell/Updates.swift): started while it is open, in its place once it has ended, then opened.
def open_ones():
    """The process of each Yor that is open."""
    listed = subprocess.run(["winedbg", "--command", "info proc"], capture_output=True, text=True).stdout
    return {int(p, 16) for p in re.findall(r"([0-9a-f]{8})\s+\d+\s+\S*\s*'yor\.exe'", listed)}


def by_itself(setup, closes=True):
    """How it ended, and whether Yor was opened after."""
    running = subprocess.Popen(["wine", str(home / "yor.exe"), "/k"], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(3)
    [pid] = open_ones()
    update = subprocess.Popen(["wine", setup, "/S", f"/WAIT={pid if closes else 0}", "/OPEN=1", f"/D={folder}"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(4)
    waits = update.poll() is None and open_ones() == {pid} and (home / "locales/new.pak").exists()
    if closes:
        running.communicate(b"exit\r\n", timeout=20)
    ended = update.wait(timeout=90)
    if not closes:
        running.communicate(b"exit\r\n", timeout=20)
    for _ in range(20):
        if opened := bool(open_ones() - {pid}):
            break
        time.sleep(0.5)
    # The Yor it opened stays open.
    subprocess.run(["wine", "taskkill", "/f", "/im", "yor.exe"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.run(["wineserver", "-w"])
    found = waits, ended, opened
    print("   waited, exit code, opened:", *found)
    return found


check("an update of Yor's own waits for it, goes in, and opens it", by_itself(ONE) == (True, 0, True) and (home / "locales/old one.pak").exists() and not (home / "locales/new.pak").exists())
check("with the desktop's shortcut as it was", desktop.is_file())
wine(TWO, "/S")
check("one that can't leaves the old version, and opens it", by_itself(ONE, closes=False) == (True, 3, True) and (home / "locales/new.pak").exists())
check("the version is in its folder", (home / "yor/version").read_text().strip() == "1.0.1")

# Never over something else.
other = PREFIX / "drive_c/other"
other.mkdir()
(other / "mine.txt").write_text("mine")
check("not over another folder", wine(TWO, "/S", r"/D=C:\other") == 2 and [p.name for p in other.iterdir()] == ["mine.txt"])

# Removed, after it was the default browser and opened at login.
command = f'"{exe}" --single-argument %1'
reg(r"Software\Classes\http\shell\open\command", "", command)
reg(r"Software\Classes\https\shell\open\command", "", r'"C:\other\browser.exe" %1')
reg(r"Software\Classes\.html", "", "YorHTM")
reg(r"Software\Classes\.xht", "", "OtherHTM")
reg(r"Software\Clients\StartMenuInternet", "", "Yor")
reg(rf"Software\Classes\YorHTM{suffix}\shell\open\command", "", command)
reg(rf"Software\Clients\StartMenuInternet\Yor{suffix}\shell\open\command", "", r'"C:\other\yor.exe"')
reg(RUN, "Yor", f'"{exe}"')
reg(RUN, "Other", r'"C:\other\browser.exe"')
check("removes", wine(str(home / "uninstall.exe"), "/S") == 0)
for _ in range(20):
    if not home.exists():
        break
    time.sleep(0.5)
subprocess.run(["wineserver", "-w"])
check("the program and its shortcuts", not home.exists() and not start.exists() and not desktop.exists())
check("and leaves the person's data", data.read_text() == "the person's")
now = registry()
left = sorted({k for k, v, _ in expected() if v in now.get(k, {})} | {k for k in now if "yorhtm" in k or "yorpdf" in k})
check("nothing of it in the registry", not left and UNINSTALL.lower() not in now and r"software\classes\.webp" not in now)
for each in left:
    print("  ", each)
check("another Yor's names stay", rf"software\clients\startmenuinternet\yor{suffix}\shell\open\command".lower() in now)
check("no longer the default", r"software\classes\http\shell\open\command" not in now and now.get(r"software\classes\.html", {}).get("") is None
      and now.get(r"software\clients\startmenuinternet", {}).get("") is None)
check("nor at login", now[RUN.lower()] == {"Other": r'"C:\other\browser.exe"'})
check("others' names stay", r"software\classes\https\shell\open\command" in now and now[r"software\classes\.xht"][""] == "OtherHTM"
      and "OtherHTM" in now[r"software\classes\.htm\openwithprogids"] and now[r"software\registeredapplications"] == {"Other": r"Software\Other"})

# "Also delete my Yor data": only ever the person's own tick in the uninstaller's window.
folder_of_data = local / "Yor"
neighbour = local / "Yor Notes/mine.txt"
neighbour.parent.mkdir()
neighbour.write_text("mine")
elsewhere = PREFIX / "drive_c/elsewhere"


def fill():
    data.parent.mkdir(parents=True, exist_ok=True)
    data.write_text("the person's")
    deep = folder_of_data / "/".join(["a folder with a long name"] * 12)
    deep.mkdir(parents=True, exist_ok=True)
    (deep / "file").write_text("deep")
    (folder_of_data / "read only").write_text("x")
    (folder_of_data / "read only").chmod(0o444)


def uninstall(tick, used=False):
    """What its last page said, once Yor was installed and removed by hand. `used`: a program has the data's folder."""
    check("installed again", wine(ONE, "/S") == 0)
    said = PREFIX / "drive_c/said.txt"
    said.unlink(missing_ok=True)
    user_of_it = subprocess.Popen(["wine", "cmd", "/k"], cwd=folder_of_data, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL) if used else None
    time.sleep(2 if used else 0)
    window = subprocess.Popen(["wine", str(home / "uninstall.exe")], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(3)
    subprocess.run(["scrot", "-o", f"/shots/uninstaller-{tick}.png"])
    pressed = subprocess.run(["wine", PRESS, f"/TICK={tick}", r"/SAID=C:\said.txt"], stderr=subprocess.DEVNULL).returncode
    if user_of_it:
        user_of_it.communicate(b"exit\r\n", timeout=20)
    if pressed:
        check(f"the uninstaller's window is pressed ({pressed})", False)
        subprocess.run(["wineserver", "-k"])
    window.wait(timeout=60)
    subprocess.run(["wineserver", "-w"])
    return said.read_text("utf-16-le") if said.exists() else ""


def left_over():
    return [p.name for p in local.iterdir() if p.name.endswith(".tmp")]


fill()
said = uninstall(0)
check("the box unticked, the data stays, and it is said", "still in" in said and data.read_text() == "the person's" and not home.exists())
wine(ONE, "/S")
wine(str(home / "uninstall.exe"), "/S", f"_?={folder}")
check("silent, it stays", data.read_text() == "the person's")
again()
said = uninstall(1, used=True)
check("ticked while a program uses it, all of it stays, and it is said", "was not deleted" in said and data.exists() and (folder_of_data / "read only").exists() and not left_over())
elsewhere.mkdir()
(elsewhere / "theirs.txt").write_text("theirs")
for kind, name in (("/J", "junction"), ("/D", "link")):
    wine("cmd", "/c", rf"mklink {kind} C:\users\{user.name}\AppData\Local\Yor\{name} C:\elsewhere")
said = uninstall(1)
check("ticked, the data goes, and it is said", said == "Your data is deleted too." and not folder_of_data.exists() and not home.exists() and not left_over())
check("but not what a link in it leads to", (elsewhere / "theirs.txt").read_text() == "theirs")
check("nor its neighbour", neighbour.read_text() == "mine")
wine("cmd", "/c", rf"mklink /J C:\users\{user.name}\AppData\Local\Yor C:\elsewhere")
said = uninstall(1)
check("a data folder that is a link is left alone", "is a link" in said and (elsewhere / "theirs.txt").exists() and wine("cmd", "/c", rf"dir C:\users\{user.name}\AppData\Local\Yor\theirs.txt") == 0)
if len(sys.argv) > 4:
    exec(compile((pathlib.Path(__file__).parent / "takeover_checks.py").read_text(), "takeover_checks.py", "exec"))
sys.exit(1 if failed else 0)
