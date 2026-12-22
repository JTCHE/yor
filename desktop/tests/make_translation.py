#!/usr/bin/env python3
"""make_translation.py <folder>: language models for shell_test translate, which no translator could read: German with English, a
French one whose file isn't the one listed, and the list of them, on list_server.py's address."""
import hashlib
import json
import pathlib
import sys

to = pathlib.Path(sys.argv[1])
(to / "models").mkdir(parents=True)
models = []
for pair in ("de-en", "en-de", "fr-en", "en-fr"):
    source, target = pair.split("-")
    files = {}
    for kind, size in (("model", 300_000), ("lex", 20_000), ("vocab", 9_000)):
        name = f"{kind}.{source}{target}.bin.zst"
        bytes_ = (f"{pair} {kind} ".encode() * size)[:size]
        (to / "models" / name).write_bytes(bytes_[:-1] + b"?" if pair == "fr-en" and kind == "vocab" else bytes_)
        files[kind] = {"name": name, "at": name, "size": size, "sha256": hashlib.sha256(bytes_).hexdigest(), "unpacked": size}
    models.append({"from": source, "to": target, "version": "1.0", "files": files})
(to / "translation.json").write_text(json.dumps({"host": "https://localhost:8099/models/", "models": models}), encoding="utf-8")
