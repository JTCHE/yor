"""A Boost's colours drawn by Blink on Windows and Linux: the Mac's patches/cra-boost-tint.patch, as edits for
apply-desktop.py, after the patches it stands on (mac_patches.py). Chrome's client has the bridge's own there, and here
apply-desktop.py's."""
import pathlib

import mac_patches

PATCH = pathlib.Path(__file__).resolve().parent / "patches/cra-boost-tint.patch"
CLIENT = "chrome/browser/chrome_content_browser_client.cc"


def edits() -> list[tuple[str, str, str]]:
    all_of_it = mac_patches.hunks(PATCH.read_text())
    if sum(file == CLIENT for file, _, _ in all_of_it) != 1:
        raise SystemExit("boost_tint.py: patches/cra-boost-tint.patch has another part than the bridge's in Chrome's client: say it in apply-desktop.py")
    return [each for each in all_of_it if each[0] != CLIENT]
