#!/usr/bin/env python3
"""The desktop engine is made of the Mac's patches as they are now (engine/chromium/mac_patches.py, boost_tint.py): a patch that
changed stopped it from being prepared, or lost a part of it."""
import pathlib
import sys
import unittest

ENGINE = pathlib.Path(__file__).resolve().parent.parent / "engine/chromium"
sys.path.insert(0, str(ENGINE))
sys.dont_write_bytecode = True
import boost_tint  # noqa: E402
import mac_patches  # noqa: E402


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


if __name__ == "__main__":
    unittest.main()
