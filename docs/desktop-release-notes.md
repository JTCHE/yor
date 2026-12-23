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

New in this one, for those who have beta 1:

- **Extension pop-ups are whole** with the sidebar on the left. One wider than the sidebar was cut, or didn't show at all. Found by [Sylvain Reynaud](https://github.com/sylvain-reynaud).
- **Google's own AI extensions are gone.** Chromium brings three (Gemini in Chrome, AI Mode and its side panel), and Gemini's was running in beta 1. Pointed out by [JTCHE](https://github.com/JTCHE).
- **Linux: making Yor the default browser keeps its launcher whole.** Yor could stop being offered for links after it. Found by Sylvain Reynaud too.

Beta 1 brought the name Yor, page translation on your computer, the capture editor and much more: [what was in it](https://github.com/yorbrowser/yor/releases/tag/desktop-v0.1.0-beta.1).

Known gaps: the Windows installer isn't signed, there is no ARM version, there are no AI features, and Chromium's own speech recognition is off, as it would fetch its models from Google. Don't count on a warning before a known phishing site: Safe Browsing's lists need a Google key Yor doesn't have yet. Netflix plays on Linux; on Windows, and Disney+ on both, it is untried.
Tell us what breaks in the issues, or on [Discord](https://discord.gg/dT5fgt6yVk).
