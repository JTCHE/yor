<p align="center">
  <a href="https://yorbrowser.com">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="brand/yor/readme-hero-dark.png">
      <img src="brand/yor/readme-hero-light.png" alt="Yor, an Arc-like browser for Windows and Linux" width="820">
    </picture>
  </a>
</p>

<p align="center">
  <a href="https://yorbrowser.com/download"><b>Download Yor</b></a> ·
  <a href="https://yorbrowser.com">Website</a> ·
  <a href="https://discord.gg/dT5fgt6yVk">Discord</a> ·
  <a href="#arc-cra-and-yor">What works</a> ·
  <a href="#what-is-left">What is left</a> ·
  <a href="https://github.com/yorbrowser/yor/issues">Report a bug</a>
</p>

<p align="center">
  <img alt="Windows 10 and 11" src="https://img.shields.io/badge/Windows-10%20%26%2011-103DDF">
  <img alt="Linux x86-64" src="https://img.shields.io/badge/Linux-x86--64-103DDF">
  <a href="LICENSE"><img alt="MIT licence" src="https://img.shields.io/badge/licence-MIT-4121A4"></a>
</p>

Yor is a free, open-source browser that puts your tabs in a sidebar. It keeps what made Arc worth using: spaces, pinned tabs,
favorites, a command bar that searches everything, tabs that archive themselves, Split View and Little Windows.

It is an unofficial fork of [Cra](https://github.com/crabrowser/cra), the open-source browser for Mac and iPhone by Victor Kildahl,
brought to Windows and Linux and kept as close to the Mac's as it can be.

<p align="center">
  <img src="docs/screenshots/yor.png" alt="Yor on Linux: favorites, pinned tabs and today's tabs in the sidebar, beside a page" width="820">
</p>

Something breaks? Tell us [here](https://github.com/yorbrowser/yor/issues), not Cra's author.

> [!NOTE]
> **Yor was called "Cra for Windows and Linux" until December 2026.** An installed alpha updates itself to
> Yor, or Yor's installer takes its place, with your data ([how](docs/yor-name.md)).

## Install

Files are on the [releases page](https://github.com/yorbrowser/yor/releases), under the names `desktop-v…`. 64-bit
Intel and AMD computers only.

| System | File | How |
|---|---|---|
| Windows 10 and 11 | `Yor-Setup-….exe` | Open it. It isn't signed yet, so Windows warns: *More info ▸ Run anyway* |
| Debian, Ubuntu, Mint | `.deb` | `sudo apt install ./yor-browser_*.deb` |
| Fedora, openSUSE | `.rpm` | `sudo dnf install ./yor-browser-*.rpm` |
| Arch, Manjaro | `.pkg.tar.zst` | `sudo pacman -U yor-browser-*.pkg.tar.zst` |
| Any other Linux | `.AppImage` | Make it executable, then open it |
| Linux, for you only | `yor-linux-x64.tar.zst` | Unpack it and run `yor/install.sh` |

From alpha 3 on, the Windows installer's copy, the AppImage and the folder update themselves, and check each update's signature. With
a `.deb`, `.rpm` or Arch package, Yor tells you when a version is out, and installs it on a click.

## Arc, Cra and Yor

✅ there · 🟡 there, with something missing · ❌ not yet · ➖ doesn't apply, or not offered

"Arc" and "Cra" are the Mac versions. Windows and Linux share a column because they share their code; the differences are noted.

### Sidebar and tabs

| | Arc | Cra | Yor |
|---|:---:|:---:|---|
| Spaces, each with its theme | ✅ | ✅ | ✅ |
| Pinned tabs, favorites, folders | ✅ | ✅ | ✅ |
| Today tabs and auto-archive | ✅ | ✅ | ✅ |
| Tidy Tabs: sort the open tabs into groups | ✅ | ✅ | ✅ by rules on your computer, with no AI |
| Profiles | ✅ | ✅ | ✅ |
| Live folders (GitHub, GitLab, Jira, RSS…) | ✅ | ✅ | ✅ |
| Hidden sidebar that slides out | ✅ | ✅ | ✅ |
| Window buttons in the sidebar | ✅ | ✅ | ✅ or at the top right, or hidden until you need them |
| Sidebar on the right, tab size, site colours | ✅ | ✅ | ✅ |
| Previews on favorites (calendar, mail) | ✅ | ✅ | ✅ |
| See-through window | ✅ | ✅ | 🟡 blurred on Windows 11 and KDE; not on Windows 10 |

### Getting around

| | Arc | Cra | Yor |
|---|:---:|:---:|---|
| Command bar | ✅ | ✅ | ✅ |
| Arc's keyboard shortcuts | ✅ | ✅ | ✅ with Ctrl for ⌘, and yours to change |
| Split View | ✅ | ✅ | ✅ |
| Peek | ✅ | ✅ | ✅ |
| Little Arc / Little Window | ✅ | ✅ | ✅ from any application |
| Air Traffic Control | ✅ | ✅ | ✅ |
| Address in the sidebar or above the page | ✅ | ✅ | ✅ |

### Pages

| | Arc | Cra | Yor |
|---|:---:|:---:|---|
| Chrome extensions | ✅ | ✅ | ✅ from the Chrome Web Store, with their settings page and side panels |
| Built-in ad and tracker blocker | ❌ | ✅ | ✅ |
| Boosts | ✅ | ✅ | ✅ |
| Picture in Picture | ✅ | ✅ | 🟡 on Wayland, the desktop decides where it goes |
| Player for other tabs' sound | ✅ | ✅ | ✅ |
| Private windows | ✅ | ✅ | ✅ |
| Warning before a dangerous site | ✅ | ✅ | ✅ |
| Passwords saved and filled | ✅ | ✅ | ✅ |
| Netflix, Disney+ and other DRM streaming | ✅ | ✅ | 🟡 Netflix plays on Linux; Disney+, and Windows, not tried yet |
| Translate a page | ✅ | ✅ | ✅ on your computer |
| Developer Mode | ✅ | ✅ | ✅ |
| Reader, sites as apps, Notify Me | ➖ | ✅ | ✅ Notify Me compares by rules, with no AI |

### Library and tools

| | Arc | Cra | Yor |
|---|:---:|:---:|---|
| Library: media, downloads, spaces, Boosts, archive | ✅ | ✅ | ✅ |
| Easels | ✅ | ✅ | ✅ |
| Captures: a part of a page, or all of it | ✅ | ✅ | ✅ |
| Drag a download out, rename it | ✅ | ✅ | ✅ |
| Agents (MCP) | ➖ | ✅ | ✅ |
| Arc Max / AI on your device | ✅ | ✅ | ❌ planned after 1.0.0, with your own key |

### System

| | Arc | Cra | Yor |
|---|:---:|:---:|---|
| Import from Arc | ➖ | ✅ | ✅ on Windows |
| Import from other browsers | ✅ | ✅ | 🟡 see [Import](#import) |
| Sync between computers | ✅ with an account | ✅ iCloud or a folder | 🟡 through a folder you share; not tried with a Mac, and an iPhone can't see it |
| Automatic updates | ✅ | ✅ | ✅ on a click for `.deb`, `.rpm` and Arch packages |
| French interface | ➖ | 🟡 | ✅ |
| Signed installer | ✅ | ✅ | ❌ |

## What is left

**Next**

- Disney+, Netflix on Windows, and sync with a Mac
- A signed Windows installer

**For 1.0.0**

- Windows and Linux on ARM computers, beside Intel and AMD

**After it**

- AI features, with your own key (OpenAI, Claude, Mistral…)

The whole list, line by line against the Mac's, is in [docs/desktop-parity.md](docs/desktop-parity.md) (in French).

## Import

On the first launch, or later from ⋯ ▸ *Import from Another Browser…*, Yor brings over tabs, folders, bookmarks and history, and
passwords and sign-ins where the other browser allows it.

- **Arc** (Windows) and **Zen**: with their spaces and pinned tabs. If some of Zen's spaces don't come, please open an issue.
- **Chrome** on Windows locks its passwords to itself: export them to a CSV file, and Yor reads it.
- **Dia** on Windows encrypts its spaces, so those don't come.
- **Extensions** are listed for you to add again from the Chrome Web Store.

## Keyboard

Arc's shortcuts, with <kbd>Ctrl</kbd> for ⌘ and <kbd>Ctrl</kbd> <kbd>Alt</kbd> for ⌥⌘. All of them can be changed in Settings ▸ Shortcuts.

| Shortcut | Action |
|---|---|
| <kbd>Ctrl</kbd> <kbd>T</kbd> | New tab (command bar) |
| <kbd>Ctrl</kbd> <kbd>L</kbd> | Edit the address |
| <kbd>Ctrl</kbd> <kbd>W</kbd> | Close the tab |
| <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>T</kbd> | Reopen a closed tab |
| <kbd>Ctrl</kbd> <kbd>D</kbd> | Pin or unpin the tab |
| <kbd>Ctrl</kbd> <kbd>S</kbd> | Show or hide the sidebar |
| <kbd>Alt</kbd> <kbd>1</kbd>…<kbd>9</kbd> | Go to a space |
| <kbd>Ctrl</kbd> <kbd>1</kbd>…<kbd>9</kbd> | Go to a tab |
| <kbd>Ctrl</kbd> <kbd>Tab</kbd> | Switch to a recent tab |
| <kbd>Ctrl</kbd> <kbd>Alt</kbd> <kbd>Shift</kbd> <kbd>=</kbd> | Split View |
| <kbd>Ctrl</kbd> <kbd>Alt</kbd> <kbd>N</kbd> | Little Window |
| <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>N</kbd> | Private window |
| <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>C</kbd> | Copy the address |

## Privacy

- No account, and no usage statistics. Your spaces and tabs are files on your computer.
- At rest, Yor asks the network only for Chromium's own components (Widevine, revoked certificates, lists of unsafe files),
  Google's lists of dangerous sites, once a day, and GitHub for its updates, which can be turned off in Settings ▸ System. [A test](desktop/tests/network_test.mjs) checks what the engine asks for.
- Every address is compared with those lists on your computer. Only when one looks like an address on them does Yor ask Google about it, with
  a part of its fingerprint and never the address.
- Your spaces and settings stay on your computer when you uninstall, unless you ask the uninstaller to delete them.

## How it is made

This is a fork of Cra, not a rewrite. What comes straight from it:

- **CraCore**, its Swift package of models and decisions, whole;
- **the Mac app's own files** for the sidebar and its spaces, the command bar's suggestions, Boosts, live folders, the ad blocker's
  lists, shortcuts and import;
- **many of its Chromium patches**, on the same Chromium version;
- its icons, block lists and translations.

What is new is what macOS gives the Mac app:

| Part | Where | What |
|---|---|---|
| Interface | [`desktop/ui`](desktop/ui) | Svelte, drawn from the Mac's measurements, in place of AppKit and SwiftUI |
| Shell | [`desktop/shell`](desktop/shell) | Swift, holding Cra's own code and answering the interface |
| Bridge | [`engine/chromium/cra_desktop`](engine/chromium/cra_desktop) | C++ in Chromium: windows, pages, extensions, downloads |
| Packages | [`desktop/windows`](desktop/windows), [`desktop/linux`](desktop/linux) | The installers |

Cra's new versions are merged in regularly.

### Build it

You need Podman, and room for Chromium's sources if you build the engine too.

    scripts/desktop-ui.sh dev          # the interface alone, in a browser, with a made-up shell
    scripts/desktop-ui.sh test         # its tests
    scripts/test-desktop-shell.sh      # the shell's tests
    scripts/test-core-linux.sh         # CraCore's tests

The engine and the packages are explained in [docs/windows-linux-plan.md](docs/windows-linux-plan.md) and
[docs/windows-engine.md](docs/windows-engine.md) (in French), updates in [docs/desktop-updates.md](docs/desktop-updates.md).
To send a change, see [CONTRIBUTING.md](CONTRIBUTING.md): a fix comes with a test that fails without it.

## Cra for Mac and iPhone

This repository also holds the code of the original, unchanged in what it does. To use it, get it from its author:

- [Cra for Mac](https://github.com/crabrowser/cra), with its [releases](https://github.com/crabrowser/cra/releases/latest) and [help](https://crabrowser.app/help)
- [Cra for iPhone](https://apps.apple.com/app/id6834101298) on the App Store

## Support Yor

Yor is free and stays free. If it is useful to you, a gift helps it move faster:
[GitHub Sponsors](https://github.com/sponsors/dodolereporter) or [Ko-fi](https://ko-fi.com/dodolereporter).

## Licence

MIT, as Cra: see [LICENSE](LICENSE). Arc is a trademark of The Browser Company. This project isn't affiliated with it, and isn't an
official version of Cra.
