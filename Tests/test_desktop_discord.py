"""What Yor's Discord is told of a new version (scripts/desktop-discord.py)."""
import importlib.util
import pathlib
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent.parent / "scripts" / "desktop-discord.py"
spec = importlib.util.spec_from_file_location("desktop_discord", SCRIPT)
discord = importlib.util.module_from_spec(spec)
spec.loader.exec_module(discord)


class DesktopDiscord(unittest.TestCase):
    def said(self, notes: str) -> dict:
        return discord.message("desktop-v0.1.0-beta.1", notes)["embeds"][0]

    def test_names_the_version_and_links_to_it(self):
        embed = self.said("## New\n\n- Translation")
        self.assertIn("Yor 0.1.0-beta.1 is out", embed["title"])
        self.assertTrue(embed["url"].endswith("/releases/tag/desktop-v0.1.0-beta.1"))
        self.assertTrue(embed["description"].startswith("**New**\n\n- Translation"))

    def test_leaves_out_tables(self):
        embed = self.said("Hello\n\n| System | File |\n|---|---|\n| Linux | `.deb` |\n\nBye")
        self.assertTrue(embed["description"].startswith("Hello\n\nBye\n\n"))

    def test_long_notes_are_cut_between_lines(self):
        embed = self.said("\n".join(f"- line {i} of the notes" for i in range(500)))
        self.assertLess(len(embed["description"]), 4096)
        self.assertRegex(embed["description"], r"of the notes\n\n…\n\n")

    def test_pings_nobody(self):
        self.assertEqual(discord.message("desktop-v1", "@everyone")["allowed_mentions"], {"parse": []})


if __name__ == "__main__":
    unittest.main()
