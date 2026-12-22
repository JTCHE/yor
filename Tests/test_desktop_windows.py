#!/usr/bin/env python3
"""Cra's names and icon on Windows, without a Chromium checkout: engine/chromium/windows_icon.py and
desktop/windows/registration.py. Run by scripts/test-desktop-installer-windows.sh."""
import importlib.util
import pathlib
import re
import struct
import sys
import unittest
import zlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, ROOT / path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


icon = load("windows_icon", "engine/chromium/windows_icon.py")
registration = load("registration", "desktop/windows/registration.py")


def png(width, rows, kind=(8, 6, 0, 0, 0)):
    """A PNG of these RGBA rows, row n filtered with the PNG specification's filter n % 5."""
    raw, before = b"", bytes(width * 4)
    for n, row in enumerate(rows):
        out = bytearray()
        for x, value in enumerate(row):
            a, b, c = row[x - 4] if x > 3 else 0, before[x], before[x - 4] if x > 3 else 0
            p = a + b - c
            paeth = a if abs(p - a) <= abs(p - b) and abs(p - a) <= abs(p - c) else b if abs(p - b) <= abs(p - c) else c
            out.append((value - [0, a, b, (a + b) // 2, paeth][n % 5]) & 255)
        raw += bytes([n % 5]) + out
        before = row

    def chunk(name, data):
        return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, len(rows), *kind)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


def images(ico):
    zero, kind, count = struct.unpack_from("<HHH", ico)
    assert (zero, kind) == (0, 1)
    for n in range(count):
        width, height, _, _, planes, bits, size, at = struct.unpack_from("<BBBBHHII", ico, 6 + 16 * n)
        assert (planes, bits) == (1, 32)
        yield width or 256, height or 256, ico[at:at + size]


class Icon(unittest.TestCase):
    def test_reads_every_filter_of_a_png(self):
        rows = [bytes((x * 37 + y * 91 + x * y) & 255 for x in range(6 * 4)) for y in range(10)]
        self.assertEqual(icon.pixels(png(6, rows)), (6, 10, b"".join(rows)))

    def test_refuses_a_png_it_would_draw_wrong(self):
        with self.assertRaises(ValueError):
            icon.pixels(png(2, [bytes(8)], kind=(8, 6, 0, 0, 1)))
        with self.assertRaises(ValueError):
            icon.pixels(b"GIF89a")

    def test_a_bitmap_is_upside_down_blue_first_with_its_mask(self):
        rows = [bytes((1, 2, 3, 255, 0, 0, 0, 0)), bytes((7, 8, 9, 128, 10, 11, 12, 255))]
        data = icon.bitmap(png(2, rows))
        self.assertEqual(struct.unpack_from("<IiiHH", data), (40, 2, 4, 1, 32))
        self.assertEqual(data[40:56], bytes((9, 8, 7, 128, 12, 11, 10, 255, 3, 2, 1, 255, 0, 0, 0, 0)))
        self.assertEqual(data[56:], bytes((0, 0, 0, 0, 0x40, 0, 0, 0)))

    def test_cras_has_windows_sizes_from_the_logos(self):
        found = list(images(icon.cra()))
        self.assertEqual([(w, h) for w, h, _ in found], [(n, n) for n in (16, 24, 32, 48, 64, 256)])
        self.assertEqual(found[-1][2], (icon.PICTURES / "256.png").read_bytes())
        for width, _, data in found[:-1]:
            self.assertEqual(len(data), 40 + width * width * 4 + (width + 31) // 32 * 4 * width)

    def test_they_have_no_ground_and_fill_their_height(self):
        for logo in icon.LOGOS:
            size, _, rgba = icon.pixels(logo.read_bytes())
            solid = [n // size for n in range(size * size) if rgba[n * 4 + 3] > 100]
            self.assertLessEqual(size - (max(solid) - min(solid) + 1), max(1, size // 16), logo.name)
            self.assertEqual([rgba[corner * 4 + 3] for corner in (0, size - 1, size * size - 1)], [0, 0, 0], logo.name)

    def test_chromes_own_logos_are_cras(self):
        for name, data in icon.product_logos().items():
            width = icon.pixels(data)[0]
            self.assertEqual(width, int(name.split("_")[-1][:-4]) * (2 if "200" in name else 1), name)

    def test_the_installers_picture_has_the_logo_in_its_middle(self):
        data, (_, _, rgba) = icon.side(), icon.pixels(icon.LOGOS[-1].read_bytes())
        self.assertEqual(struct.unpack_from("<2sI", data), (b"BM", len(data)))
        width, height, _, bits = struct.unpack_from("<iiHH", data, 18)
        self.assertEqual((width, height, bits, len(data)), (328, 628, 24, 54 + 328 * 3 * 628))

        def at(x, y):
            start = 54 + ((height - 1 - y) * width + x) * 3
            return tuple(reversed(data[start:start + 3]))
        self.assertEqual(at(0, 0), (250, 245, 236))
        x, y = next((n % 256, n // 256) for n in range(256 * 100, 65536) if rgba[n * 4 + 3] == 255)
        self.assertEqual(at(36 + x, 186 + y), tuple(rgba[(y * 256 + x) * 4:][:3]))


class Registration(unittest.TestCase):
    names = registration.names()

    def test_a_notification_clicked_once_cra_is_closed_starts_its_helper(self):
        server = "Software\\Classes\\CLSID\\" + registration.TOAST + "\\LocalServer32"
        found = {name: data for key, name, data in registration.entries(self.names) if key == server}
        self.assertEqual(found, {"": '"$INSTDIR\\notification_helper.exe"', "ServerExecutable": "$INSTDIR\\notification_helper.exe"})
        # In both: the program answers under it, and the Start menu's shortcut names it.
        self.assertIn("{0x" + registration.TOAST[1:9] + ",", [new for *_, new in registration.edits().EDITS])
        self.assertIn('"${CRA_TOAST}"', (registration.ROOT / "desktop/windows/cra.nsi").read_text())

    def test_the_names_are_chrome_exes(self):
        self.assertEqual(self.names, {"name": "Cra", "id": "Cra", "html": "CraHTM", "html_about": "Cra HTML Document", "pdf": "CraPDF",
                                      "pdf_about": "Cra PDF Document", "alias": "cra.exe"})

    def test_the_two_links_windows_follows(self):
        found = {(key, value): data for key, value, data in registration.entries(self.names)}
        capabilities = found[(r"Software\RegisteredApplications", "Cra")]
        self.assertEqual(found[(capabilities + r"\URLAssociations", "https")], "CraHTM")
        self.assertEqual(found[(capabilities + r"\FileAssociations", ".pdf")], "CraPDF")
        for each in ("CraHTM", "CraPDF"):
            self.assertEqual(found[(rf"Software\Classes\{each}\shell\open\command", "")], r'"$INSTDIR\chrome.exe" --single-argument %1')

    def test_the_links_of_its_own(self):
        found = {(key, value): data for key, value, data in registration.entries(self.names)}
        for scheme in ("cra-boost", "ext+container"):
            self.assertEqual(found[(rf"Software\Classes\{scheme}", "URL Protocol")], "")
            self.assertEqual(found[(rf"Software\Classes\{scheme}\shell\open\command", "")], r'"$INSTDIR\chrome.exe" --single-argument %1')
            self.assertIn(f"DeleteRegKey HKCU 'Software\\Classes\\{scheme}'", registration.nsis(self.names))
            self.assertIn(f"x-scheme-handler/{scheme};", (ROOT / "desktop/linux/cra.desktop").read_text())

    def test_nothing_of_another_browsers(self):
        for key, _, _ in registration.entries(self.names):
            self.assertNotRegex(key.lower(), r"chrome|chromium|google")

    def test_with_its_suffix_a_class_name_is_not_too_long_for_windows(self):
        # LegalizeNewProgId stops Chromium at more than 39.
        self.assertLessEqual(len(self.names["html"]) + 27, 39)
        self.assertLessEqual(len(self.names["pdf"]) + 27, 39)


class MacPatches(unittest.TestCase):
    """engine/chromium/mac_patches.py: the Mac's patches Windows and Linux take whole."""
    def setUp(self):
        spec = importlib.util.spec_from_file_location("mac_patches", pathlib.Path(__file__).resolve().parents[1] / "engine/chromium/mac_patches.py")
        self.patches = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(self.patches)

    def test_a_hunk_is_the_text_before_and_after(self):
        patch = "Why.\n\n--- a/x.cc\n+++ b/x.cc\n@@ -1,3 +1,4 @@ void F()\n one\n-two\n+2\n+2.5\n three\n@@ -9 +10 @@\n-nine\n+9\n"
        self.assertEqual(self.patches.hunks(patch), [("x.cc", "one\ntwo\nthree\n", "one\n2\n2.5\nthree\n"), ("x.cc", "nine\n", "9\n")])

    def test_a_new_file_has_no_text_before(self):
        self.assertEqual(self.patches.hunks("--- /dev/null\n+++ b/x.cc\n@@ -0,0 +1 @@\n+one\n"), [("x.cc", "", "one\n")])

    def test_a_removed_file_is_refused(self):
        with self.assertRaises(ValueError):
            self.patches.hunks("--- a/x.cc\n+++ /dev/null\n@@ -1 +0,0 @@\n-one\n")

    def test_a_page_with_a_live_connection_is_not_frozen(self):
        edits = {file: (old, new) for file, old, new in self.patches.edits()}
        self.assertEqual(edits["content/public/browser/cra_live_connection.h"][0], "")
        self.assertIn("components/performance_manager/freezing/freezer.cc", edits)

    def test_the_security_fix_the_mac_has_is_in_both(self):
        files = {file for file, _, _ in self.patches.edits()}
        self.assertIn("third_party/blink/renderer/modules/xr/xr_camera_update_helper.cc", files)

    def test_the_browser_looks_for_its_profiles_where_it_puts_them(self):
        """Else the usual one is a stranger, and its windows aren't the pinned Cra's on the task bar."""
        text = (ROOT / "engine/chromium/apply-desktop.py").read_text()
        puts = re.search(r"""result->append\(L"User Data"\);\\n', '  result->append\(L"(\w+)"\);""", text)
        looks = re.search(r'chrome_paths_win\.cc.*?result->Append\(L\\"(\w+)\\"\)', text, re.S)
        self.assertEqual(puts[1], looks[1])

    def test_the_engines_menus_measure_what_the_interfaces_do(self):
        """A page's right click is Chrome's own menu: it has Menu.svelte's sizes and colours."""
        text = (ROOT / "engine/chromium/apply-desktop.py").read_text()
        menu = (ROOT / "desktop/ui/src/Menu.svelte").read_text()
        for css, engine in (("border-radius: 10px", "corner_radius = auxiliary_corner_radius = 10;"), ("height: 24px", "minimum_text_item_height = 24;"),
                            ("font-size: 13px", "DeriveWithSizeDelta(13 -"), ("light-dark(#2f7cf6, #2f6fe0)", "SkColorSetRGB(0x2F, 0x6F, 0xE0) : SkColorSetRGB(0x2F, 0x7C, 0xF6)"),
                            ("light-dark(#1c1c1e, #ececec)", "SkColorSetRGB(0xEC, 0xEC, 0xEC) : SkColorSetRGB(0x1C, 0x1C, 0x1E)")):
            self.assertIn(css, menu)
            self.assertIn(engine, text)

    def test_an_extensions_popup_has_the_panels_corners(self):
        text = (ROOT / "engine/chromium/apply-desktop.py").read_text()
        self.assertIn("border-radius: 12px", (ROOT / "desktop/ui/src/SiteControls.svelte").read_text())
        self.assertRegex(text, r'extension_popup\.cc", .*set_use_round_corners\(true\);.*set_corner_radius\(12\);')


if __name__ == "__main__":
    unittest.main()
