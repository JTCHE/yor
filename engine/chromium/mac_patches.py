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
    "auto-pip-tab-hidden", "blocked-popups", "cra-history-no-expiry", "cra-returning-page-loads-fresh", "cra-paint-holding",
    # Settings ▸ Design ▸ "Dark websites".
    "cra-adaptive-dark-mode", "cra-dark-site-own-theme", "cra-dark-page-frames", "cra-dark-websites-background-threshold",
    # chrome://settings without the rows for Chrome's own window.
    "settings-no-on-startup", "settings-like-arc", "settings-cra-owns",
    # Crashes found on the Mac in code all three share.
    "cra-service-worker-bfcache-evict", "cra-dialog-dismissal-detached-contents",
    "cra-accessibility-selection-no-node", "cra-feature-observer-after-performance-manager", "renderer-startup-reused-process",
    "tab-group-sync-closed-window", "cra-pip-session-gone",
    "cra-shared-worker-attach-ended",
    # A page with a WebSocket open isn't frozen, which would close it.
    "page-live-connections",
    # Settings ▸ Privacy ▸ Fingerprinting protection.
    "cra-prefs", "fingerprinting-protection",
    # What nobody uses: parts Chrome downloads for itself, and a file of figures that go nowhere.
    "cra-prune-component-updater", "cra-no-persistent-histograms",
    # Extensions: Manifest V2, and those shared between profiles (cra_desktop/profile_extensions.cc has the hooks' part).
    "extensions-manifest-v2", "webstore-installer-own-install", "extension-managed-by-cra", "extension-shared-remove-hint", "extension-shared-storage",
    # The blank page that holds a window's strip open is no tab to them (CraView marks it), and a page in sight isn't discarded.
    "cra-hidden-pages-tabs-query", "cra-tabs-shown-index", "cra-tab-indexes-extensions", "cra-shown-pages-tabs-discard",
    # Speech recognition in a page is this computer's (Chromium's own model, which page_edits.py keeps from being fetched for now): Google's service, which
    # would hear it, wants a key only Chrome has.
    "speech-on-device",
    # Payments ask whether the page's window is the one in use; another profile's is Chrome's hidden one.
    "cra-payments-window",
    # "Clear browsing data" in a tab of another profile: its own window has no tracked view.
    "cra-browser-element-checks",
]
IN_PARTS = ["cra-boost-tint", "cra-extension-popup-window", "extension-side-panels", "cra-cast-dialog",   # boost_tint.py, webext_edits.py
            "cra-native-scripts", "cra-page-logo"]   # page_edits.py, yor_name.py
# Files of theirs left as Chrome's: the Mac's spelling is one switch, but here the page also has its languages and dictionary.
LEFT = {"chrome/browser/resources/settings/languages_page/spell_check_page.html.ts"}


def hunks(patch: str) -> list[tuple[str, str, str]]:
    """(file, the text before, the text after) of each hunk; a new file has no text before. No removed or renamed ones."""
    out: list[tuple[str, str, str]] = []
    lines = patch.splitlines(keepends=True)
    file, at, new_file = "", 0, False
    while at < len(lines):
        line = lines[at]
        at += 1
        if line.startswith(("+++ /dev/null", "rename from ", "GIT binary patch")):
            raise ValueError(f"not an edit of a file that is there: {line.strip()}")
        if line.startswith("--- "):
            new_file = line.startswith("--- /dev/null")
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
        if new_file and before:
            raise ValueError(f"{file}: a new file with lines of an old one")
        out.append((file, "".join(before), "".join(after)))
    return out


def edits() -> list[tuple[str, str, str]]:
    return [each for name in WHOLE for each in hunks((HERE / f"{name}.patch").read_text()) if each[0] not in LEFT]


if __name__ == "__main__":
    for each in sorted(WHOLE + IN_PARTS):
        print(f"engine/chromium/patches/{each}.patch")
