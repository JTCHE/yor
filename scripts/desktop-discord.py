#!/usr/bin/env python3
"""desktop-discord.py <tag> <notes.md>: says on Yor's Discord that a version is out. The address to post to is $DISCORD_RELEASES;
without it, prints the message instead."""
import json
import os
import re
import sys
import urllib.request

SITE, CODE = "https://yorbrowser.com", "https://github.com/yorbrowser/yor"


def message(tag: str, notes: str) -> dict:
    """The version and the start of its notes, cut between two paragraphs or list items: Discord takes 4096 characters,
    and shows no table."""
    number = tag.removeprefix("desktop-v")
    notes = re.sub(r"^#+ +(.*)$", r"**\1**", re.sub(r"<!--.*?-->", "", notes, flags=re.S), flags=re.M).strip()
    notes = re.sub(r"\n{3,}", "\n\n", re.sub(r"^\|.*\n?", "", notes, flags=re.M)).strip()
    if len(notes) > 1800:
        notes = notes[:1800].rsplit("\n", 1)[0].rstrip() + "\n\n…"
    links = f"⬇️ [Download]({SITE}/download)   📦 [Everything that changed]({CODE}/releases/tag/{tag})"
    embed = {"title": f"🚀 Yor {number} is out", "url": f"{CODE}/releases/tag/{tag}", "description": f"{notes}\n\n{links}", "color": 0x7948CF}
    return {"embeds": [embed], "allowed_mentions": {"parse": []}}


def main() -> None:
    tag, path = sys.argv[1:]
    with open(path, encoding="utf-8") as file:
        body = json.dumps(message(tag, file.read()), ensure_ascii=False)
    address = os.environ.get("DISCORD_RELEASES", "")
    if not address:
        print(body)
        return
    head = {"Content-Type": "application/json", "User-Agent": "yor-release"}
    urllib.request.urlopen(urllib.request.Request(address, body.encode(), head), timeout=30).close()


if __name__ == "__main__":
    main()
