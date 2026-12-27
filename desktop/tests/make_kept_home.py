#!/usr/bin/env python3
"""make_kept_home.py <folder> linux | windows <key> <password>: a made-up person's home folder whose Chrome keeps some of its
passwords and cookies to itself (v20), for `shell_test kept`.

One password and one cookie open as they do on that system: Linux's with "peanuts" (v10), Windows' with the browser's key, the
bytes 0 to 31 (v10, made with Node's aes-256-gcm). `key` and `password` are that key and "older horse" as Windows protects them
for this person, in hex (`shell_test protect`)."""
import base64
import json
import os
import sqlite3
import sys

HOME, SYSTEM = sys.argv[1:3]
NOW, LATER = 13_400_000_000_000_000, 13_900_000_000_000_000
BOUND = b"v20" + bytes(60)

logins = [("https://kept.example/", "ada", BOUND, 0), ("https://never.example/", "", BOUND, 1)]
cookies = [(".kept.example", "session", BOUND, LATER, ""), (".kept.example", "gone", BOUND, 1, ""), (".kept.example", "elsewhere", BOUND, LATER, "https://other.example")]
if SYSTEM == "windows":
    user_data = f"{HOME}/AppData/Local/Google/Chrome/User Data"
    logins += [("https://open.example/", "ada", bytes.fromhex("76313001010101010101010101010114ac97470de61c46bc3b156b7d8f404e5be5c464d0da62d0ab5cc1b40e"), 0),
               ("https://older.example/", "ada", bytes.fromhex(sys.argv[4]), 0)]
    cookies.append((".open.example", "session", bytes.fromhex("763130020202020202020202020202b31794ee25f1792d174c7b0ae55cba7a28ae94a0f8b38d08fada9ed2552d98efb996ac672dbd796a37d2c2875b9e257b1c33"), LATER, ""))
    crypt = {"encrypted_key": base64.b64encode(b"DPAPI" + bytes.fromhex(sys.argv[3])).decode(), "app_bound_encrypted_key": base64.b64encode(b"APPB" + bytes(40)).decode()}
else:
    user_data = f"{HOME}/.config/google-chrome"
    logins.append(("https://open.example/", "ada", bytes.fromhex("76313097d5d016e115c103d43f6a9aead3199a7d309df1bb0c1b76f5352b8028be73d54f28e6c05f6736cab1f8377e03a385e3"), 0))
    cookies.append(("only.signed.example", "session", bytes.fromhex("7631305873ad6d053dc7c43d7ad6f2115243bb3fcbdd1171b4e67f1d1c01151bfc7a5961776951be7355319e2c8427ba15a6eb"), LATER, ""))
    crypt = {}

default = f"{user_data}/Default"
os.makedirs(f"{default}/Network")
with open(f"{user_data}/Local State", "w") as f:
    json.dump({"os_crypt": crypt, "profile": {"info_cache": {"Default": {"name": "Ada"}}}}, f)
with open(f"{default}/Bookmarks", "w") as f:
    json.dump({"roots": {"bookmark_bar": {"type": "folder", "name": "Bookmarks bar", "children": [{"type": "url", "name": "Docs", "url": "https://example.com/docs"}]}}}, f)
db = sqlite3.connect(f"{default}/Login Data")
db.execute("CREATE TABLE logins (origin_url TEXT, action_url TEXT, username_element TEXT, username_value TEXT, password_element TEXT, password_value BLOB, "
           "signon_realm TEXT, date_created INTEGER, blacklisted_by_user INTEGER, scheme INTEGER)")
db.executemany("INSERT INTO logins VALUES (?,'','',?,'',?,?,?,?,0)", [(url, name, secret, url, NOW, never) for url, name, secret, never in logins])
db.commit()
db.close()
db = sqlite3.connect(f"{default}/Network/Cookies")
db.execute("CREATE TABLE meta (key TEXT, value TEXT)")
db.execute("INSERT INTO meta VALUES ('version', '24')")
db.execute("CREATE TABLE cookies (host_key TEXT, name TEXT, value TEXT, encrypted_value BLOB, path TEXT, expires_utc INTEGER, creation_utc INTEGER, "
           "last_access_utc INTEGER, is_secure INTEGER, is_httponly INTEGER, samesite INTEGER, top_frame_site_key TEXT)")
db.executemany("INSERT INTO cookies VALUES (?,?,'',?,'/',?,?,?,1,1,1,?)", [(host, name, secret, until, NOW, NOW, site) for host, name, secret, until, site in cookies])
db.commit()
db.close()
