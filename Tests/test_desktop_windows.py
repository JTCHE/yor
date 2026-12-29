#!/usr/bin/env python3
"""Yor's names and icon on Windows, without a Chromium checkout: engine/chromium/windows_icon.py and
desktop/windows/registration.py. Run by scripts/test-desktop-installer-windows.sh."""
import importlib.util
import pathlib
import re
import struct
import subprocess
import sys
import tempfile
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

    def test_yors_has_windows_sizes_from_the_logos(self):
        found = list(images(icon.yor()))
        self.assertEqual([(w, h) for w, h, _ in found], [(n, n) for n in (16, 24, 32, 48, 64, 256)])
        self.assertEqual(found[-1][2], (icon.PICTURES / "256.png").read_bytes())
        for width, _, data in found[:-1]:
            self.assertEqual(len(data), 40 + width * width * 4 + (width + 31) // 32 * 4 * width)

    def test_they_are_one_tile_whose_white_outline_shows(self):
        for logo in icon.LOGOS:
            size, _, rgba = icon.pixels(logo.read_bytes())
            at = [tuple(rgba[n * 4:][:4]) for n in range(size * size)]
            self.assertLess(at[0][3], 128, logo.name)   # round corners
            solid = [n // size for n in range(size * size) if at[n][3] > 200]
            self.assertGreaterEqual(max(solid) - min(solid) + 1, size - max(2, size // 32), logo.name)
            if size <= 32:   # where the tile was as white as the outline, and the outline gone
                edge = [at[n] for n in (size * (size // 2) + 1, size * (size - 2) + size // 2 - size // 4)]
                white = sum(1 for p in at if p[3] > 200 and min(p[:3]) > 225)
                self.assertTrue(all(max(p[0], p[1]) < 215 for p in edge) and white >= size, (logo.name, edge, white))

    def test_chromes_own_logos_are_yors(self):
        for name, data in icon.product_logos().items():
            width = icon.pixels(data)[0]
            self.assertEqual(width, int(name.split("_")[-1][:-4]) * (2 if "200" in name else 1), name)

    def test_the_installers_picture_is_the_identitys(self):
        data, (width, height, rgba) = icon.side(), icon.pixels((icon.PICTURES / "installer-side.png").read_bytes())
        self.assertEqual(struct.unpack_from("<2sI", data), (b"BM", len(data)))
        self.assertEqual(struct.unpack_from("<iiHH", data, 18), (328, 628, 1, 24))
        self.assertEqual((width, height, len(data)), (328, 628, 54 + 328 * 3 * 628))
        for x, y in ((0, 0), (164, 300), (327, 627)):
            start = 54 + ((height - 1 - y) * width + x) * 3
            self.assertEqual(tuple(reversed(data[start:start + 3])), tuple(rgba[(y * width + x) * 4:][:3]))


class Names(unittest.TestCase):
    def test_windows_tells_the_interfaces_files_apart(self):
        """There Agents.svelte is also agents.svelte: an import of agents.svelte.ts, written without its .ts, took the other."""
        source, seen = ROOT / "desktop/ui/src", {}
        for file in sorted(source.rglob("*")):
            if file.is_file():
                name = str(file.relative_to(source)).removesuffix(".ts").lower()
                self.assertNotIn(name, seen, f"{file.name} and {seen.get(name)}")
                seen[name] = file.name


class Registration(unittest.TestCase):
    names = registration.names()

    def test_a_notification_clicked_once_yor_is_closed_starts_its_helper(self):
        server = "Software\\Classes\\CLSID\\" + registration.TOAST + "\\LocalServer32"
        found = {name: data for key, name, data in registration.entries(self.names) if key == server}
        self.assertEqual(found, {"": '"$INSTDIR\\notification_helper.exe"', "ServerExecutable": "$INSTDIR\\notification_helper.exe"})
        # In both: the program answers under it, and the Start menu's shortcut names it.
        self.assertIn("{0x" + registration.TOAST[1:9] + ",", [new for *_, new in registration.yor_name().EDITS])
        self.assertIn('"${YOR_TOAST}"', (registration.ROOT / "desktop/windows/yor.nsi").read_text())

    def test_the_names_are_yor_exes(self):
        self.assertEqual(self.names, {"name": "Yor", "id": "Yor", "html": "YorHTM", "html_about": "Yor HTML Document", "pdf": "YorPDF",
                                      "pdf_about": "Yor PDF Document", "alias": "yor.exe"})

    def test_the_two_links_windows_follows(self):
        found = {(key, value): data for key, value, data in registration.entries(self.names)}
        capabilities = found[(r"Software\RegisteredApplications", "Yor")]
        self.assertEqual(found[(capabilities + r"\URLAssociations", "https")], "YorHTM")
        self.assertEqual(found[(capabilities + r"\FileAssociations", ".pdf")], "YorPDF")
        for each in ("YorHTM", "YorPDF"):
            self.assertEqual(found[(rf"Software\Classes\{each}\shell\open\command", "")], r'"$INSTDIR\yor.exe" --single-argument %1')

    def test_the_links_of_its_own(self):
        found = {(key, value): data for key, value, data in registration.entries(self.names)}
        for scheme in ("yor", "cra-boost", "cra-easel", "ext+container"):
            self.assertEqual(found[(rf"Software\Classes\{scheme}", "URL Protocol")], "")
            self.assertEqual(found[(rf"Software\Classes\{scheme}\shell\open\command", "")], r'"$INSTDIR\yor.exe" --single-argument %1')
            self.assertIn(f"DeleteRegKey HKCU 'Software\\Classes\\{scheme}'", registration.nsis(self.names))
            self.assertIn(f"x-scheme-handler/{scheme};", (ROOT / "desktop/linux/yor.desktop").read_text())

    def test_linux_has_no_type_to_add_to_the_launcher(self):
        """xdg-settings, asked for the default browser, adds a missing one at the end of the file, in the last action's group, and
        takes the others there: Yor was then offered for no link."""
        types = next(l for l in (ROOT / "desktop/linux/yor.desktop").read_text().splitlines() if l.startswith("MimeType="))
        for name in ("text/html", *(f"x-scheme-handler/{each}" for each in ("http", "https", "about", "unknown"))):
            self.assertIn(name, types.removeprefix("MimeType=").split(";"))

    def test_one_whose_default_browser_was_cra_opens_yor(self):
        found = {(key, value): data for key, value, data in registration.cras()}
        for each in ("CraHTM", "CraPDF"):
            self.assertEqual(found[(rf"Software\Classes\{each}\shell\open\command", "")], r'"$INSTDIR\yor.exe" --single-argument %1')
            self.assertEqual(found[(rf"Software\Classes\{each}\Application", "ApplicationName")], "Yor")
            self.assertIn(f"DeleteRegKey HKCU 'Software\\Classes\\{each}'", registration.nsis(self.names))
            self.assertNotIn(each, str(registration.entries(self.names)))

    def test_the_programs_have_one_name_everywhere(self):
        programs = registration.yor_name().PROGRAMS
        packs = (ROOT / "scripts/build-chromium-windows.sh").read_text()
        for old, new in programs.items():
            self.assertIn(f'"{old}": "{new}"', packs)
        edits = registration.yor_name().EDITS
        for new in programs.values():
            self.assertTrue(any(new in text for _, _, text in edits), new)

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

    def test_chrome_never_shows_the_window_kept_for_another_profile(self):
        """A link of the History page asks Chrome for its window: Yor's comes to the front in its place."""
        text = (ROOT / "engine/chromium/apply-desktop.py").read_text(encoding="utf-8")
        for method in ("Activate", "Show", "ShowInactive"):
            self.assertRegex(text, rf'"void BrowserView::{method}\(\) {{\\n"\s+"  if \(BrowserWindowInterface\* front = [^\n]+\n\s+"    GetBrowserViewForBrowser\(front\)->{method}\(\);\\n    return;')

    def test_a_new_file_has_no_text_before(self):
        self.assertEqual(self.patches.hunks("--- /dev/null\n+++ b/x.cc\n@@ -0,0 +1 @@\n+one\n"), [("x.cc", "", "one\n")])

    def test_a_removed_file_is_refused(self):
        with self.assertRaises(ValueError):
            self.patches.hunks("--- a/x.cc\n+++ /dev/null\n@@ -1 +0,0 @@\n-one\n")

    def test_an_engines_id_changes_with_all_it_is_made_of(self):
        """Else a release takes an engine that another version of these files made."""
        made = (ROOT / "scripts/desktop-engine.sh").read_text().split("id() {")[1].split("}")[0]
        applied = (ROOT / "engine/chromium/apply-desktop.py").read_text()
        for module in re.findall(r"^import (\w+)  # noqa: E402$", applied, re.M):
            self.assertIn(f"engine/chromium/{module}.py", made)
        for header in ("yor_data_folder.h", "cra_engine_hooks.h"):
            self.assertIn(f"engine/chromium/hooks/{header}", made)

    def test_a_page_with_a_live_connection_is_not_frozen(self):
        edits = {file: (old, new) for file, old, new in self.patches.edits()}
        self.assertEqual(edits["content/public/browser/cra_live_connection.h"][0], "")
        self.assertIn("components/performance_manager/freezing/freezer.cc", edits)

    def test_the_security_fix_the_mac_has_is_in_both(self):
        files = {file for file, _, _ in self.patches.edits()}
        self.assertIn("third_party/blink/renderer/modules/xr/xr_camera_update_helper.cc", files)

    def test_the_browser_looks_for_its_profiles_where_it_puts_them(self):
        """Else the usual one is a stranger, and its windows aren't the pinned Yor's on the task bar."""
        edits = registration.yor_name().EDITS
        for file in ("chrome/install_static/user_data_dir.cc", "chrome/common/chrome_paths_win.cc"):
            text = "".join(new for name, _, new in edits if name == file)
            self.assertIn("YorDataFolder(", text)
            self.assertRegex(text, r'L"(\\\\)?Chromium"')

    def test_the_engines_menus_measure_what_the_interfaces_do(self):
        """A page's right click is Chrome's own menu: it has Menu.svelte's sizes and colours."""
        text = (ROOT / "engine/chromium/apply-desktop.py").read_text()
        menu = (ROOT / "desktop/ui/src/Menu.svelte").read_text()
        for css, engine in (("border-radius: 10px", "corner_radius = auxiliary_corner_radius = 10;"), ("height: 24px", "minimum_text_item_height = 24;"),
                            ("font-size: 13px", "gfx::Font::NORMAL, 13, gfx::Font::Weight::NORMAL"), ("light-dark(#2f7cf6, #2f6fe0)", "SkColorSetRGB(0x2F, 0x6F, 0xE0) : SkColorSetRGB(0x2F, 0x7C, 0xF6)"),
                            ("light-dark(#1c1c1e, #ececec)", "SkColorSetRGB(0xEC, 0xEC, 0xEC) : SkColorSetRGB(0x1C, 0x1C, 0x1E)")):
            self.assertIn(css, menu)
            self.assertIn(engine, text)

    def test_an_extensions_popup_has_the_panels_corners(self):
        text = (ROOT / "engine/chromium/apply-desktop.py").read_text()
        self.assertIn("border-radius: 12px", (ROOT / "desktop/ui/src/SiteControls.svelte").read_text())
        self.assertRegex(text, r'extension_popup\.cc", .*set_use_round_corners\(true\);.*set_corner_radius\(12\);')

    def test_yors_windows_can_be_see_through(self):
        """Else "Translucent sidebar" does nothing: Chrome's own windows on Windows are always opaque. It asks before the window's
        layout is made: g_is_cra, which looks for the window's view, would still say no."""
        edits = {file: new for file, _, new in load("glass_edits", "engine/chromium/glass_edits.py").edits()}
        window = edits["chrome/browser/ui/views/frame/browser_desktop_window_tree_host_win.cc"]
        self.assertIn("return views::DesktopWindowTreeHostWin::ShouldWindowContentsBeTransparent()", window)
        self.assertIn("cra_desktop::g_draws_buttons(browser_view_->browser())", window)

    def test_what_a_window_draws_goes_back_to_its_corner(self):
        """Resized with AltDrag, the window Chrome draws in was left off its corner, and no later resize put it back."""
        edits = [(old, new) for file, old, new in load("glass_edits", "engine/chromium/glass_edits.py").edits() if file == "ui/gl/child_window_win.cc"]
        self.assertEqual([("SWP_NOMOVE" in old, "SWP_NOMOVE" in new) for old, new in edits], [(True, False)])
        view = (ROOT / "engine/chromium/cra_desktop/cra_view.cc").read_text(encoding="utf-8")
        self.assertIn("PutSurfaceBack(widget);", view.split("void CraView::TellFrame() {")[1].split("\n}\n")[0])

    def test_windows_gives_the_picture_of_a_drag_back_before_the_next_window(self):
        """The next one may be another program's, which draws nothing itself."""
        edits = load("drag_edits", "engine/chromium/drag_edits.py")
        target = [(old, new) for file, old, new in edits.EDITS if file == edits.TARGET + ".cc"]
        back = [old for old, new in target if new.startswith("  CraShowDragImage(true);\n")]
        self.assertEqual(sorted(re.findall("we (moved out|dropped)", " ".join(back))), ["dropped", "moved out"])
        # Nobody has tried it on a real Windows: only when asked for.
        self.assertIn("!!BUILDFLAG(IS_LINUX)", (ROOT / "engine/chromium/cra_desktop/drag_picture.cc").read_text())

    def test_the_interface_and_the_engine_say_the_same_of_a_drag(self):
        """The row's id in a type's name, the edits' functions, and the verbs between them."""
        here = lambda path: (ROOT / path).read_text()  # noqa: E731
        picture, view, host = here("engine/chromium/cra_desktop/drag_picture.cc"), here("engine/chromium/cra_desktop/cra_view.cc"), here("desktop/ui/src/host.ts")
        self.assertEqual(re.search('kRow = "(.*)"', picture)[1], re.search('rowType = "(.*)"', here("desktop/ui/src/drop.ts"))[1])
        for verb in ("carry", "dragFrom"):
            self.assertIn(f'*verb == "{verb}"', view)
            self.assertIn(f'do: "{verb}"', host)
        told = re.search("interface DragTold {(.*)}", host)[1]
        self.assertEqual(set(re.findall(r"(\w+)\?:", told)), {"row", "link", "gone", "stays"})
        for name, text in (("row", picture), ("link", picture), ("gone", picture), ("stays", view)):
            self.assertRegex(text, f'"{name}"')
        self.assertIn('.Set("carries", CanHideDragPicture())', view)
        made = " ".join(new for _, _, new in load("drag_edits", "engine/chromium/drag_edits.py").EDITS)
        self.assertEqual(made.count("bool CraShowDragImage("), 2)
        self.assertIn("g_page_dragged_over)(content::WebContents* page, const ui::OSExchangeData* data)", here("engine/chromium/cra_desktop/cra_desktop_hooks.h"))
        self.assertEqual(made.count("g_page_dragged_over(web_contents_, nullptr)"), 2)

    def test_an_engine_is_another_with_other_drag_edits(self):
        self.assertIn("engine/chromium/drag_edits.py", (ROOT / "scripts/desktop-engine.sh").read_text())
        self.assertIn("+ drag_edits.EDITS +", (ROOT / "engine/chromium/apply-desktop.py").read_text())

    def test_a_raised_window_asks_again_whether_it_is_covered(self):
        """Else Yor opened behind another window stays blank once raised: Chromium asks 16 ms after the window becomes the active one,
        and Windows raises it only when its thread, busy opening, answers."""
        edits = (ROOT / "engine/chromium/apply-desktop.py").read_text(encoding="utf-8")
        self.assertRegex(edits, r"if \(!\(window_pos->flags & SWP_NOZORDER\)\) \{\\n\"\s+"
                                r"\"\s+::NotifyWinEvent\(EVENT_OBJECT_STATECHANGE, GetHWND\(\), OBJID_WINDOW, CHILDID_SELF\);")


class SafeBrowsingKey(unittest.TestCase):
    """Yor's Google key: for the lists of dangerous sites alone, and never in the repository."""

    def setUp(self):
        self.edits = load("safe_browsing_edits", "engine/chromium/safe_browsing_edits.py")

    def held(self, text):
        with tempfile.TemporaryDirectory() as folder:
            file = pathlib.Path(folder) / "key"
            if text is not None:
                file.write_text(text)
            return self.edits.key(file)

    def test_the_key_is_read_from_its_file(self):
        fake = "AIza" + "x" * 35
        self.assertEqual(self.held(fake + "\n"), fake)
        self.assertIn(f'return "{fake}";', self.edits.header(fake))
        self.assertEqual(self.held(None), "")

    def test_anything_else_in_the_file_stops_the_build_without_being_said(self):
        with self.assertRaises(SystemExit) as stop:
            self.held('secret"; evil')
        self.assertNotIn("secret", str(stop.exception))

    def test_only_safe_browsing_gets_it(self):
        self.assertTrue(all(name.startswith("components/safe_browsing/core/browser/db/") for name, _, new in self.edits.EDITS if "CraKey" in new or "cra_key" in new))
        scripts = [ROOT / "scripts" / f"build-chromium-{name}.sh" for name in ("linux", "windows")]
        self.assertFalse(any("google_api_key" in script.read_text() for script in scripts))

    def test_no_key_is_in_the_repository(self):
        found = subprocess.run(["git", "-C", str(ROOT), "grep", "-lE", "AIza[0-9A-Za-z_-]{35}", "--", "engine/chromium", "desktop", "scripts", "docs"],
                               capture_output=True, text=True)
        self.assertEqual(found.stdout, "")


if __name__ == "__main__":
    unittest.main()
