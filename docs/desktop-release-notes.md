An alpha of Cra for Linux and Windows, for testing. Expect bugs, and keep your other browser. x86-64 only.

| System | File | Install |
|---|---|---|
| Windows 10 and 11 | `Cra-Setup-….exe` | open it; Windows warns about an unknown publisher, as it isn't signed: More info ▸ Run anyway |
| Debian, Ubuntu, Mint | `.deb` | `sudo apt install ./cra-browser_*.deb` |
| Fedora, openSUSE | `.rpm` | `sudo dnf install ./cra-browser-*.rpm` |
| Arch, Manjaro | `.pkg.tar.zst` | `sudo pacman -U cra-browser-*.pkg.tar.zst` |
| Others | `.AppImage` | make it executable, then open it |
| Without installing for everyone | `cra-linux-x64.tar.zst` | unpack it and run `cra/install.sh` |

The next one: install it over this one. Your data stays, also when Cra is uninstalled, unless you tick the uninstaller's box. To import from another browser at any time: the ⋯ menu ▸ Import from Another Browser…. Cra says when it is out and, for the Windows installer, the AppImage and the folder, installs it by itself once releases are signed.

New in this one:

- Windows: the window has Windows' own buttons, at the top right, and its top moves it. The address is in the sidebar or above the page, never both.
- Cra opens again after it ended without quitting. Alpha 1 could close by itself at every start from then on; if yours does, installing this one is enough.
- The Library no longer ends Cra when Windows doesn't say where Downloads is, and files kept only in OneDrive aren't opened to list them.
- Hiding the sidebar is smoother. Hidden, it comes out sooner at the window's edge, and is seen until it has slid back.
- Pages: Arc's right-click menu, "Leave site?" before a tab goes, pop-ups held back, find in page, the link's address under the pointer, Back's history, and a question before another program opens.
- Sidebar: pick several tabs with Ctrl and Shift, whole menus for tabs, folders, splits and groups, groups' colours, Ctrl+Z.
- Boosts, pictures and videos in the Library, live folders (GitHub, GitLab, Jira, Azure DevOps, RSS), a home page, and more settings.
- Import from Arc and Chromium on Windows. Zen and Firefox: the profile in use is the one read, and Cra says when Zen's spaces can't be.
- Links and pages among the downloads open in Cra.
- Fewer calls to Google when nothing is asked, by the Mac's own patches.
- A ⋯ menu with Settings, the Library, extensions and new windows; with the address above the page it is at the end of its bar, before Windows' buttons.
- The original Cra's work up to 22 December: new space icons, less memory for the block lists, fewer writes to the disk.
- Chromium's fix for CVE-2026-141848.

Known gaps: Netflix and other protected streaming are untried. Easels, captures, the reader, automatic updates and saving passwords aren't there yet.
The interface is in English only. Tell us what breaks in the issues.
