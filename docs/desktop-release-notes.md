A beta of Yor for Linux and Windows, for testing. Yor was called Cra until alpha 4. Expect bugs, and keep your other browser. x86-64 only.

| System | File | Install |
|---|---|---|
| Windows 10 and 11 | `Yor-Setup-….exe` | open it; Windows warns about an unknown publisher, as it isn't signed: More info ▸ Run anyway |
| Debian, Ubuntu, Mint | `.deb` | `sudo apt install ./yor-browser_*.deb` |
| Fedora, openSUSE | `.rpm` | `sudo dnf install ./yor-browser-*.rpm` |
| Arch, Manjaro | `.pkg.tar.zst` | `sudo pacman -U yor-browser-*.pkg.tar.zst`; it asks to take `cra-browser` away: yes |
| Others | `.AppImage` | make it executable, then open it |
| Without installing for everyone | `yor-linux-x64.tar.zst` | unpack it and run `yor/install.sh` |

From an older version: install it over yours. Your data stays, also when Yor is uninstalled, unless you tick the uninstaller's box. To import from another browser at any time: the ⋯ menu ▸ Import from Another Browser…. Yor says when a version is out. The Windows installer's copy, the AppImage and the folder install it by themselves; the `.deb`, `.rpm` and Arch packages on a click, with your password.

New in this one, for those who have beta 2:

- **It looks more like Arc and Cra on the Mac.** The sidebar, the page bar, the command bar, the menus, the messages, the + menu, Media and the tab switcher are drawn again after the Mac's. Dragging a tab shows where it lands: favorites make room, and the list it goes to is shaded.
- **Sway, i3 and Hyprland.** Little Windows, Picture in Picture and Settings float where they belong instead of taking a tile. Yor asks the desktop itself; there is nothing to add to your configuration. Reported by [Sylvain Reynaud](https://github.com/sylvain-reynaud). [How it works, and other tiling desktops](https://yorbrowser.com/tiling).
- **Cra's latest changes are in**: a shortcut of its own for a pinned tab or a favorite, emoji found by a keyword, previews in the Library, captures saved to the Library, a Library button when a download lands with the sidebar hidden, your own ad block filters, "Host equals" in Air Traffic Control.
- **More of the Mac's menus.** The ⋯ menu has them all, Edit included, and every shortcut says what it does in Settings. Hold Ctrl over New Tab to paste and go.
- **Netflix on Linux**, for those who had Cra: the first start after its folder became Yor's played no protected video (error M7701-1003). It does now. When Yor has to restart for such videos, it says so for 15 seconds instead of a glimpse.
- **Fixed:** the sidebar comes back by itself if it crashes, a damaged file is restored from its copy, changes are saved within 10 seconds however busy Yor is, and shortcuts work on a page that crashed.

[What beta 2 brought](https://github.com/yorbrowser/yor/releases/tag/desktop-v0.1.0-beta.2).

Known gaps: the Windows installer isn't signed, there is no ARM version, there are no AI features, and Chromium's own speech recognition is off, as it would fetch its models from Google. Don't count on a warning before a known phishing site: Safe Browsing's lists need a Google key Yor doesn't have yet. Netflix plays on Linux; on Windows, and Disney+ on both, it is untried.
Tell us what breaks in the issues, or on [Discord](https://discord.gg/dT5fgt6yVk).
