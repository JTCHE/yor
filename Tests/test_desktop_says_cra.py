#!/usr/bin/env python3
"""scripts/lint.py's desktop-says-cra: a new text of the Windows and Linux app that names Cra is found, and the app has none."""
import importlib.util
import pathlib
import sys
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("lint", ROOT / "scripts/lint.py")
lint = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lint)

FOLDERS = ("desktop/shell", "desktop/windows", "desktop/linux/packages", "engine/chromium/cra_desktop", "Packages/CraCore/Sources/CraCore", "Tests")


class SaysCra(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = pathlib.Path(folder.name)
        for each in FOLDERS:
            (self.root / each).mkdir(parents=True)
        (self.root / lint.CRAS_LIST).write_text("# why\n")

    def found(self, file, text):
        (self.root / file).write_text(text)
        return [line for name, line in lint.says_cra(self.root) if name == file]

    def test_the_app_says_yor(self):
        self.assertEqual(lint.says_cra(), [])

    def test_a_new_text_is_found(self):
        self.assertEqual(self.found("desktop/shell/A.swift", 'let a = 1\ntoast("Cra is ready")\n'), [2])
        self.assertEqual(self.found("Packages/CraCore/Sources/CraCore/DesktopA.swift", 'let url = "https://crabrowser.app/help"\n'), [1])
        self.assertEqual(self.found("engine/chromium/cra_desktop/a.cc", 'Show("chrome://cra/");\n'), [1])
        self.assertEqual(self.found("desktop/windows/a.nsh", '!insertmacro Say Done "Cra is installed" "Cra est installé"\n'), [1])
        self.assertEqual(self.found("desktop/linux/a.sh", "# Cra's\necho 'run cra-browser'\n"), [2])

    def test_what_nobody_reads_or_is_renamed_is_not(self):
        self.assertEqual(self.found("desktop/shell/A.swift", '/// "Cra"\nimport CraCore\nx = L10n.tr("Quit Cra") // of Cra\nCraLog.note("Cra: no")\n'), [])
        self.assertEqual(self.found("engine/chromium/cra_desktop/a.cc", '#include "cra_desktop/a.h"\nText("Open in Cra");\nLOG(ERROR) << "Cra: no";\n'), [])

    def test_the_list_is_only_what_is_there(self):
        (self.root / lint.CRAS_LIST).write_text("desktop/shell/A.swift\tCra Mac\twhy\n")
        self.assertEqual(self.found("desktop/shell/A.swift", 'let a = "Cra Mac"\nlet b = "Cra PC"\n'), [2])
        (self.root / "desktop/shell/A.swift").write_text("")
        self.assertEqual(lint.says_cra(self.root), [(lint.CRAS_LIST, 1)])


if __name__ == "__main__":
    unittest.main()
