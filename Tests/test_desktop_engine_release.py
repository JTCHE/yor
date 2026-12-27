"""scripts/desktop-engine.sh: both systems' engines published at the same time share one release. GitHub makes two of one tag."""
import os
import pathlib
import subprocess
import tempfile
import unittest

REPO = pathlib.Path(__file__).resolve().parent.parent
GH = """#!/bin/bash
echo "$2" >> "$SAID/calls"
case "$2" in
  view) [ -e "$SAID/made" ] ;;
  create) sleep 0.5; touch "$SAID/made" ;;
esac
"""


class EngineRelease(unittest.TestCase):
    def test_two_at_once_make_one(self):
        with tempfile.TemporaryDirectory() as folder:
            gh = pathlib.Path(folder, "gh")
            gh.write_text(GH)
            gh.chmod(0o755)
            env = {**os.environ, "PATH": f"{folder}:{os.environ['PATH']}", "SAID": folder, "TMPDIR": folder}
            script = "source scripts/desktop-engine.sh id >/dev/null; release some-tag & release some-tag & wait"
            subprocess.run(["bash", "-c", script, "scripts/desktop-engine.sh"], cwd=REPO, env=env, check=True)
            calls = pathlib.Path(folder, "calls").read_text().split()
        self.assertEqual(calls.count("view"), 2)
        self.assertEqual(calls.count("create"), 1)


if __name__ == "__main__":
    unittest.main()
