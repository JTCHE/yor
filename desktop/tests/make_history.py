"""make_history.py <data folder>: Chromium's History of shell_test privacy: narwhal.example and beluga.example have visits, walrus.example none left."""
import pathlib
import sqlite3
import sys

folder = pathlib.Path(sys.argv[1], "Chromium", "Default")
folder.mkdir(parents=True)
with sqlite3.connect(folder / "History") as db:
    db.execute("CREATE TABLE urls (id INTEGER PRIMARY KEY, url TEXT, title TEXT, visit_count INTEGER, typed_count INTEGER, last_visit_time INTEGER, hidden INTEGER)")
    db.execute("CREATE TABLE visits (id INTEGER PRIMARY KEY, url INTEGER, visit_time INTEGER, transition INTEGER)")
    for n, name in enumerate(("walrus", "narwhal", "beluga"), 1):
        db.execute("INSERT INTO urls VALUES (?, ?, ?, 1, 1, 13400000000000000, 0)", (n, f"https://{name}.example/", name))
        if n > 1:
            db.execute("INSERT INTO visits VALUES (?, ?, 13400000000000000, ?)", (n, n, 0x20000001))
