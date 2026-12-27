"""scripts/desktop-release-flags.sh: 1.0.0 isn't published as a prerelease, or no 1.0.0 would ever update to 1.0.1; and its
packages, which have no ~ in their names, are made (scripts/github-names.sh)."""
import pathlib
import subprocess
import tempfile
import unittest

REPO = pathlib.Path(__file__).resolve().parent.parent


def flags(version):
    done = subprocess.run([REPO / "scripts/desktop-release-flags.sh", version], capture_output=True, text=True)
    return done.stdout.split() if done.returncode == 0 else None


class ReleaseFlags(unittest.TestCase):
    def test_only_alphas_and_betas_are_prereleases(self):
        self.assertEqual(flags("1.0.0"), ["--latest"])
        self.assertEqual(flags("0.1.0-beta.4"), ["--prerelease", "--latest=false"])
        self.assertIsNone(flags("desktop-v1.0.0"))

    def test_the_workflow_asks_it(self):
        text = (REPO / ".github/workflows/desktop-release.yml").read_text()
        create = next(line for line in text.splitlines() if "gh release create" in line)
        self.assertNotIn("--prerelease", create)
        self.assertIn('$(scripts/desktop-release-flags.sh "${VERSION#desktop-v}")', create)

    def test_packages_have_githubs_names_with_a_tilde_or_none(self):
        named = {"yor-browser_1.0.0_amd64.deb": "yor-browser_1.0.0_amd64.deb", "yor-browser_0.1.0~beta.4_amd64.deb": "yor-browser_0.1.0-beta.4_amd64.deb"}
        for made, wanted in named.items():
            with tempfile.TemporaryDirectory(prefix="a~b") as folder:
                (pathlib.Path(folder) / made).touch()
                subprocess.run([REPO / "scripts/github-names.sh", folder], check=True)
                self.assertEqual([each.name for each in pathlib.Path(folder).iterdir()], [wanted])

    def test_the_packages_say_who_made_them_and_call_no_version_a_beta(self):
        text = (REPO / "desktop/linux/packages/nfpm.yaml").read_text()
        self.assertNotIn("${", text[text.index("  packager:"):], "nfpm puts no variable in the Arch packager")
        winget = (REPO / "desktop/repositories/winget/YorBrowser.Yor.locale.en-US.yaml").read_text()
        for each in (text, winget):
            self.assertNotRegex(each, r"(?i)\ba beta\b")


if __name__ == "__main__":
    unittest.main()
