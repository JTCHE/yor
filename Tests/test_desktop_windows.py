#!/usr/bin/env python3
"""Cra's names and icon on Windows, without a Chromium checkout: engine/chromium/windows_icon.py and
desktop/windows/registration.py. Run by scripts/test-desktop-installer-windows.sh."""
import importlib.util
import pathlib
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
        self.assertEqual(found[-1][2], (icon.THEME / "chromium/product_logo_256.png").read_bytes())
        for width, _, data in found[:-1]:
            self.assertEqual(len(data), 40 + width * width * 4 + (width + 31) // 32 * 4 * width)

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

    def test_nothing_of_another_browsers(self):
        for key, _, _ in registration.entries(self.names):
            self.assertNotRegex(key.lower(), r"chrome|chromium|google")

    def test_with_its_suffix_a_class_name_is_not_too_long_for_windows(self):
        # LegalizeNewProgId stops Chromium at more than 39.
        self.assertLessEqual(len(self.names["html"]) + 27, 39)
        self.assertLessEqual(len(self.names["pdf"]) + 27, 39)


if __name__ == "__main__":
    unittest.main()
