#!/usr/bin/env python3
"""engine/chromium/rebrand_strings.py (#1768): Chromium's product strings say Cra, and every language keeps its
translations. grit matches a translation to its English message by an id computed from the English text, so a
rebrand that changed only the English would put every language back to English. CI has no Chromium checkout and so
no grit: the made-up grd and xtb files in Tests/Fixtures/RebrandStrings carry ids from `fake_ids` below, which
stands in for grit's fingerprint (the real one was checked on Chrome's files, docs/chromium-engine.md). Run by
scripts/test.sh."""
import hashlib
import importlib.util
import pathlib
import re
import shutil
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "Tests" / "Fixtures" / "RebrandStrings"
spec = importlib.util.spec_from_file_location("rebrand_strings", ROOT / "engine" / "chromium" / "rebrand_strings.py")
rb = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rb)

TRANSLATION = re.compile(r'<translation id="(\d+)">(.*?)</translation>', re.S)


def fake_ids(grd: pathlib.Path) -> list[tuple[str, str]]:
    """Like grit's ids: a fingerprint of each message's text, placeholders by name, in document order."""
    text = re.sub(r'<part file="([^"]+)"\s*/>', lambda m: (grd.parent / m[1]).read_text(), grd.read_text())
    out = []
    for m in re.finditer(r'<message name="(\w+)"[^>]*>(.*?)</message>', text, re.S):
        body = " ".join(re.sub(r'<ph name="(\w+)">.*?</ph>', r"\1", m[2], flags=re.S).split())
        out.append((m[1], str(int(hashlib.sha256(body.encode()).hexdigest()[:15], 16))))
    return out


def english(grd: pathlib.Path) -> dict[str, str]:
    text = re.sub(r'<part file="([^"]+)"\s*/>', lambda m: (grd.parent / m[1]).read_text(), grd.read_text())
    return {m[1]: " ".join(m[2].split()) for m in re.finditer(r'<message name="(\w+)"[^>]*>(.*?)</message>', text, re.S)}


class RebrandStrings(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.work = pathlib.Path(self.dir.name)
        shutil.copytree(FIXTURES, self.work, dirs_exist_ok=True)

    def tearDown(self):
        self.dir.cleanup()

    def xtb(self, path):
        return dict(TRANSLATION.findall((self.work / path).read_text()))

    def test_the_english_says_cra(self):
        rb.apply(self.work, fake_ids)
        chrome = english(self.work / "chrome/app/chromium_strings.grd")
        self.assertEqual(chrome["IDS_PRODUCT_NAME"], "Cra")
        self.assertEqual(chrome["IDS_SETTINGS_ABOUT_PROGRAM"], "About Cra")
        self.assertIn("The Cra Authors. All rights reserved.", chrome["IDS_ABOUT_VERSION_COPYRIGHT"])
        self.assertIn("Cra's downloads go to", chrome["IDS_SETTINGS_SAVE_IN"])
        # ChromiumOS is another product.
        self.assertEqual(chrome["IDS_CROS_ONLY"], "ChromiumOS is up to date.")
        components = english(self.work / "components/components_chromium_strings.grd")
        self.assertEqual(components["IDS_SHORT_PRODUCT_LOGO_ALT_TEXT"], "Cra logo")
        # The license line still credits the Chromium project, as its link.
        license = components["IDS_VERSION_UI_LICENSE"]
        self.assertTrue(license.startswith("Cra is made possible by the <ph name=\"BEGIN_LINK_CHROMIUM\">"), license)
        self.assertIn('</ph>Chromium<ph name="END_LINK_CHROMIUM">', license)
        # Names and descriptions stay Chrome's.
        grdp = (self.work / "chrome/app/settings_chromium_strings.grdp").read_text()
        self.assertIn('desc="Menu title for the About Chromium page."', grdp)

    def test_every_translation_stays_with_its_message(self):
        grds = {"chrome/app/chromium_strings.grd": ["chrome/app/resources/chromium_strings_da.xtb",
                                                   "chrome/app/resources/chromium_strings_ja.xtb"],
                "components/components_chromium_strings.grd": ["components/strings/components_chromium_strings_da.xtb"]}
        before = {g: fake_ids(self.work / g) for g in grds}
        had = {x: self.xtb(x) for xs in grds.values() for x in xs}
        rb.apply(self.work, fake_ids)
        for grd, xtbs in grds.items():
            after = fake_ids(self.work / grd)
            self.assertEqual([n for n, _ in before[grd]], [n for n, _ in after])
            self.assertNotEqual(before[grd], after)  # the English changed, so its ids did
            for x in xtbs:
                now = self.xtb(x)
                for (name, old), (_, new) in zip(before[grd], after):
                    if old in had[x]:
                        self.assertIn(new, now, f"{x} lost its translation of {name}")
                self.assertEqual(len(now), len(had[x]))

    def test_the_translations_say_cra(self):
        rb.apply(self.work, fake_ids)
        ids = dict(fake_ids(self.work / "chrome/app/chromium_strings.grd"))
        da, ja = self.xtb("chrome/app/resources/chromium_strings_da.xtb"), self.xtb(
            "chrome/app/resources/chromium_strings_ja.xtb")
        self.assertEqual(da[ids["IDS_SETTINGS_ABOUT_PROGRAM"]], "Om Cra")
        self.assertEqual(ja[ids["IDS_SETTINGS_ABOUT_PROGRAM"]], "Cra について")
        # Inside a word: Danish "Chromiums" is Chromium's.
        self.assertEqual(da[ids["IDS_SETTINGS_SAVE_IN"]], 'Cras downloads gemmes i <ph name="FOLDER" />')
        self.assertIn("The Cra Authors", da[ids["IDS_ABOUT_VERSION_COPYRIGHT"]])
        self.assertEqual(da[ids["IDS_CROS_ONLY"]], "Chromium OS er opdateret.")
        self.assertEqual(da[ids["IDS_NO_NAME"]], "Åbn i ny fane")
        # A translation of a message the grd no longer has keeps its id (grit never asks for it).
        self.assertEqual(da["1"], "Cra gammel")
        c = dict(fake_ids(self.work / "components/components_chromium_strings.grd"))
        license = self.xtb("components/strings/components_chromium_strings_da.xtb")[c["IDS_VERSION_UI_LICENSE"]]
        self.assertTrue(license.startswith("Cra er realiseret ved hjælp af"), license)
        # A translation that puts a space inside the link keeps the link's word too.
        self.assertIn('<ph name="BEGIN_LINK_CHROMIUM" />Chromium <ph name="END_LINK_CHROMIUM" />', license)

    def test_on_windows_and_linux_they_say_yor(self):
        rb.apply(self.work, fake_ids, rb.rebrand_yor)
        ids = dict(fake_ids(self.work / "chrome/app/chromium_strings.grd"))
        da = self.xtb("chrome/app/resources/chromium_strings_da.xtb")
        self.assertEqual(da[ids["IDS_SETTINGS_ABOUT_PROGRAM"]], "Om Yor")
        self.assertEqual(da[ids["IDS_SETTINGS_SAVE_IN"]], 'Yors downloads gemmes i <ph name="FOLDER" />')
        # The copyright line is still theirs.
        self.assertIn("The Chromium Authors", da[ids["IDS_ABOUT_VERSION_COPYRIGHT"]])
        for path in self.work.rglob("*"):
            if path.is_file():
                self.assertNotRegex(path.read_text(), r"\bCra\b")

    def test_the_warning_pages_say_yor_on_windows_and_linux(self):
        grdp, xtb = "components/security_interstitials_strings.grdp", self.work / "components/strings/components_strings_da.xtb"
        alone = self.work / "alone.grd"
        alone.write_text('<part file="components/security_interstitials_strings.grdp" />')
        ids = dict(fake_ids(alone))
        elsewhere = '<translation id="7">Hent Chrome-udvidelser</translation>'
        xtb.write_text("".join(f'<translation id="{ids[n]}">{t}</translation>\n' for n, t in (
            ("IDS_PHISHING", "Chrome anbefaler, at du gaar tilbage."), ("IDS_HEADING", "Farligt website"),
            ("IDS_HELP", "Besoeg Chrome Hjaelp"), ("IDS_CROS", "ChromeOS er opdateret."))) + elsewhere)
        files = {p for p in self.work.rglob("*")}
        rb.warnings(self.work, fake_ids)
        self.assertEqual({p for p in self.work.rglob("*")}, files)
        said, now = english(alone), dict(fake_ids(alone))
        self.assertEqual(said["IDS_PHISHING"], "Attackers might trick you. Yor strongly recommends going back to safety.")
        self.assertIn("Chrome help center", said["IDS_HELP"])  # it is Google's page
        self.assertEqual(said["IDS_CROS"], "ChromeOS is up to date.")
        self.assertIn('desc="What Chrome says of a phishing page."', (self.work / grdp).read_text())
        da = self.xtb("components/strings/components_strings_da.xtb")
        self.assertEqual(da[now["IDS_PHISHING"]], "Yor anbefaler, at du gaar tilbage.")
        self.assertEqual(da[now["IDS_HEADING"]], "Farligt website")
        self.assertEqual(da[now["IDS_HELP"]], "Besoeg Chrome Hjaelp")
        self.assertEqual(da["7"], "Hent Chrome-udvidelser")  # another part's

    def test_the_bubbles_say_yor_on_windows_and_linux(self):
        for grd, parts in rb.OTHERS.items():
            whole = self.work / grd
            whole.write_text('<file path="strings/of_da.xtb" lang="da" />\n<part file="other.grdp" />\n'
                             + "".join(f'<part file="{pathlib.PurePosixPath(p).name}" />\n' for p in parts))
            (whole.parent / "other.grdp").write_text('<grit-part><message name="IDS_OTHER">Chromium</message></grit-part>')
            for i, part in enumerate(parts):
                (self.work / part).write_text(f'<grit-part><message name="IDS_{i}" desc="Chromium\'s">Relaunch Chromium {i}</message></grit-part>')
            before = dict(fake_ids(whole))
            xtb = whole.parent / "strings/of_da.xtb"
            xtb.parent.mkdir(exist_ok=True)
            xtb.write_text(f'<translation id="{before["IDS_0"]}">Genstart Chromium</translation>\n<translation id="7">Chromium</translation>\n')
        listed = rb.part_files(lambda p: (self.work / p).read_text())
        self.assertEqual(len(listed), len(set(listed)))
        self.assertTrue({"components/security_interstitials_strings.grdp", "components/password_manager_strings.grdp", "chrome/app/generated_resources.grd",
                         "chrome/app/password_manager_ui_strings.grdp", "chrome/app/strings/of_da.xtb"} <= set(listed))
        rb.others(self.work, fake_ids)
        for grd, parts in rb.OTHERS.items():
            whole = self.work / grd
            self.assertEqual([english(whole)[f"IDS_{i}"] for i in range(len(parts))], [f"Relaunch Yor {i}" for i in range(len(parts))])
            self.assertEqual(rb.TRANSLATION.findall((whole.parent / "strings/of_da.xtb").read_text())[0][1:4:2], (dict(fake_ids(whole))["IDS_0"], "Genstart Yor"))
            self.assertIn('<translation id="7">Chromium</translation>', (whole.parent / "strings/of_da.xtb").read_text())  # another part's

    def test_lists_the_part_and_translations_of_each_grd(self):
        read = lambda p: (FIXTURES / p).read_text()  # noqa: E731
        self.assertEqual(rb.files(read), [
            "chrome/app/chromium_strings.grd", "chrome/app/settings_chromium_strings.grdp",
            "chrome/app/resources/chromium_strings_da.xtb", "chrome/app/resources/chromium_strings_ja.xtb",
            "components/components_chromium_strings.grd", "components/strings/components_chromium_strings_da.xtb"])

    def test_a_second_run_changes_nothing_more(self):
        # apply-patches.py runs it on Chrome's own copies each time; on its own output it must change no text.
        rb.apply(self.work, fake_ids)
        once = {p: p.read_bytes() for p in self.work.rglob("*") if p.is_file()}
        rb.apply(self.work, fake_ids)
        self.assertEqual({p: p.read_bytes() for p in self.work.rglob("*") if p.is_file()}, once)

    def test_two_messages_on_one_id_stop_it(self):
        # "About Chromium" and "About Cra" would both become "About Cra": their translations can't both keep it.
        grdp = self.work / "chrome/app/settings_chromium_strings.grdp"
        grdp.write_text(grdp.read_text().replace("</grit-part>", '''  <message name="IDS_ALREADY_CRA" desc="">
    About Cra
  </message>
</grit-part>'''))
        with self.assertRaises(SystemExit):
            rb.apply(self.work, fake_ids)


if __name__ == "__main__":
    unittest.main(verbosity=1)
