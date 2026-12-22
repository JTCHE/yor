#!/usr/bin/env python3
"""registration.py nsis OUT.nsh | check SRC: what makes Yor a browser in Windows' eyes, for this person alone (HKCU).

nsis writes the macros desktop/windows/yor.nsi installs and removes it with. check compares the names below with a Chromium
checkout: they must be those Chromium's own code looks up (chrome/installer/util/shell_util.cc) when it asks whether Yor is the
default browser and sends the person to Windows' Default apps, or it registers a second Yor beside this one. The names Yor
has of its own come from engine/chromium/yor_name.py, which puts them in yor.exe.

The entries have no suffix. Chromium adds ".<hash of the person's SID>" to a per-user install's, except to one that is already
registered without (GetInstallationSpecificSuffix, GetCurrentInstallationSuffix); this is that one. A Yor run from another
folder finds these names taken and gets its own. The AppUserModelID always has the suffix (GetBrowserModelId): $Suffix.

The person whose default browser was Cra, as Yor was called, chose the class CraHTM, and Windows lets no program change that. So where
Cra was, its two classes stay and open Yor (YorTakesCras)."""
import importlib.util
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]

CLASSES = r"Software\Classes"
CLIENTS = r"Software\Clients\StartMenuInternet"
APPLICATIONS = r"Software\RegisteredApplications"
APP_PATHS = r"Software\Microsoft\Windows\CurrentVersion\App Paths"
OPEN = r"\shell\open\command"
FILES = [".htm", ".html", ".mhtml", ".shtml", ".svg", ".xht", ".xhtml", ".webp"]
PROTOCOLS = ["http", "https", "irc", "mailto", "mms", "news", "nntp", "sms", "smsto", "snews", "tel", "urn", "webcal"]
# What Chromium writes once more when it is made the default browser, for old programs.
DEFAULT_FILES = [".htm", ".html", ".shtml", ".xht", ".xhtml"]
DEFAULT_PROTOCOLS = ["http", "https"]
HTML_ICON, PDF_ICON = 3, 4
# Not Chromium's: its own addresses (DesktopAddress), a shared Boost's link (SharedBoost.installScheme) and an easel's
# (EaselShareLink.installScheme), which are Cra's on the Mac too, and a page's in a named container (ContainerLink.scheme).
LINKS = {"yor": "Address", "cra-boost": "Boost", "cra-easel": "Easel", "ext+container": "Container"}

# What Windows starts when a notification left by a Cra that is closed is clicked: Chromium's notification_helper.exe, under the
# COM class of chrome.exe's (toast_activator_clsid; apply-desktop.py makes it Cra's own). Without it Chromium draws its own.
TOAST = "{635EFA70-08D6-4EC9-BD14-8A0FDE975159}"
HELPER = "notification_helper.exe"

ABOUT = "Access the Internet"
LONG_ABOUT = ("Yor is a web browser that runs webpages and applications with lightning speed. It's fast, stable, and easy to use. "
              "Browse the web more safely with malware and phishing protection built into Yor.")


def yor_name():
    spec = importlib.util.spec_from_file_location("yor_name", ROOT / "engine/chromium/yor_name.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


PROGRAM = yor_name().PROGRAMS["chrome.exe"]
EXE = "$INSTDIR\\" + PROGRAM


def names():
    """Yor's own, as yor.exe has them: name, app id, the two classes and their descriptions, and its App Paths key."""
    module = yor_name()
    ours = [new for file, _, new in module.EDITS if file == module.MODES]

    def one(pattern):
        found = [m[1] for new in ours if (m := re.fullmatch(pattern, new))]
        if len(found) != 1:
            sys.exit(f"registration.py: yor_name.py has no single {pattern}")
        return found[0]
    alias = [m[1] for file, _, new in module.EDITS if file.endswith("shell_util.cc") and (m := re.search(r'L"(\w+\.exe)"', new))]
    return {"name": one(r'\.base_app_name = L"(.+)", '), "id": one(r'\.base_app_id = L"(.+)", '),
            "html": one(r'L"(\w+HTM)"'), "html_about": one(r'L"(.+ HTML Document)"'),
            "pdf": one(r'L"(\w+PDF)"'), "pdf_about": one(r'L"(.+ PDF Document)"'), "alias": alias[0]}


def company():
    return re.search(r"^COMPANY_FULLNAME=(.+)$", (ROOT / "engine/chromium/branding/desktop/BRANDING").read_text(), re.M)[1]


def classes(n, html, pdf):
    """The two kinds of files and links, under these names."""
    out = []
    for prog, about, icon in ((html, n["html_about"], HTML_ICON), (pdf, n["pdf_about"], PDF_ICON)):
        key = rf"{CLASSES}\{prog}"
        out += [(key, "", about), (key, "AppUserModelId", n["id"] + "$Suffix"), (key + r"\DefaultIcon", "", f"{EXE},{icon}"),
                (key + OPEN, "", f'"{EXE}" --single-argument %1'),
                (key + r"\Application", "AppUserModelId", n["id"] + "$Suffix"), (key + r"\Application", "ApplicationIcon", f"{EXE},0"),
                (key + r"\Application", "ApplicationName", n["name"]), (key + r"\Application", "ApplicationDescription", ABOUT),
                (key + r"\Application", "ApplicationCompany", company())]
    return out


def cras():
    """Cra's two classes, opening Yor."""
    old = yor_name().OLD_CLASSES
    return classes(names(), old["html"], old["pdf"])


def entries(n):
    """(key, value name, value) under HKCU; $INSTDIR and $Suffix are the installer's."""
    exe = EXE
    out = classes(n, n["html"], n["pdf"])
    client = rf"{CLIENTS}\{n['name']}"
    can = client + r"\Capabilities"
    out += [(client, "", n["name"]), (client + OPEN, "", f'"{exe}"'), (client + r"\DefaultIcon", "", f"{exe},0"),
            (client + r"\InstallInfo", "ReinstallCommand", f'"{exe}" --make-default-browser'),
            (client + r"\InstallInfo", "HideIconsCommand", f'"{exe}" --hide-icons'),
            (client + r"\InstallInfo", "ShowIconsCommand", f'"{exe}" --show-icons'),
            (client + r"\InstallInfo", "IconsVisible", 1),
            (can, "ApplicationDescription", LONG_ABOUT), (can, "ApplicationIcon", f"{exe},0"), (can, "ApplicationName", n["name"]),
            (can + r"\Startmenu", "StartMenuInternet", n["name"])]
    out += [(can + r"\FileAssociations", ext, n["html"]) for ext in FILES] + [(can + r"\FileAssociations", ".pdf", n["pdf"])]
    out += [(can + r"\URLAssociations", each, n["html"]) for each in PROTOCOLS]
    out += [(rf"{APP_PATHS}\{n['alias']}", "", exe), (rf"{APP_PATHS}\{n['alias']}", "Path", "$INSTDIR")]
    out += [(rf"{CLASSES}\{ext}\OpenWithProgids", n["html"], "") for ext in FILES]
    out += [(rf"{CLASSES}\.pdf\OpenWithProgids", n["pdf"], "")]
    for scheme, what in LINKS.items():
        key = rf"{CLASSES}\{scheme}"
        out += [(key, "", f"URL:{n['name']} {what}"), (key, "URL Protocol", ""), (key + r"\DefaultIcon", "", f"{exe},0"), (key + OPEN, "", f'"{exe}" --single-argument %1')]
    server = rf"{CLASSES}\CLSID\{TOAST}\LocalServer32"
    out += [(server, "", rf'"$INSTDIR\{HELPER}"'), (server, "ServerExecutable", rf"$INSTDIR\{HELPER}")]
    # Last: Windows lists Yor once all of it is there.
    return out + [(APPLICATIONS, n["name"], can)]


def quoted(text):
    return "'" + text.replace("'", r"$\'") + "'"


def nsis(n):
    out = ["; Made by desktop/windows/registration.py."]
    for macro, values in (("YorRegister", entries(n)), ("YorTakesCras", cras())):
        out.append(f"!macro {macro}")
        for key, value, data in values:
            out.append(f"  WriteRegDWORD HKCU {quoted(key)} {quoted(value)} {data}" if isinstance(data, int) else f"  WriteRegStr HKCU {quoted(key)} {quoted(value)} {quoted(data)}")
        out.append("!macroend")
    # `suffix`: "", or the one Chromium gave itself. Only what opens the Yor being removed (un.Ours) goes.
    out += ["!macro YorUnregister suffix"]

    def ours(key, *lines):
        out.extend([f"  Push {quoted(key + OPEN)}", "  Call un.Ours", "  Pop $0", '  ${If} $0 == "1"', *("    " + line for line in lines), "  ${EndIf}"])

    def value_goes(key, value):
        return [f"DeleteRegValue HKCU {quoted(key)} {quoted(value)}", f"DeleteRegKey /ifempty HKCU {quoted(key)}"]
    client = rf"{CLIENTS}\{n['name']}${{suffix}}"
    # The class was the default for these to programs that ask the old way. Windows' own choice (UserChoice) falls back by itself.
    lines = []
    for ext in DEFAULT_FILES:
        key = rf"{CLASSES}\{ext}"
        lines += [f"ReadRegStr $1 HKCU {quoted(key)} ''", f"${{If}} $1 == {quoted(n['html'] + '${suffix}')}", f"  DeleteRegValue HKCU {quoted(key)} ''", "${EndIf}"]
    for prog, exts in ((n["html"], FILES), (n["pdf"], [".pdf"])):
        gone = [line for ext in exts for line in value_goes(rf"{CLASSES}\{ext}\OpenWithProgids", prog + "${suffix}") + [f"DeleteRegKey /ifempty HKCU {quoted(CLASSES + chr(92) + ext)}"]]
        ours(rf"{CLASSES}\{prog}${{suffix}}", *(lines if prog == n["html"] else []), *gone, f"DeleteRegKey HKCU {quoted(CLASSES + chr(92) + prog + '${suffix}')}")
    ours(client, f"DeleteRegValue HKCU {quoted(APPLICATIONS)} {quoted(n['name'] + '${suffix}')}", f"ReadRegStr $1 HKCU {quoted(CLIENTS)} ''",
         f"${{If}} $1 == {quoted(n['name'] + '${suffix}')}", f"  DeleteRegValue HKCU {quoted(CLIENTS)} ''", "${EndIf}", f"DeleteRegKey HKCU {quoted(client)}")
    out += ["!macroend", "!macro YorUnregisterDefaults"]
    # Where Cra was. A program's class that is gone leaves Windows to ask the person for another browser.
    old = yor_name().OLD_CLASSES
    for prog, exts in ((old["html"], FILES), (old["pdf"], [".pdf"])):
        ours(rf"{CLASSES}\{prog}", *[f"DeleteRegValue HKCU {quoted(CLASSES + chr(92) + ext + chr(92) + 'OpenWithProgids')} {quoted(prog)}" for ext in exts], f"DeleteRegKey HKCU {quoted(CLASSES + chr(92) + prog)}")
    for each in DEFAULT_PROTOCOLS:
        key = rf"{CLASSES}\{each}"
        ours(key, f"DeleteRegKey HKCU {quoted(key + chr(92) + 'shell')}", f"DeleteRegKey HKCU {quoted(key + chr(92) + 'DefaultIcon')}",
             f"DeleteRegValue HKCU {quoted(key)} 'URL Protocol'", f"DeleteRegKey /ifempty HKCU {quoted(key)}")
    for scheme in LINKS:
        key = rf"{CLASSES}\{scheme}"
        ours(key, f"DeleteRegKey HKCU {quoted(key)}")
    toast = rf"{CLASSES}\CLSID\{TOAST}"
    out += [f"  ReadRegStr $1 HKCU {quoted(toast + chr(92) + 'LocalServer32')} 'ServerExecutable'", rf'  ${{If}} $1 == "$INSTDIR\{HELPER}"', f"    DeleteRegKey HKCU {quoted(toast)}", "  ${EndIf}"]
    alias = rf"{APP_PATHS}\{n['alias']}"
    out += [f"  ReadRegStr $1 HKCU {quoted(alias)} ''", f'  ${{If}} $1 == "{EXE}"', f"    DeleteRegKey HKCU {quoted(alias)}", "  ${EndIf}", "!macroend",
            f"!define YOR_NAME {quoted(n['name'])}", f"!define YOR_APP_ID {quoted(n['id'])}", f"!define YOR_TOAST {quoted(TOAST)}", f"!define YOR_ABOUT {quoted(ABOUT)}", f"!define YOR_COMPANY {quoted(company())}", f"!define YOR_EXE {quoted(PROGRAM)}"]
    return "\n".join(out) + "\n"


def differences(src):
    """What Chromium's code says otherwise."""
    header = (src / "chrome/installer/util/shell_util.h").read_text()
    code = (src / "chrome/installer/util/shell_util.cc").read_text()
    icons = (src / "chrome/common/chrome_icon_resources_win.h").read_text().split("#else")[1]
    wrong = []

    def same(what, theirs, ours):
        if theirs != ours:
            wrong.append(f"{what}: Chromium has {theirs}, registration.py {ours}")

    def listed(name):
        found = re.search(rf"{name}\s*=(.*?);", header, re.S)
        return re.findall(r'L"([^"]+)"', found[1]) if found else None
    same("files", listed("kPotentialFileAssociations"), FILES)
    same("files of the default browser", listed("kDefaultFileAssociations"), DEFAULT_FILES)
    same("protocols", listed("kPotentialProtocolAssociations"), PROTOCOLS)
    same("protocols of the default browser", listed("kBrowserProtocolAssociations"), DEFAULT_PROTOCOLS)
    for name, ours in {"kRegStartMenuInternet": CLIENTS, "kRegClasses": CLASSES, "kRegRegisteredApplications": APPLICATIONS, "kAppPathsRegistryKey": APP_PATHS,
                       "kAppPathsRegistryPathName": "Path", "kRegShellOpen": OPEN, "kRegDefaultIcon": r"\DefaultIcon", "kRegApplication": r"\Application",
                       "kRegAppUserModelId": "AppUserModelId", "kRegApplicationDescription": "ApplicationDescription", "kRegApplicationName": "ApplicationName",
                       "kRegApplicationIcon": "ApplicationIcon", "kRegApplicationCompany": "ApplicationCompany", "kRegOpenWithProgids": "OpenWithProgids",
                       "kRegUrlProtocol": "URL Protocol"}.items():
        found = re.search(rf"ShellUtil::{name}\s*=(.*?);", code, re.S)
        same(name, "".join(re.findall(r'L"([^"]*)"', found[1])).replace("\\\\", "\\") if found else None, ours)
    for name, ours in {"kHtmlDocIndex": HTML_ICON, "kPDFDocIndex": PDF_ICON}.items():
        found = re.search(rf"{name} = (\d+)", icons)
        same(name, int(found[1]) if found else None, ours)
    modes = (src / "chrome/install_static/chromium_install_modes.h").read_text()
    for file, theirs, ours in yor_name().EDITS:
        if file == yor_name().MODES:
            modes = modes.replace(theirs, ours)
    found = re.search(r"toast_activator_clsid = \{(.*?)\}\}", modes, re.S)
    parts = re.findall(r"0x([0-9A-Fa-f]+)", found[1]) if found else []
    same("the notifications' class", "{%s-%s-%s-%s-%s}" % (*parts[:3], "".join(parts[3:5]), "".join(parts[5:])) if len(parts) == 11 else None, TOAST)
    # The value names written out in the code.
    for each in ("InstallInfo", "ReinstallCommand", "HideIconsCommand", "ShowIconsCommand", "IconsVisible", "Capabilities", "Startmenu", "StartMenuInternet",
                 "FileAssociations", "URLAssociations"):
        if not re.search(rf'L"(?:\\\\)?{each}"', code):
            wrong.append(f"{each}: not in shell_util.cc")
    return wrong


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ("nsis", "check"):
        sys.exit(__doc__)
    if sys.argv[1] == "nsis":
        pathlib.Path(sys.argv[2]).write_text(nsis(names()))
    elif wrong := differences(pathlib.Path(sys.argv[2])):
        sys.exit("registration.py: Chromium's names changed:\n  " + "\n  ".join(wrong))


if __name__ == "__main__":
    main()
