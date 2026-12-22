An alpha of Cra for Linux and Windows, for testing. Expect bugs, and keep your other browser. x86-64 only.

| System | File | Install |
|---|---|---|
| Windows 10 and 11 | `Cra-Setup-….exe` | open it; Windows warns about an unknown publisher, as it isn't signed: More info ▸ Run anyway |
| Debian, Ubuntu, Mint | `.deb` | `sudo apt install ./cra-browser_*.deb` |
| Fedora, openSUSE | `.rpm` | `sudo dnf install ./cra-browser-*.rpm` |
| Arch, Manjaro | `.pkg.tar.zst` | `sudo pacman -U cra-browser-*.pkg.tar.zst` |
| Others | `.AppImage` | make it executable, then open it |
| Without installing for everyone | `cra-linux-x64.tar.zst` | unpack it and run `cra/install.sh` |

There are no automatic updates yet: install the next one over this one. Your data stays.

New in this one:

- Windows: the window has Windows' own buttons, at the top right, and a strip to move it by.
- Cra opens again after it ended without quitting. Alpha 1 could close by itself at every start from then on; if yours does, installing this one is enough.
- The Library no longer ends Cra when Windows doesn't say where Downloads is, and files kept only in OneDrive aren't opened to list them.
- Boosts, pictures and videos in the Library, live folders (GitHub, GitLab, Jira, Azure DevOps, RSS), a home page, and more settings.
- Import from Arc and Chromium on Windows.
- The address is in the sidebar or above the page, never both. Hiding the sidebar lays the page out once instead of at each step.
- Chromium's fix for CVE-2026-141848.

Known gaps: on a Windows PC, a click on the button that hides the sidebar may end Cra (Ctrl+S does the same without it). Zen's spaces may not all come
over. Netflix and other protected streaming are untried. Easels, captures and the reader aren't there yet. Tell us what breaks in the issues.
