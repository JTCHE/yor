#!/usr/bin/env python3
"""The Mac's patches/*.patch that Windows and Linux take whole, as edits for apply-desktop.py: each hunk is the text it
expects, which must be in Chrome's file exactly once, and the text it leaves. Run alone, it names every patch the desktop's
engine is made of, for desktop-engine.sh's id."""
import pathlib
import re

HERE = pathlib.Path(__file__).resolve().parent / "patches"
WHOLE = [
    "blink-xr-camera-update-uaf",   # CVE-2026-141848; goes when the Mac drops it
    # Nothing goes to Google at rest (desktop/tests/network_test.mjs).
    # Not 0021-disable-rlz: only a branded Chrome has RLZ on, and Windows' setup, which Cra has not, needs it to be there.
    "ungoogled/0003-disable-autofill-download-manager", "ungoogled/disable-dial-repeating-discovery",
    "ungoogled/disable-domain-reliability", "ungoogled/disable-fetching-field-trials", "ungoogled/disable-fonts-googleapis-references",
    "ungoogled/disable-intranet-redirect-detector", "ungoogled/disable-mei-preload", "ungoogled/disable-network-time-tracker",
    "ungoogled/disable-profile-avatar-downloading", "ungoogled/disable-untraceable-urls", "ungoogled/disable-webrtc-log-uploader",
    "ungoogled/safe_browsing-disable-incident-reporting", "ungoogled/safe_browsing-disable-reporting-of-safebrowsing-over",
    "safe-browsing-update-interval", "safe-browsing-launch-update",
    # What pages do.
    "blocked-popups", "cra-history-no-expiry", "cra-returning-page-loads-fresh", "cra-paint-holding",
    # chrome://settings without the rows for Chrome's own window.
    "settings-no-on-startup", "settings-like-arc",
    # Crashes found on the Mac in code all three share.
    "cra-service-worker-bfcache-evict", "cra-dialog-dismissal-detached-contents",
    "cra-accessibility-selection-no-node", "cra-feature-observer-after-performance-manager", "renderer-startup-reused-process",
    "tab-group-sync-closed-window", "cra-pip-session-gone",
    # A page with a WebSocket open isn't frozen, which would close it.
    "page-live-connections",
]
IN_PARTS = ["cra-boost-tint"]   # boost_tint.py


def hunks(patch: str) -> list[tuple[str, str, str]]:
    """(file, the text before, the text after) of each hunk. Only changes to files that are there: no new or removed ones
    (`made` has the new ones)."""
    out: list[tuple[str, str, str]] = []
    lines = patch.splitlines(keepends=True)
    file, at = "", 0
    while at < len(lines):
        line = lines[at]
        at += 1
        if line.startswith(("--- /dev/null", "+++ /dev/null", "rename from ", "GIT binary patch")):
            raise ValueError(f"not an edit of a file that is there: {line.strip()}")
        if line.startswith("+++ b/"):
            file = line[6:].split("\t")[0].strip()
        found = re.match(r"@@ -\d+(?:,(\d+))? \+\d+(?:,(\d+))? @@", line)
        if not found or not file:
            continue
        old, new = (int(n) if n is not None else 1 for n in found.groups())
        before, after = [], []
        while old > 0 or new > 0:
            kind, text = lines[at][:1], lines[at][1:]
            if kind == "\n":
                kind, text = " ", "\n"   # an empty line of context whose space an editor took off
            if kind not in (" ", "-", "+"):
                raise ValueError(f"{file}: not a line of a hunk: {lines[at].rstrip()}")
            at += 1
            if kind != "+":
                before.append(text)
                old -= 1
            if kind != "-":
                after.append(text)
                new -= 1
        if old or new:
            raise ValueError(f"{file}: a hunk is longer than it says")
        out.append((file, "".join(before), "".join(after)))
    return out


def files(patch: str) -> list[str]:
    """The patch, a file at a time."""
    return re.split(r"^(?=diff --git )", patch, flags=re.M)


def is_new(part: str) -> bool:
    return "\n--- /dev/null\n" in part


def made() -> dict[str, str]:
    """The files the patches add, whole."""
    out: dict[str, str] = {}
    for name in WHOLE:
        for part in filter(is_new, files((HERE / f"{name}.patch").read_text())):
            [(file, _, text)] = hunks(part.replace("--- /dev/null", "--- a/new", 1))
            out[file] = text
    return out


def edits() -> list[tuple[str, str, str]]:
    return [each for name in WHOLE for part in files((HERE / f"{name}.patch").read_text()) if not is_new(part) for each in hunks(part)]


if __name__ == "__main__":
    for each in sorted(WHOLE + IN_PARTS):
        print(f"engine/chromium/patches/{each}.patch")
