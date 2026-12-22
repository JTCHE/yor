# The end of installer_test.py: alpha 4's own installer, then Yor's over it (desktop/windows/takeover.nsh). OLD and LINKS: its setup, and
# old_cra.nsi's program.
OLD, LINKS = sys.argv[4:6]
old_home, old_folder = local / "Programs/Cra", rf"C:\users\{user.name}\AppData\Local\Programs\Cra"
OLD_UNINSTALL = r"Software\Microsoft\Windows\CurrentVersion\Uninstall\Cra"
APPROVED = r"Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run"
menu, pins = start.parent, user / "AppData/Roaming/Microsoft/Internet Explorer/Quick Launch/User Pinned/TaskBar"


def wide(path):
    """A shortcut's texts: Windows writes some in one byte a letter and some in two."""
    data = path.read_bytes() if path.is_file() else b""
    return "\n".join([data.decode("latin-1"), data.decode("utf-16-le", "ignore"), data[1:].decode("utf-16-le", "ignore")])


def had_cra():
    """One who has used alpha 4: at login, off in Task Manager, the default browser, with a site as an app."""
    wine("cmd", "/c", rf"rmdir C:\users\{user.name}\AppData\Local\Yor")
    shutil.rmtree(local / "Yor", ignore_errors=True)
    check("alpha 4 installs", wine(OLD, "/S", "/DESKTOP=1") == 0 and (old_home / "chrome.exe").is_file())
    cookies = local / "Cra/Chromium/Default/Cookies"
    cookies.parent.mkdir(parents=True, exist_ok=True)
    cookies.write_text("cookies")
    (local / "Cra/sidebar.json").write_text("tabs")
    (local / "Cra/Chromium/Last Browser").write_bytes((old_folder + r"\chrome.exe").encode("utf-16-le"))
    wine(LINKS, old_folder)
    reg(RUN, "Cra", f'"{old_folder}\\chrome.exe"')
    wine("reg", "add", "HKCU\\" + APPROVED, "/v", "Cra", "/t", "REG_BINARY", "/d", "030000000000000000000000", "/f")
    reg(r"Software\Cra\PreferenceMACs\Default", "homepage", "ABCDEF")
    reg(r"Software\Microsoft\Windows\CurrentVersion\Uninstall\0123abc", "UninstallString", f'"{old_folder}\\chrome.exe" --uninstall-app-id=abc')
    reg(r"Software\Classes\Cra.0123abc\shell\open\command", "", rf'"C:\users\{user.name}\AppData\Local\Cra\Chromium\Default\Web Applications\Chat.exe" "%1"')


def taken_over():
    now = registry()
    check("  the program is Yor's, and Cra's is gone", (home / "yor.exe").is_file() and not old_home.exists() and OLD_UNINSTALL.lower() not in now and not missing())
    check("  the data is there, once", (local / "Yor/Chromium/Default/Cookies").read_text() == "cookies" and (local / "Yor/sidebar.json").read_text() == "tabs" and not (local / "Cra").exists())
    check("  and says where it was", "Cra became Yor" in (local / "Yor/moved-from-cra.txt").read_text())
    check("  what Chromium checks it against too", now.get(r"software\yor\preferencemacs\default", {}).get("homepage") == "ABCDEF")
    opens = now.get(r"software\classes\crahtm\shell\open\command", {}).get("", "")
    check("  still the default browser of one who chose Cra", opens == rf'"{exe}" --single-argument %1' and "Cra" not in now.get(r"software\registeredapplications", {}))
    check("  its shortcuts are Yor's", start.is_file() and desktop.is_file() and not (menu / "Cra.lnk").exists() and not (user / "Desktop/Cra.lnk").exists() and (user / "Desktop/Other.lnk").is_file())
    chat, pin = wide(menu / "Chromium Apps/Chat.lnk"), wide(pins / "Cra.lnk")
    check("  a site installed as an app opens in it, with its icon", folder + r"\yor_proxy.exe" in chat and "--app-id=abc" in chat and r"Local\Yor\Chromium\Default\Web Applications\chat.ico" in chat and old_folder not in chat)
    check("  the pinned one opens it", exe in pin and old_folder not in pin)
    check("  the site's place in Settings > Apps", now[r"software\microsoft\windows\currentversion\uninstall\0123abc"]["UninstallString"] == f'"{exe}" --uninstall-app-id=abc')
    check("  and the files it opens", r"Local\Yor\Chromium" in now[r"software\classes\cra.0123abc\shell\open\command"][""] and (local / "Yor/Chromium/Last Browser").read_bytes().decode("utf-16-le") == exe)
    check("  at login, off as it was", now[RUN.lower()].get("Yor") == f'"{exe}"' and "Cra" not in now[RUN.lower()] and now[APPROVED.lower()].get("Yor", "").startswith("hex:03"))


def removed():
    wine(str(home / "uninstall.exe"), "/S", f"_?={folder}")
    shutil.rmtree(home, ignore_errors=True)


print("-- a person runs Yor's installer")
had_cra()
running = subprocess.Popen(["wine", str(old_home / "chrome.exe"), "/k"], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(3)
refused = subprocess.run(["wine", TWO, "/S"], stderr=subprocess.DEVNULL).returncode
check("not while Cra is open", refused == 3 and running.poll() is None and (local / "Cra/sidebar.json").exists() and not home.exists())
running.communicate(b"exit\r\n", timeout=20)
subprocess.run(["wineserver", "-w"])
check("installs", wine(TWO, "/S") == 0)
taken_over()
check("again, nothing changes", wine(TWO, "/S") == 0)
taken_over()
removed()
now = registry()
check("removed, nothing of either is left", not [k for k in now if "crahtm" in k or "crapdf" in k or "yorhtm" in k] and not desktop.exists() and (local / "Yor/sidebar.json").exists())

print("-- Cra updates itself to it")
had_cra()
running = subprocess.Popen(["wine", str(old_home / "chrome.exe"), "/k"], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(3)
listed = subprocess.run(["winedbg", "--command", "info proc"], capture_output=True, text=True).stdout
[pid] = {int(p, 16) for p in re.findall(r"([0-9a-f]{8})\s+\d+\s+\S*\s*'chrome\.exe'", listed)}
update = subprocess.Popen(["wine", TWO, "/S", f"/WAIT={pid}", "/OPEN=1", f"/D={old_folder}"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(4)
check("waits for Cra", update.poll() is None and not home.exists())
running.communicate(b"exit\r\n", timeout=20)
check("then goes in", update.wait(timeout=120) == 0)
for _ in range(20):
    if opened := bool(open_ones()):
        break
    time.sleep(0.5)
check("and opens Yor", opened)
subprocess.run(["wine", "taskkill", "/f", "/im", "yor.exe"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
subprocess.run(["wineserver", "-w"])
taken_over()
removed()

print("-- with data of Yor's own already there, and cut short before")
had_cra()
(local / "Yor/Chromium").mkdir(parents=True)
(local / "Yor/sidebar.json").write_text("newer")
shutil.rmtree(home, ignore_errors=True)
check("installs", wine(TWO, "/S") == 0 and not old_home.exists())
check("neither data is touched", (local / "Yor/sidebar.json").read_text() == "newer" and (local / "Cra/sidebar.json").read_text() == "tabs")
removed()
