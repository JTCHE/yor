#!/usr/bin/env python3
"""translation-models.py [update|check|fetch <folder> <pair>...]: resources/translation/models.json, the language models the
desktop's page translation may download: Mozilla's, for Firefox, each file with its address, size and SHA-256.

`update` writes it from Mozilla's list; `check` (default) says whether each file is still there, with its size; `fetch` brings
pairs ("fr-en") into a folder as the shell keeps them, checked, for the tests with real models.
"""
import hashlib
import json
import pathlib
import sys
import urllib.request

LIST = "https://firefox.settings.services.mozilla.com/v1/buckets/main/collections/translations-models-v2/records"
HOST = "https://firefox-settings-attachments.cdn.mozilla.net/"
FILE = pathlib.Path(__file__).resolve().parent.parent / "resources" / "translation" / "models.json"
KINDS = ("model", "lex", "vocab", "srcvocab", "trgvocab")


def get(url: str, method: str = "GET"):
    return urllib.request.urlopen(urllib.request.Request(url, method=method, headers={"User-Agent": "translation-models"}), timeout=60)


def version(text: str) -> tuple[int, ...]:
    return tuple(int(part) for part in text.split("."))


def pairs(records: list[dict]) -> list[dict]:
    """One model a pair: the newest of those a computer's Firefox takes, no nightly's and no phone's."""
    groups: dict[tuple, dict[str, dict]] = {}
    for record in records:
        if record.get("filter_expression", "") not in ("", "env.appinfo.OS != 'Android'") or not record["version"].replace(".", "").isdigit():
            continue
        groups.setdefault((record["sourceLanguage"], record["targetLanguage"], version(record["version"]), record["architecture"]), {})[record["fileType"]] = record
    best: dict[tuple[str, str], tuple] = {}
    for key, files in groups.items():
        whole = {"model", "lex", "vocab"} <= files.keys() or {"model", "lex", "srcvocab", "trgvocab"} <= files.keys()
        if whole and key[2:] > best.get(key[:2], ((), ""))[:2]:
            best[key[:2]] = (*key[2:], files)
    out = []
    for (source, target), (number, _, files) in sorted(best.items()):
        out.append({"from": source, "to": target, "version": ".".join(map(str, number)), "files": {
            kind: {"name": files[kind]["attachment"]["filename"], "at": files[kind]["attachment"]["location"], "size": files[kind]["attachment"]["size"],
                   "sha256": files[kind]["attachment"]["hash"], "unpacked": files[kind]["decompressedSize"]} for kind in KINDS if kind in files}})
    return out


def main() -> int:
    what = sys.argv[1] if len(sys.argv) > 1 else "check"
    if what == "update":
        with get(LIST) as answer:
            models = pairs(json.load(answer)["data"])
        FILE.parent.mkdir(exist_ok=True)
        lines = ",\n".join("  " + json.dumps(each, separators=(", ", ": ")) for each in models)
        FILE.write_text(f'{{"host": "{HOST}", "models": [\n{lines}\n]}}\n', encoding="utf-8")
        print(f"{len(models)} pairs")
        return 0
    listed = json.loads(FILE.read_text(encoding="utf-8"))
    if what == "fetch" and len(sys.argv) > 3:
        for pair in sys.argv[3:]:
            model = next(each for each in listed["models"] if f"{each['from']}-{each['to']}" == pair)
            folder = pathlib.Path(sys.argv[2], pair)
            folder.mkdir(parents=True, exist_ok=True)
            for file in model["files"].values():
                at = folder / file["name"]
                if not at.is_file():
                    with get(listed["host"] + file["at"]) as answer:
                        at.write_bytes(answer.read())
                if hashlib.sha256(at.read_bytes()).hexdigest() != file["sha256"]:
                    at.unlink()
                    raise SystemExit(f"{at.name} isn't the pinned one")
            (folder / "model.json").write_text(json.dumps(model), encoding="utf-8")
        return 0
    if what != "check":
        print(__doc__, file=sys.stderr)
        return 2
    gone = 0
    for model in listed["models"]:
        for file in model["files"].values():
            try:
                with get(listed["host"] + file["at"], "HEAD") as answer:
                    fine = int(answer.headers["Content-Length"]) == file["size"]
            except OSError:
                fine = False
            if not fine:
                gone += 1
                print(f"{model['from']}-{model['to']}: {file['name']} isn't there any more; run `update`")
    print(f"{len(listed['models'])} pairs, {gone} files gone")
    return 1 if gone else 0


sys.exit(main())
