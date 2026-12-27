#!/usr/bin/env python3
"""make_browsers.py <folder> linux|flatpak|snap|windows|store [<key>]: a made-up person's home folder with other browsers where
each keeps its data on that system (CraCore's DesktopBrowsers), for `shell_test places`. Prints their ids.

Arc's and Zen's are Tests/Fixtures', Arc's with what Windows' has beside the sidebar. A Chromium's is Tests/Fixtures/Chromium with a
bookmark, a typed address, a password and an extension of its own; Firefox has a bookmark, a visit and an open tab. `windows` has
the Microsoft Store's Arc and Dia, `store` Dia by its installer and the Store's Firefox. `key` is the bytes 0 to 31 as Windows
protects them for this person, in hex (`shell_test protect`)."""
import base64
import json
import os
import shutil
import sqlite3
import struct
import sys

HOME, LAYOUT = sys.argv[1:3]
FIXTURES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../Tests/Fixtures")
NOW = 13_400_000_000_000_000
WINDOWS = LAYOUT in ("windows", "store")
# "correct horse" as Chromium seals it on Windows with that key, and a longer text as on Linux with "peanuts" (make_home.py).
SEALED = bytes.fromhex("76313001010101010101010101010114ac97470de61c46bc3b156b7d8f404e5be5c464d0da62d0ab5cc1b40e" if WINDOWS else
                       "76313097d5d016e115c103d43f6a9aead3199a7d309df1bb0c1b76f5352b8028be73d54f28e6c05f6736cab1f8377e03a385e3")
LOCAL, ROAMING = f"{HOME}/AppData/Local", f"{HOME}/AppData/Roaming"
PLACES = {
    "linux": {"chrome": ".config/google-chrome", "edge": ".config/microsoft-edge", "firefox": ".config/mozilla/firefox", "zen": ".config/zen"},
    "flatpak": {"chrome": ".var/app/com.google.Chrome/config/google-chrome", "edge": ".var/app/com.microsoft.Edge/config/microsoft-edge",
                "firefox": ".var/app/org.mozilla.firefox/config/mozilla/firefox", "zen": ".var/app/app.zen_browser.zen/.zen"},
    "snap": {"chromium": "snap/chromium/common/chromium", "firefox": "snap/firefox/common/.mozilla/firefox"},
    "windows": {"arc": "AppData/Local/Packages/TheBrowserCompany.Arc_madeup0000000/LocalCache/Local/Arc",
                "dia": "AppData/Local/Packages/TheBrowserCompany.Dia_madeup0000000/LocalCache/Local/Dia/User Data",
                "chrome": "AppData/Local/Google/Chrome/User Data", "edge": "AppData/Local/Microsoft/Edge/User Data",
                "firefox": "AppData/Roaming/Mozilla/Firefox", "zen": "AppData/Roaming/zen"},
    "store": {"dia": "AppData/Local/Dia/User Data", "firefox": "AppData/Local/Packages/Mozilla.Firefox_madeup0000000/LocalCache/Roaming/Mozilla/Firefox"},
}[LAYOUT]
EXTENSION = "abcdefghijklmnopabcdefghijklmnop"


def database(path, *statements):
    db = sqlite3.connect(path)
    for sql, *rows in statements:
        db.executemany(sql, rows) if rows else db.execute(sql)
    db.commit()
    db.close()


def edit(path, change):
    data = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    change(data)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f)


def secrets(user_data, browser):
    """A password in the profile, and on Windows its key."""
    if WINDOWS:
        key = base64.b64encode(b"DPAPI" + bytes.fromhex(sys.argv[3])).decode()
        edit(f"{user_data}/Local State", lambda state: state.update(os_crypt={"encrypted_key": key}))
    database(f"{user_data}/Default/Login Data",
             ("CREATE TABLE logins (origin_url TEXT, action_url TEXT, username_element TEXT, username_value TEXT, password_element TEXT, password_value BLOB, "
              "signon_realm TEXT, date_created INTEGER, blacklisted_by_user INTEGER, scheme INTEGER)",),
             ("INSERT INTO logins VALUES (?,'','','ada','',?,?,?,0,0)", (f"https://{browser}.example/", SEALED, f"https://{browser}.example/", NOW)))


def chromium(user_data, browser):
    shutil.copytree(f"{FIXTURES}/Chromium", user_data)
    default = f"{user_data}/Default"
    edit(f"{user_data}/Local State", lambda state: state.update(profile={"info_cache": {"Default": {"name": "Ada"}}}))
    edit(f"{default}/Bookmarks", lambda all: all["roots"]["bookmark_bar"]["children"].insert(
        0, {"type": "url", "name": f"{browser} bookmark", "url": f"https://{browser}.example/bookmark"}))
    secrets(user_data, browser)
    database(f"{default}/History",
             ("CREATE TABLE urls (id INTEGER PRIMARY KEY, url TEXT, title TEXT, visit_count INTEGER, typed_count INTEGER, last_visit_time INTEGER, hidden INTEGER)",),
             ("INSERT INTO urls (url, title, visit_count, typed_count, last_visit_time, hidden) VALUES (?,?,9,5,?,0)", (f"https://typed-{browser}.example/", f"{browser} typed", NOW)))
    folder = f"{EXTENSION}/1.0_0"
    os.makedirs(f"{default}/Extensions/{folder}")
    edit(f"{default}/Extensions/{folder}/manifest.json", lambda m: m.update(name=f"{browser} extension", update_url="https://clients2.google.com/service/update2/crx"))
    one = {"location": 1, "from_webstore": True, "disable_reasons": [], "path": folder.replace("/", "\\") if WINDOWS else folder}
    edit(f"{default}/Secure Preferences", lambda prefs: prefs.update(extensions={"settings": {EXTENSION: one}}))


def arc(folder):
    shutil.copytree(f"{FIXTURES}/Arc", folder)
    os.remove(f"{folder}/company.thebrowser.Browser.plist")  # the Mac's
    # Its Boosts are beside its folder, not in it.
    shutil.move(f"{folder}/firestore", f"{os.path.dirname(folder)}/firestore")
    # Windows keeps its synced copy here (phibrowser-win, docs/browser-import-port.md, against Arc 1.132).
    edit(f"{folder}/StorableSidebar.json", lambda sidebar: sidebar.update(firebaseSyncState={"syncData": {"items": [], "spaceModels": []}}))
    secrets(f"{folder}/User Data", "arc")


def ini(root, path):
    """As Windows writes it: its own line ends, and the profiles in a folder."""
    with open(f"{root}/profiles.ini", "w", newline="\r\n" if WINDOWS else "\n") as f:
        f.write(f"[Install308046B0AF4A39CB]\nDefault={path}\nLocked=1\n\n[Profile0]\nName=default-release\nIsRelative=1\nPath={path}\nDefault=1\n")


def lz4(data):
    """One LZ4 block of literals alone."""
    left, extra = len(data) - 15, b""
    while left >= 255:
        extra, left = extra + b"\xff", left - 255
    return b"mozLz40\0" + struct.pack("<I", len(data)) + b"\xf0" + extra + bytes([left]) + data


def firefox(root):
    path = "Profiles/one.default-release" if WINDOWS else "one.default-release"
    os.makedirs(f"{root}/{path}/sessionstore-backups")
    ini(root, path)
    database(f"{root}/{path}/places.sqlite",
             ("CREATE TABLE moz_places (id INTEGER PRIMARY KEY, url TEXT, title TEXT, visit_count INTEGER, hidden INTEGER, typed INTEGER, last_visit_date INTEGER, frecency INTEGER)",),
             ("CREATE TABLE moz_bookmarks (id INTEGER PRIMARY KEY, type INTEGER, fk INTEGER, parent INTEGER, position INTEGER, title TEXT, guid TEXT, dateAdded INTEGER)",),
             ("CREATE TABLE moz_historyvisits (id INTEGER PRIMARY KEY, place_id INTEGER, visit_type INTEGER)",),
             ("INSERT INTO moz_places VALUES (1,'https://typed-firefox.example/','firefox typed',3,0,1,1750000000000000,100)",),
             ("INSERT INTO moz_bookmarks VALUES (?,?,?,?,?,?,?,?)", (1, 2, None, 0, 0, "", "root________", 0), (2, 2, None, 1, 0, "toolbar", "toolbar_____", 0),
              (3, 1, 1, 2, 0, "firefox bookmark", "aaaaaaaaaaaa", 1_700_000_000_000_000)),
             ("INSERT INTO moz_historyvisits VALUES (1,1,2)",))
    # The one Firefox writes while it is open.
    with open(f"{root}/{path}/sessionstore-backups/recovery.jsonlz4", "wb") as f:
        f.write(lz4(json.dumps({"windows": [{"tabs": [{"index": 1, "entries": [{"url": "https://open.example/", "title": "Open in Firefox"}]}]}]}).encode()))


def zen(root):
    path = "Profiles/abc.default-release" if WINDOWS else "abc.default-release"
    shutil.copytree(f"{FIXTURES}/Zen/abc.default-release", f"{root}/{path}")
    ini(root, path)


for browser, place in PLACES.items():
    folder = f"{HOME}/{place}"
    os.makedirs(os.path.dirname(folder), exist_ok=True)
    {"arc": arc, "firefox": firefox, "zen": zen}.get(browser, lambda f, b=browser: chromium(f, b))(folder)
print(" ".join(PLACES))
