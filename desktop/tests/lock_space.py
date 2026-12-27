"""lock_space.py <data folder> <title>: gives that space a lock, as a Mac's Lock Space… does and the sync brings here."""
import json
import pathlib
import sys

file = pathlib.Path(sys.argv[1], "sidebar.json")
sidebar = json.loads(file.read_text(encoding="utf-8"))
(space,) = [s for s in sidebar["spaces"] if s["title"] == sys.argv[2]]
space["locked"] = True
file.write_text(json.dumps(sidebar), encoding="utf-8")
