A beta of Yor for Linux and Windows, for testing. Yor was called Cra until alpha 4. Expect bugs, and keep your other browser. x86-64 only.

| System | File | Install |
|---|---|---|
| Windows 10 and 11 | `Yor-Setup-….exe` | open it; Windows warns about an unknown publisher, as it isn't signed: More info ▸ Run anyway |
| Debian, Ubuntu, Mint | `.deb` | `sudo apt install ./yor-browser_*.deb` |
| Fedora, openSUSE | `.rpm` | `sudo dnf install ./yor-browser-*.rpm` |
| Arch, Manjaro | `.pkg.tar.zst` | `sudo pacman -U yor-browser-*.pkg.tar.zst`; it asks to take `cra-browser` away: yes |
| Others | `.AppImage` | make it executable, then open it |
| Without installing for everyone | `yor-linux-x64.tar.zst` | unpack it and run `yor/install.sh` |

The next one: install it over this one. Your data stays, also when Yor is uninstalled, unless you tick the uninstaller's box. To import from another browser at any time: the ⋯ menu ▸ Import from Another Browser…. Yor says when it is out and, for the Windows installer, the AppImage and the folder, installs it by itself, from alpha 3 on.

New in this one:

- **Its name is Yor**, with a new icon, `yor://` addresses, and folders of its own. An installed Cra updates itself to it or is replaced by the installer, with your tabs, spaces, sign-ins, passwords and extensions. The files called `Cra-…` below are the same ones, for that update.
- An empty window: its search takes the clicks again after you clicked elsewhere, your pinned extensions are at the top right, and the sidebar's button is at the sidebar's foot.
- The bar under the address stays until the page has drawn something, and the address is in the middle of its bar.
- Easels: draw, write, paste pictures and keep a live piece of a page.
- Captures of a part of a page, of all of it, of an image, or framed for sharing.
- Reader, sites installed as apps, Notify Me when a page changes, and Cast in a tab's menu.
- Developer Mode for a site, with its bar, and containers with cookies of their own.
- Netflix and other protected videos: the module they need comes as Yor first starts, not hours later. On Linux, restart Yor once after that.
- A small window: the hidden sidebar no longer covers the search as it comes out, and the profile, theme and Boost panels stay in it.
- Ad blocking switched off for a site no longer holds back the page's first scripts.
- Extensions: their settings page, their side panels, and which sites they may read.
- Hover a folder or a favorite for its preview: mail, calendar and the next meeting.
- The sidebar on the right, the tabs' height and text size, dark websites, and a toolbar that hides.
- A download is renamed from its row and dragged out of the window; Share, Share Yor and the member card.
- Six icons for Yor, in Settings.
- Cra for Mac's latest work, up to 22 December.

Known gaps: Netflix plays on Linux; on Windows, and Disney+ on both, it is untried. Translation, the captures' editor, agents (MCP) and the see-through window aren't there yet.
Tell us what breaks in the issues.
