<p align="center">
  <img src="brand/cra-segments-icon.svg" alt="Cra logo" width="112" height="112">
</p>

<h1 align="center">Cra for Windows and Linux</h1>

<p align="center">
  An Arc-like browser with a sidebar instead of a tab strip.<br>
  A community port of <a href="https://github.com/crabrowser/cra">Cra</a>, the open-source macOS browser by Victor Kildahl.
</p>

<p align="center">
  <a href="https://github.com/dodolereporter/cra-windows-linux/releases"><b>Download the alpha</b></a> ·
  <a href="#arc-cra-and-this-port">What works</a> ·
  <a href="#what-is-left">What is left</a> ·
  <a href="https://github.com/dodolereporter/cra-windows-linux/issues">Report a bug</a> ·
  <a href="https://crabrowser.app">Cra for Mac</a>
</p>

<p align="center">
  <img alt="State: alpha" src="https://img.shields.io/badge/state-alpha-orange">
  <img alt="Windows 10 and 11" src="https://img.shields.io/badge/Windows-10%20%26%2011-blue">
  <img alt="Linux x86-64" src="https://img.shields.io/badge/Linux-x86--64-blue">
  <a href="LICENSE"><img alt="MIT licence" src="https://img.shields.io/badge/licence-MIT-lightgrey"></a>
</p>

<p align="center">
  <img src="docs/screenshots/cra-linux-windows.png" alt="Cra on Linux: pinned tabs, today's tabs and a page beside the sidebar" width="820">
</p>

Cra keeps what made Arc worth using: spaces, pinned tabs, favorites, a command bar that searches everything, tabs that archive
themselves, Split View and Little Windows. Cra itself is for Mac and iPhone. This project brings it to Windows and Linux, as close
to the Mac's as it can be.

> [!WARNING]
> **This is an alpha.** Expect bugs, and keep your other browser. It isn't an official Cra release: please report what breaks
> [here](https://github.com/dodolereporter/cra-windows-linux/issues), not to Cra's author.

## Install

Files are on the [releases page](https://github.com/dodolereporter/cra-windows-linux/releases), under the names `desktop-v…`. 64-bit
Intel and AMD computers only.

| System | File | How |
|---|---|---|
| Windows 10 and 11 | `Cra-Setup-….exe` | Open it. It isn't signed yet, so Windows warns: *More info ▸ Run anyway* |
| Debian, Ubuntu, Mint | `.deb` | `sudo apt install ./cra-browser_*.deb` |
| Fedora, openSUSE | `.rpm` | `sudo dnf install ./cra-browser-*.rpm` |
| Arch, Manjaro | `.pkg.tar.zst` | `sudo pacman -U cra-browser-*.pkg.tar.zst` |
| Any other Linux | `.AppImage` | Make it executable, then open it |
| Linux, for you only | `cra-linux-x64.tar.zst` | Unpack it and run `cra/install.sh` |

From alpha 3 on, the Windows installer's copy, the AppImage and the folder update themselves, and check each update's signature. With
a `.deb`, `.rpm` or Arch package, Cra tells you when a version is out.

## Arc, Cra and this port

✅ there · 🟡 there, with something missing · ❌ not yet · ➖ doesn't apply, or not offered

"Arc" and "Cra" are the Mac versions. Windows and Linux share a column because they share their code; the differences are noted.

### Sidebar and tabs

| | Arc | Cra | Cra for Windows and Linux |
|---|:---:|:---:|---|
| Spaces, each with its theme | ✅ | ✅ | ✅ |
| Pinned tabs, favorites, folders | ✅ | ✅ | ✅ |
| Today tabs and auto-archive | ✅ | ✅ | ✅ |
| Profiles | ✅ | ✅ | ✅ |
| Live folders (GitHub, GitLab, Jira, RSS…) | ✅ | ✅ | 🟡 no pull request card, no plugins of your own |
| Hidden sidebar that slides out | ✅ | ✅ | 🟡 opaque |
| Sidebar on the right, tab size, site colours | ✅ | ✅ | ✅ |
| Previews on favorites (calendar, mail) | ✅ | ✅ | ✅ |
| See-through window | ✅ | ✅ | ❌ |

### Getting around

| | Arc | Cra | Cra for Windows and Linux |
|---|:---:|:---:|---|
| Command bar | ✅ | ✅ | ✅ a few commands wait for their feature |
| Arc's keyboard shortcuts | ✅ | ✅ | ✅ with Ctrl for ⌘, and yours to change |
| Split View | ✅ | ✅ | ✅ |
| Peek | ✅ | ✅ | ✅ |
| Little Arc / Little Window | ✅ | ✅ | 🟡 its shortcut only works inside Cra |
| Air Traffic Control | ✅ | ✅ | ✅ |
| Address in the sidebar or above the page | ✅ | ✅ | ✅ |

### Pages

| | Arc | Cra | Cra for Windows and Linux |
|---|:---:|:---:|---|
| Chrome extensions | ✅ | ✅ | ✅ from the Chrome Web Store, with their settings page and side panels |
| Built-in ad and tracker blocker | ❌ | ✅ | ✅ |
| Boosts | ✅ | ✅ | ✅ |
| Picture in Picture | ✅ | ✅ | 🟡 on Wayland, the desktop decides where it goes |
| Player for other tabs' sound | ✅ | ✅ | ✅ |
| Private windows | ✅ | ✅ | ✅ |
| Passwords saved and filled | ✅ | ✅ | ✅ |
| Netflix, Disney+ and other DRM streaming | ✅ | ✅ | 🟡 Netflix plays on Linux; Disney+, and Windows, not tried yet |
| Translate a page | ✅ | ✅ | ❌ |
| Developer Mode | ✅ | ✅ | ✅ |
| Reader, sites as apps, Notify Me | ➖ | ✅ | ✅ Notify Me compares by rules, with no AI |

### Library and tools

| | Arc | Cra | Cra for Windows and Linux |
|---|:---:|:---:|---|
| Library: media, downloads, spaces, Boosts, archive | ✅ | ✅ | ✅ |
| Easels | ✅ | ✅ | ✅ |
| Captures: a part of a page, or all of it | ✅ | ✅ | 🟡 no editor yet |
| Drag a download out, rename it | ✅ | ✅ | ✅ |
| Agents (MCP) | ➖ | ✅ | ❌ |
| Arc Max / AI on your device | ✅ | ✅ | ❌ not planned for now: Cra uses Apple Intelligence for it |

### System

| | Arc | Cra | Cra for Windows and Linux |
|---|:---:|:---:|---|
| Import from Arc | ➖ | ✅ | ✅ on Windows |
| Import from other browsers | ✅ | ✅ | 🟡 see [Import](#import) |
| Sync between computers | ✅ with an account | ✅ iCloud or a folder | 🟡 through a folder you share; not tried with a Mac, and an iPhone can't see it |
| Automatic updates | ✅ | ✅ | ✅ not for `.deb`, `.rpm` and Arch packages |
| French interface | ➖ | 🟡 | ✅ |
| Signed installer | ✅ | ✅ | ❌ |

## What is left

**Alpha 4, being written now**

- Easels, captures, sharing, and dragging a download out
- Reader, translation, Developer Mode, sites as apps, containers
- Extensions: their settings page, side panels, access to each site, one shared between profiles
- Looks: sidebar on the right, tab size, site colours, dark websites, bars that hide
- Previews on favorites and folders

**After that**

- A see-through window
- Little Window from any application, with one shortcut for the whole computer
- Agents (MCP)
- Trying it for real: Netflix and Disney+, sync with a Mac, screen readers, touch screens, several monitors
- A signed Windows installer

**For 1.0.0**

- Windows and Linux on ARM computers, beside Intel and AMD

The whole list, line by line against the Mac's, is in [docs/desktop-parity.md](docs/desktop-parity.md) (in French).

## Import

On the first launch, or later from ⋯ ▸ *Import from Another Browser…*, Cra brings over tabs, folders, bookmarks and history, and
passwords and sign-ins where the other browser allows it.

- **Arc** (Windows) and **Zen**: with their spaces and pinned tabs. If some of Zen's spaces don't come, please open an issue.
- **Chrome** on Windows locks its passwords to itself: export them to a CSV file, and Cra reads it.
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
- At rest, Cra asks the network only for Chromium's own components (Widevine, revoked certificates, lists of unsafe files), and
  GitHub for its updates, which can be turned off in Settings ▸ System. [A test](desktop/tests/network_test.mjs) checks what the engine asks for.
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
- [Sponsor Victor](https://github.com/sponsors/VictorKildahl), who makes Cra: without that work this port wouldn't exist

## Licence

MIT, as Cra: see [LICENSE](LICENSE). Arc is a trademark of The Browser Company. This project isn't affiliated with it, and isn't an
official version of Cra.
