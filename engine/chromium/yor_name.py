"""Chrome's text where it names the program and the product, with Yor's, for apply-desktop.py: (file, Chrome's text exactly once, Yor's).

On Windows the browser is yor.exe, its helper for web apps' shortcuts yor_proxy.exe and the one for their files yor_pwa_launcher.exe.
ninja still makes chrome.exe, chrome_proxy.exe and chrome_pwa_launcher.exe (PROGRAMS); scripts/build-chromium-windows.sh names them as it
packs them. chrome.dll, chrome_elf.dll, chrome_wer.dll and notification_helper.exe keep Chrome's names: nobody meets them, and what loads
them has the names compiled in several places. Linux's constant stays "chrome": it is only part of the names of web apps' launchers,
which people already have.

A Windows browser that was Cra's default one still is: Windows keeps the class the person chose (CraHTM, CraPDF), which no program
may change, so those two stay registered beside Yor's, open Yor, and count as Yor's own (desktop/windows/registration.py)."""
import pathlib
import re

import mac_patches

HERE = pathlib.Path(__file__).resolve().parent

PROGRAMS = {"chrome.exe": "yor.exe", "chrome_proxy.exe": "yor_proxy.exe", "chrome_pwa_launcher.exe": "yor_pwa_launcher.exe"}
OLD_CLASSES = {"html": "CraHTM", "pdf": "CraPDF"}

MODES = "chrome/install_static/chromium_install_modes.h"
CONSTANTS = "chrome/common/chrome_constants.cc"
UTIL = "chrome/installer/util/"

# The mark in the header Chrome's own pages share (settings, history, downloads), in one colour (the Mac's patch, #2865): its pages as the
# patch has them, and Yor's drawing in place of Cra's.
IMAGES = "ui/webui/resources/images/"
PAGES = mac_patches.hunks((HERE / "patches/cra-page-logo.patch").read_text().partition(f"diff --git a/{IMAGES}chrome_logo_dark.svg")[0])


def marks() -> dict[str, bytes]:
    """Yor's mark on a dark header and on a light one, by their place in Chromium."""
    shapes = "".join(f"<path{d}/>" for d in re.findall(r' d="[^"]+"', (HERE.parents[1] / "desktop/brand/yor-mark-mono.svg").read_text()))
    # Its shape has 5 to 59 across and 1 to 61 down: as tall as Chrome's own.
    return {IMAGES + name: f'<svg width="24" height="24" viewBox="0 0 64 64" fill="{colour}" xmlns="http://www.w3.org/2000/svg">{shapes}</svg>\n'.encode()
            for name, colour in (("chrome_logo_dark.svg", "#fff"), ("cra_logo_light.svg", "#000"))}


EDITS = PAGES + [
    # Programs.
    (CONSTANTS, '#if BUILDFLAG(IS_WIN)\nconst base::FilePath::CharType kBrowserProcessExecutableName[] =\n    FPL("chrome.exe");\n'
     'const base::FilePath::CharType kHelperProcessExecutableName[] =\n    FPL("chrome.exe");\n',
     '#if BUILDFLAG(IS_WIN)\nconst base::FilePath::CharType kBrowserProcessExecutableName[] =\n    FPL("yor.exe");\n'
     'const base::FilePath::CharType kHelperProcessExecutableName[] =\n    FPL("yor.exe");\n'),
    (CONSTANTS, '#if BUILDFLAG(IS_WIN)\nconst base::FilePath::CharType kBrowserProcessExecutablePath[] =\n    FPL("chrome.exe");\n'
     'const base::FilePath::CharType kHelperProcessExecutablePath[] =\n    FPL("chrome.exe");\n',
     '#if BUILDFLAG(IS_WIN)\nconst base::FilePath::CharType kBrowserProcessExecutablePath[] =\n    FPL("yor.exe");\n'
     'const base::FilePath::CharType kHelperProcessExecutablePath[] =\n    FPL("yor.exe");\n'),
    (UTIL + "util_constants.h", 'kChromeExe[] = L"chrome.exe";', 'kChromeExe[] = L"yor.exe";'),
    (UTIL + "util_constants.h", 'kChromeProxyExe[] = L"chrome_proxy.exe";', 'kChromeProxyExe[] = L"yor_proxy.exe";'),
    ("chrome/chrome_proxy/chrome_proxy_main_win.cc", 'FILE_PATH_LITERAL("chrome.exe")', 'FILE_PATH_LITERAL("yor.exe")'),
    ("chrome/chrome_proxy/chrome_proxy_main_win.cc", 'FILE_PATH_LITERAL("chrome_proxy.exe")', 'FILE_PATH_LITERAL("yor_proxy.exe")'),
    ("chrome/browser/shortcuts/platform_util_win.cc", 'FILE_PATH_LITERAL("chrome_proxy.exe")', 'FILE_PATH_LITERAL("yor_proxy.exe")'),
    ("chrome/browser/ui/omnibox/omnibox_everywhere/omnibox_everywhere_shortcut_win.cc", 'FILE_PATH_LITERAL("chrome_proxy.exe")', 'FILE_PATH_LITERAL("yor_proxy.exe")'),
    ("chrome/browser/web_applications/chrome_pwa_launcher/chrome_pwa_launcher_util.cc", 'L"chrome_pwa_launcher.exe"', 'L"yor_pwa_launcher.exe"'),
    ("chrome/installer/launcher_support/chrome_launcher_support.cc", 'kChromeExe[] = L"chrome.exe";', 'kChromeExe[] = L"yor.exe";'),
    ("components/tracing/common/etw_stack_sampling_win.cc", '{L"chrome.exe", base::DIR_EXE}', '{L"yor.exe", base::DIR_EXE}'),
    ("chrome/browser/safe_browsing/incident_reporting/binary_integrity_analyzer_win.cc", 'FILE_PATH_LITERAL("chrome.exe")', 'FILE_PATH_LITERAL("yor.exe")'),
    ("chrome/app/chrome_exe.ver", "INTERNAL_NAME=chrome_exe\nORIGINAL_FILENAME=chrome.exe", "INTERNAL_NAME=yor_exe\nORIGINAL_FILENAME=yor.exe"),
    ("chrome/chrome_proxy/chrome_proxy.ver", "ORIGINAL_FILENAME=chrome_proxy.exe", "ORIGINAL_FILENAME=yor_proxy.exe"),
    ("chrome/browser/web_applications/chrome_pwa_launcher/chrome_pwa_launcher.ver", "ORIGINAL_FILENAME=chrome_pwa_launcher.exe", "ORIGINAL_FILENAME=yor_pwa_launcher.exe"),

    # Windows' registry, the task bar and the default browser's list, so an installed Chromium keeps its own.
    (MODES, 'kProductPathName[] = L"Chromium";', 'kProductPathName[] = L"Yor";'),
    (MODES, '.base_app_name = L"Chromium", ', '.base_app_name = L"Yor", '),
    (MODES, '.base_app_id = L"Chromium", ', '.base_app_id = L"Yor", '),
    (MODES, 'L"ChromiumHTM"', 'L"YorHTM"'),
    (MODES, 'L"Chromium HTML Document"', 'L"Yor HTML Document"'),
    (MODES, 'L"ChromiumPDF"', 'L"YorPDF"'),
    (MODES, 'L"Chromium PDF Document"', 'L"Yor PDF Document"'),
    # These two are the ones Cra had: Yor takes its place.
    (MODES, 'L"{7D2B3E1D-D096-4594-9D8F-A6667F12E0AC}"', 'L"{B2F3C0D4-6C0E-4B0B-9E57-0C1B5C3F7A21}"'),
    # A clicked notification's own COM class. The elevation and tracing services' stay Chromium's: a per-person install doesn't register them.
    (MODES, "{0x635EFA6F,", "{0x635EFA70,"),
    # No chromium:// links of its own: they are an installed Chromium's. And Win+R's "chrome" stays Chrome's: Yor's is "yor".
    (MODES, '.direct_launch_url_scheme = "chromium",', '.direct_launch_url_scheme = "",'),
    (UTIL + "shell_util.cc", "                    chrome_exe.BaseName().value()});\n", '                    L"yor.exe"});\n'),
    # Cra's classes are Yor's. They have no suffix (registration.py), but for a Cra that ran from two folders.
    (UTIL + "shell_util.cc", "    if (browser_prog_id.compare(current_app) == 0 ||\n",
     '    if (base::StartsWith(current_app.get(), is_pdf ? L"CraPDF" : L"CraHTM", base::CompareCase::INSENSITIVE_ASCII)) {\n      continue;\n    }\n'
     "    if (browser_prog_id.compare(current_app) == 0 ||\n"),

    # The data's folder, %LOCALAPPDATA%\\Yor\\Chromium beside the shell's own files, or CRA_DATA_DIR's (install.cc has Linux's). yor.exe
    # needs it before chrome.dll is there.
    ("chrome/install_static/BUILD.gn", '      sources += [ "chromium_install_modes.h" ]\n', '      sources += [ "chromium_install_modes.h", "yor_data_folder.h" ]\n'),
    ("chrome/install_static/yor_data_folder.h", "", (HERE / "hooks/yor_data_folder.h").read_text()),
    ("chrome/install_static/user_data_dir.cc", '#include "chrome/install_static/policy_path_parser.h"\n',
     '#include "chrome/install_static/policy_path_parser.h"\n#include "chrome/install_static/yor_data_folder.h"\n'),
    ("chrome/install_static/user_data_dir.cc", "  // This environment variable should be set on Windows Vista and later\n",
     "  if (std::wstring data = GetEnvironmentString(L\"CRA_DATA_DIR\"); !data.empty()) {\n"
     "    *result = data + L\"\\\\Chromium\";\n    return true;\n  }\n\n"
     "  // This environment variable should be set on Windows Vista and later\n"),
    ("chrome/install_static/user_data_dir.cc", "  if ((*result)[result->length() - 1] != L'\\\\')\n    result->push_back(L'\\\\');\n"
     "  AppendChromeInstallSubDirectory(mode, true /* include_suffix */, result);\n  result->push_back(L'\\\\');\n  result->append(L\"User Data\");\n",
     "  *result = YorDataFolder(*result);\n  result->append(L\"\\\\Chromium\");\n"),
    # The same folder where the browser asks whether a profile is the usual one: a window of any other has the profile's name in its
    # AppUserModelID, and the task bar showed it beside the pinned Yor.
    ("chrome/common/chrome_paths_win.cc", '#include "chrome/install_static/install_util.h"\n',
     '#include "chrome/install_static/install_util.h"\n#include "chrome/install_static/yor_data_folder.h"\n'),
    ("chrome/common/chrome_paths_win.cc", "  if (!base::PathService::Get(base::DIR_LOCAL_APP_DATA, result))\n    return false;\n"
     "  *result = result->Append(install_static::GetChromeInstallSubDirectory());\n  *result = result->Append(chrome::kUserDataDirname);\n",
     "  if (!base::PathService::Get(base::DIR_LOCAL_APP_DATA, result))\n    return false;\n"
     "  *result = base::FilePath(install_static::YorDataFolder(result->value())).Append(L\"Chromium\");\n"),
]
