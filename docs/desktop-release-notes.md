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

Known gaps: Netflix and other protected streaming are untried, Boosts, Easels, live folders and the home page are for the next alpha, and the
Windows version has been tried on a compatibility layer more than on real PCs: tell us what breaks in the issues.
