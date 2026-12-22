A beta of Yor for Linux and Windows, for testing. Yor was called Cra until alpha 4. Expect bugs, and keep your other browser. x86-64 only.

| System | File | Install |
|---|---|---|
| Windows 10 and 11 | `Yor-Setup-….exe` | open it; Windows warns about an unknown publisher, as it isn't signed: More info ▸ Run anyway |
| Debian, Ubuntu, Mint | `.deb` | `sudo apt install ./yor-browser_*.deb` |
| Fedora, openSUSE | `.rpm` | `sudo dnf install ./yor-browser-*.rpm` |
| Arch, Manjaro | `.pkg.tar.zst` | `sudo pacman -U yor-browser-*.pkg.tar.zst`; it asks to take `cra-browser` away: yes |
| Others | `.AppImage` | make it executable, then open it |
| Without installing for everyone | `yor-linux-x64.tar.zst` | unpack it and run `yor/install.sh` |

From an alpha: install it over yours. Your data stays, also when Yor is uninstalled, unless you tick the uninstaller's box. To import from another browser at any time: the ⋯ menu ▸ Import from Another Browser…. Yor says when a version is out. The Windows installer's copy, the AppImage and the folder install it by themselves; the `.deb`, `.rpm` and Arch packages on a click, with your password.

New in this one:

- **Its name is Yor**, with a new icon, `yor://` addresses, and folders of its own. An installed Cra becomes Yor by its own update or by the installer, with your tabs, spaces, sign-ins, passwords and extensions. The files called `Cra-…` below are the same ones, for that update.
- **Copy and paste**: Ctrl+C and Ctrl+V reach the page again after a click in the sidebar or a quick Ctrl+Tab.
- **Page translation**, on your computer with Mozilla's models: nothing of the page is sent anywhere. A language is downloaded once, after asking.
- **Two windows**: the mouse in one no longer lights things up in the page of the other.
- **A see-through window**, on Windows 11 and KDE, off at first: Settings ▸ Design.
- **An editor for captures**: arrows, shapes, text, drawing, colours, and undo.
- **Little Window from any application**, with one shortcut for the whole computer.
- **Agents**: Claude, Cursor and others can drive Yor through MCP once you allow it. Off at first: Settings ▸ AI.
- The bar above the page follows a site that changes its colour, and the zoom is shown with Ctrl and the wheel too.
- Settings, the import and the first launch have windows of their own.
- Extensions: their pop-ups under their own button, and native messaging. Live folders take a plugin of yours, and show a pull request's card.
- A player with artwork, calls in a window of their own, and the shared tab ringed in yellow.
- Ctrl+Shift+T brings a Peek back with its history, and moving a tab to a space on another profile asks first.
- Power saving, a Performance page, downloads counted on the icon, and spaces in its menu.
- Cra for Mac's latest work, up to 22 December.

Known gaps: the Windows installer isn't signed, there is no ARM version, there are no AI features, and Chromium's own speech recognition is off, as it would fetch its models from Google. Don't count on a warning before a known phishing site: Safe Browsing's lists need a Google key Yor doesn't have yet. Netflix plays on Linux; on Windows, and Disney+ on both, it is untried.
Tell us what breaks in the issues, or on [Discord](https://discord.gg/dT5fgt6yVk).
