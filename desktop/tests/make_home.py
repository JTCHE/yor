#!/usr/bin/env python3
"""make_home.py <folder> [port]: a made-up person's home folder with other browsers in it, for the import tests.

Chrome with the profile of Tests/Fixtures/Chromium, and its passwords, cookies, history and icons, encrypted as Chrome does on
Linux: with the keyring's secret "a secret in the keyring" (v11), with "peanuts" (v10), and one row with a lost secret. Firefox
with a session and history. Zen's fixture. The keyring itself is CRA_IMPORT_KEYRING's, or a real one the caller fills.
With a port, the history and the sign-ins are for signed.example there.
"""
import os
import shutil
import sqlite3
import struct
import sys
import zlib

HOME = sys.argv[1]
PORT = f":{sys.argv[2]}" if len(sys.argv) > 2 else ""
FIXTURES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../Tests/Fixtures")
NOW = 13_400_000_000_000_000  # Chromium's time: a day of August 2025.
LATER = 13_900_000_000_000_000


def png(colour):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    rows = b"".join(b"\0" + bytes(colour) * 32 for _ in range(32))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 32, 32, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")


def database(path, *statements):
    db = sqlite3.connect(path)
    for sql, *rows in statements:
        db.executemany(sql, rows) if rows else db.execute(sql)
    db.commit()
    db.close()


chrome = f"{HOME}/.config/google-chrome"
os.makedirs(f"{HOME}/.config")
shutil.copytree(f"{FIXTURES}/Chromium", chrome)
with open(f"{chrome}/Local State", "w") as f:
    f.write('{"profile": {"info_cache": {"Default": {"name": "Ada"}}}}')
default = f"{chrome}/Default"
site = f"http://signed.example{PORT}"
database(f"{default}/Login Data",
         ("CREATE TABLE logins (origin_url TEXT, action_url TEXT, username_element TEXT, username_value TEXT, password_element TEXT, password_value BLOB, "
          "signon_realm TEXT, date_created INTEGER, blacklisted_by_user INTEGER, scheme INTEGER)",),
         ("INSERT INTO logins VALUES (?,?,?,?,?,?,?,?,?,?)",
          (f"{site}/login", "", "user", "ada", "pass", bytes.fromhex("7631318431b2fc99b7718cedd6862639fd308a"), f"{site}/", NOW, 0, 0),
          ("https://old.example/", "", "", "ada@old.example", "", bytes.fromhex("76313097d5d016e115c103d43f6a9aead3199a7d309df1bb0c1b76f5352b8028be73d54f28e6c05f6736cab1f8377e03a385e3"), "https://old.example/Admin", NOW, 0, 1),
          ("https://lost.example/", "", "", "ada", "", bytes.fromhex("763131db55a0581d3338f51330dbe4679684f4"), "https://lost.example/", NOW, 0, 0),
          ("https://never.example/", "", "", "", "", b"", "https://never.example/", NOW, 1, 0)))
database(f"{default}/Cookies",
         ("CREATE TABLE meta (key TEXT, value TEXT)",), ("INSERT INTO meta VALUES (?,?)", ("version", "24")),
         ("CREATE TABLE cookies (host_key TEXT, name TEXT, value TEXT, encrypted_value BLOB, path TEXT, expires_utc INTEGER, creation_utc INTEGER, "
          "last_access_utc INTEGER, is_secure INTEGER, is_httponly INTEGER, samesite INTEGER, top_frame_site_key TEXT)",),
         ("INSERT INTO cookies VALUES (?,?,?,?,?,?,?,?,?,?,?,?)",
          (".signed.example", "session", "", bytes.fromhex("763131b5e02a038ba3be69d86404b7e22f25d4f188f369a41c5840af57a4f98fd29e8c8c603117958abb2f5ea9eea978ce7371"), "/", LATER, NOW, NOW, 0, 1, 1, ""),
          ("only.signed.example", "host", "", bytes.fromhex("7631305873ad6d053dc7c43d7ad6f2115243bb3fcbdd1171b4e67f1d1c01151bfc7a5961776951be7355319e2c8427ba15a6eb"), "/", 0, NOW, NOW, 0, 0, -1, ""),
          (".signed.example", "gone", "past", b"", "/", 1, 1, 1, 0, 0, -1, ""),
          (".signed.example", "elsewhere", "partitioned", b"", "/", LATER, NOW, NOW, 0, 0, -1, "https://other.example")))
database(f"{default}/History",
         ("CREATE TABLE urls (id INTEGER PRIMARY KEY, url TEXT, title TEXT, visit_count INTEGER, typed_count INTEGER, last_visit_time INTEGER, hidden INTEGER)",),
         ("INSERT INTO urls (url, title, visit_count, typed_count, last_visit_time, hidden) VALUES (?,?,?,?,?,?)",
          ("https://typed.example/", "Typed Often", 40, 12, NOW, 0),
          ("https://visited.example/one", "Quagga breeding", 1, 0, NOW - 1, 0),
          ("https://hidden.example/", "Hidden", 1, 0, NOW, 1)))
database(f"{default}/Favicons",
         ("CREATE TABLE icon_mapping (page_url TEXT, icon_id INTEGER)",), ("CREATE TABLE favicon_bitmaps (icon_id INTEGER, width INTEGER, image_data BLOB)",),
         ("INSERT INTO icon_mapping VALUES (?,?)", ("https://example.com/docs", 1)),
         ("INSERT INTO favicon_bitmaps VALUES (?,?,?)", (1, 16, b"small"), (1, 32, png((200, 30, 60)))))

firefox = f"{HOME}/.mozilla/firefox"
os.makedirs(f"{firefox}/one.default-release")
with open(f"{firefox}/profiles.ini", "w") as f:
    f.write("[Profile0]\nName=default-release\nIsRelative=1\nPath=one.default-release\nDefault=1\n")
database(f"{firefox}/one.default-release/places.sqlite",
         ("CREATE TABLE moz_places (id INTEGER PRIMARY KEY, url TEXT, title TEXT, visit_count INTEGER, hidden INTEGER, typed INTEGER, last_visit_date INTEGER, frecency INTEGER)",),
         ("CREATE TABLE moz_bookmarks (id INTEGER PRIMARY KEY, type INTEGER, fk INTEGER, parent INTEGER, position INTEGER, title TEXT, guid TEXT, dateAdded INTEGER)",),
         ("CREATE TABLE moz_historyvisits (id INTEGER PRIMARY KEY, place_id INTEGER, visit_type INTEGER)",),
         ("INSERT INTO moz_places VALUES (?,?,?,?,?,?,?,?)", (1, "https://fox.example/", "Fox", 3, 0, 1, 1_750_000_000_000_000, 100)),
         ("INSERT INTO moz_bookmarks VALUES (?,?,?,?,?,?,?,?)", (1, 2, None, 0, 0, "", "root________", 0), (2, 2, None, 1, 0, "toolbar", "toolbar_____", 0),
          (3, 1, 1, 2, 0, "Fox's den", "aaaaaaaaaaaa", 1_700_000_000_000_000)),
         ("INSERT INTO moz_historyvisits VALUES (?,?,?)", (1, 1, 2)))
session = b'{"windows":[{"tabs":[{"index":1,"entries":[{"url":"https://open.example/","title":"Open in Firefox"}]},{"index":1,"entries":[{"url":"about:newtab"}]}]}]}'
# One LZ4 block of literals alone.
length, extra = len(session) - 15, b""
while length >= 255:
    extra, length = extra + b"\xff", length - 255
with open(f"{firefox}/one.default-release/sessionstore.jsonlz4", "wb") as f:
    f.write(b"mozLz40\0" + struct.pack("<I", len(session)) + b"\xf0" + extra + bytes([length]) + session)

shutil.copytree(f"{FIXTURES}/Zen", f"{HOME}/.zen")
# Two of its Essentials' icons as Firefox keeps them: an SVG, whose width is 65535, beside a smaller PNG, and an ICO. The SVG would
# load a picture and run a script if it could.
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 8 8" onload="fetch('http://tracker.example{PORT}/script')">
<rect width="8" height="8" fill="#00c800"/><image width="1" height="1" href="http://tracker.example{PORT}/picture"/></svg>'''.encode()
blue = png((0, 0, 200))
ico = struct.pack("<HHHBBBBHHII", 0, 1, 1, 32, 32, 0, 0, 1, 24, len(blue), 22) + blue
database(f"{HOME}/.zen/abc.default-release/favicons.sqlite",
         ("CREATE TABLE moz_icons (id INTEGER PRIMARY KEY, icon_url TEXT, fixed_icon_url_hash INTEGER, width INTEGER, root INTEGER, color INTEGER, expire_ms INTEGER, data BLOB)",),
         ("CREATE TABLE moz_pages_w_icons (id INTEGER PRIMARY KEY, page_url TEXT, page_url_hash INTEGER)",),
         ("CREATE TABLE moz_icons_to_pages (page_id INTEGER, icon_id INTEGER, expire_ms INTEGER, PRIMARY KEY (page_id, icon_id)) WITHOUT ROWID",),
         ("INSERT INTO moz_icons VALUES (?,?,?,?,?,?,?,?)", (1, "https://mail.example.com/i.png", 1, 32, 0, None, 0, png((200, 0, 0))),
          (2, "https://mail.example.com/i.svg", 2, 65535, 0, None, 0, svg), (3, "https://build.example.com/favicon.ico", 3, 32, 1, None, 0, ico)),
         ("INSERT INTO moz_pages_w_icons VALUES (?,?,?)", (1, "https://mail.example.com/", 1), (2, "https://build.example.com/", 2)),
         ("INSERT INTO moz_icons_to_pages VALUES (?,?,?)", (1, 1, 0), (1, 2, 0), (2, 3, 0)))
