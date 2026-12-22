#!/usr/bin/env python3
"""The test-*.sh loops (scripts/coverage.py and nightly.yml's sanitizer job) run only harnesses: every script they pick up
is a suite in scripts/test.sh, and the two copies of the skip list agree."""
import importlib.util
from pathlib import Path
import re
import shlex
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("coverage", ROOT / "scripts/coverage.py")
coverage = importlib.util.module_from_spec(spec)
spec.loader.exec_module(coverage)


def looped():
    """What coverage.py and the nightly loop run as harnesses, relative to the repo."""
    found = {str(p.relative_to(ROOT)) for d in ("scripts", "Tests") for p in (ROOT / d).glob("test-*.sh")}
    return sorted(found - coverage.NOT_HARNESSES - coverage.ON_LINUX)


def suites():
    """Every argument of every `suite "name" cmd ...` line in scripts/test.sh."""
    args = set()
    for line in (ROOT / "scripts/test.sh").read_text().splitlines():
        if re.match(r'\s*suite\s+"', line):
            args.update(shlex.split(line)[2:])
    return args


class HarnessTests(unittest.TestCase):
    def test_every_looped_script_is_a_suite_in_test_sh(self):
        missing = [s for s in looped() if s not in suites()]
        self.assertEqual(missing, [], "\n".join(
            f"{s}: coverage.py and the nightly sanitizer loop run it as a harness, but scripts/test.sh doesn't. "
            "Wire it into scripts/test.sh with a `suite` line, or rename it if it isn't a test." for s in missing))

    def test_the_linux_list_hides_no_harness_of_the_macs(self):
        # Each is there, runs in podman (or on the Linux build the others make), is no suite of test.sh, and never sees
        # the sanitizer loop's flags, so nightly.yml's loop passes over it.
        for script in sorted(coverage.ON_LINUX):
            with self.subTest(script):
                text = (ROOT / script).read_text()
                self.assertTrue("podman" in text or "assemble-desktop-linux.sh" in text, "nothing in it needs Linux")
                self.assertNotRegex(text, r"xcrun|CRA_TEST_SWIFTC_FLAGS|harness-cracore\.sh")
                self.assertNotIn(script, suites())

    def test_coverage_pys_ordering_lists_name_only_harnesses(self):
        stale = [s for s in coverage.SERIAL + coverage.FIRST if s.endswith(".sh") and s not in looped()]
        self.assertEqual(stale, [], "scripts/coverage.py's SERIAL or FIRST names scripts it doesn't run as harnesses")



if __name__ == "__main__":
    unittest.main()
