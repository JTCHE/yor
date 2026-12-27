Yor 1.0.1, for Linux and Windows, on x86-64: mostly your privacy, tabs that give their memory back, and Cra's changes up to December 26.

| System | File | Install |
|---|---|---|
| Windows 10 and 11 | `Yor-Setup-….exe` | open it; Windows warns about an unknown publisher, as it isn't signed: More info ▸ Run anyway |
| Debian, Ubuntu, Mint | `.deb` | `sudo apt install ./yor-browser_*.deb` |
| Fedora, openSUSE | `.rpm` | `sudo dnf install ./yor-browser-*.rpm` |
| Arch, Manjaro | `.pkg.tar.zst` | `sudo pacman -U yor-browser-*.pkg.tar.zst`; it asks to take `cra-browser` away: yes |
| Others | `.AppImage` | make it executable, then open it |
| Without installing for everyone | `yor-linux-x64.tar.zst` | unpack it and run `yor/install.sh` |

From an older version: install it over yours. Your data stays, also when Yor is uninstalled, unless you tick the uninstaller's box. To import from another browser at any time: the ⋯ menu ▸ Import from Another Browser…. Yor says when a version is out. The Windows installer's copy, the AppImage and the folder install it by themselves; the `.deb`, `.rpm` and Arch packages on a click, with your password.

New in this one:

- **Deleted history is deleted everywhere.** What you, or an extension, delete from Chromium's history also leaves the command bar, the suggestions and the archive.
- **Locked spaces.** A space locked in Cra on a Mac shows a lock here too, and none of its tabs. It opens with your computer's password.
- **A damaged sidebar comes back.** Yor restores the last good one, and asks whether to keep it or start fresh.
- **No remote control of your everyday browser.** Another program can no longer start Yor with Chromium's debugging port on the profile you use.
- **Memory.** Hidden tabs give theirs back together, as they should.
- **Dark sites.** Sites with a dark theme of their own, like LinkedIn and Gmail, no longer flicker between light and dark.
- **The sidebar.** Hold what you drag over a closed folder and it opens. Alt-click a favorite to open it beside the page. Drag pinned extensions into order. An Air Traffic Control route takes several addresses.
- **Video.** Drag the small window past the screen's edge to tuck it away, if you turn it on in Settings ▸ Tabs & Links ▸ Behavior (not under Wayland).
- **Extensions** see your tabs in the sidebar's order. If your graphics card gives up, Yor offers to restart.
- **Small things.** The update card no longer pops in over and over, and the address you are typing stays when the page behind changes.

[What 1.0.0 brought](https://github.com/yorbrowser/yor/releases/tag/desktop-v1.0.0).

Known gaps: the Windows installer isn't signed, there is no ARM version, there are no AI features, a space can't be locked from Yor yet, and Chromium's own speech recognition is off, as it would fetch its models from Google. Netflix plays on Linux; on Windows, and Disney+ on both, it is untried.
Tell us what breaks in the issues, or on [Discord](https://discord.gg/dT5fgt6yVk).
