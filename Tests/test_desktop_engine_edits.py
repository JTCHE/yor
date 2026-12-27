#!/usr/bin/env python3
"""The desktop engine is made of the Mac's patches as they are now (engine/chromium/mac_patches.py, boost_tint.py): a patch that
changed stopped it from being prepared, or lost a part of it."""
import pathlib
import re
import subprocess
import sys
import unittest

ENGINE = pathlib.Path(__file__).resolve().parent.parent / "engine/chromium"
sys.path.insert(0, str(ENGINE))
sys.dont_write_bytecode = True
import boost_tint  # noqa: E402
import mac_patches  # noqa: E402
import yor_name  # noqa: E402


class EngineEdits(unittest.TestCase):
    def test_every_whole_patch_can_be_read(self):
        self.assertGreater(len(mac_patches.edits()), 200)

    def test_a_boosts_colours_are_the_macs_but_for_chromes_client(self):
        lines = [line[1:] for line in boost_tint.PATCH.read_text().splitlines() if line.startswith("+") and not line.startswith("+++")]
        client = [line for line in lines if "cra::g_boost_tint" in line]
        self.assertEqual(len(client), 2)
        taken = "".join(new for _, _, new in boost_tint.edits()).splitlines()
        left = [line for line in lines if line not in taken]
        self.assertEqual([line for line in left if line in client], client)
        self.assertLessEqual(len(left), 6, left)
        self.assertNotIn(boost_tint.CLIENT, {file for file, _, _ in boost_tint.edits()})

    def test_chromes_pages_show_yors_mark(self):
        drawing = (ENGINE.parent.parent / "desktop/brand/yor-mark-mono.svg").read_text()
        shapes = re.findall(r' d="([^"]+)"', drawing)
        self.assertEqual(len(shapes), 3)
        marks = {pathlib.Path(name).name: data.decode() for name, data in yor_name.marks().items()}
        self.assertEqual({name: re.search(r'fill="(#\w+)"', data)[1] for name, data in marks.items()}, {"chrome_logo_dark.svg": "#fff", "cra_logo_light.svg": "#000"})
        for data in marks.values():
            self.assertEqual(re.findall(r' d="([^"]+)"', data), shapes)
        # Each file of the header takes the light one, and Chromium's list of pictures has it.
        self.assertEqual([pathlib.Path(file).name for file, _, new in yor_name.PAGES if "cra_logo_light.svg" in new], ["cr_drawer.html.ts", "cr_toolbar.html.ts", "BUILD.gn"])

    def test_the_engines_number_changes_with_all_it_is_made_of(self):
        listed = (ENGINE.parent.parent / "scripts/desktop-engine.sh").read_text()
        self.assertIn(" desktop/brand/yor-mark-mono.svg ", listed)
        told = subprocess.run([sys.executable, "-I", ENGINE / "mac_patches.py"], capture_output=True, text=True, check=True).stdout.split()
        for name in ("cra-page-logo", "cra-native-scripts", "cra-tab-indexes-extensions"):
            self.assertIn(f"engine/chromium/patches/{name}.patch", told)


if __name__ == "__main__":
    unittest.main()
