# From Cra to Yor

The Windows and Linux app was "Cra for Windows and Linux" until 0.1.0-alpha.4. From 0.1.0-beta.1 it is Yor. The Mac and iPhone apps are
Cra, by Victor Kildahl, and stay it: their files are here as they are in Cra's own repository, whose new versions are merged in.

## What has which name

| | Name |
|---|---|
| Everything a person, a file manager, a task manager, the registry or a package manager shows | Yor, `yor`, `yor-browser`, `yor.exe` |
| Text shared with the Mac's files (`L10n`) | written "Cra", shown "Yor": `DesktopBrand` changes it as it leaves the catalog, in every language; `named` does it for the English in `desktop/ui` |
| Chromium's windows and pages | "Yor", in every language: `engine/chromium/rebrand_strings.py` as the files are applied. The copyright line keeps The Chromium Authors |
| Text of the desktop alone, file names, links | written "Yor"; `scripts/lint.py` (`desktop-says-cra`) fails on a new "Cra" |
| The credits, "Cra for Mac", the shared folder "Cra" that sync writes and the Mac reads | Cra, because it is |
| Code: `CraCore`, `CraShell` (the Swift module), `cra_desktop`, `cra_shell_…`, `CRA_…` variables, `cra-media:`, `out/Cra_linux_x64`, `~/chromium-cra`, the containers, `cra.log` | as before. Nobody meets them, and renaming them would make each merge from Cra a fight |
| `chrome.dll`, `chrome_elf.dll`, `chrome_wer.dll`, `notification_helper.exe`, "Chromium Safe Storage" in the keyring | Chromium's. The keyring's item is found by its name: another would lose the saved passwords and sign-ins |

A shared Boost, easel or folder is still a `crabrowser.app` link, and `cra-boost:` and `cra-easel:` still open: Cra on the Mac opens those
that Yor makes, and Yor those that Cra makes. There is no `yor-boost:`, which only one of the two could open.

## Addresses

- Typed, `yor://settings` is Chromium's `chrome://settings`, as in Brave and Edge, and every `chrome://` address is shown as `yor://`. These
  are places of the app: `yor://library`, `archive`, `media`, `boosts`, `easels`, `spaces`, `shortcuts` and `preferences` (Yor's own Settings).
- From another program (`xdg-open`, Win+R): those, and what the Mac's `cra://` does for anyone: `yor://open?url=…` (`&space=`,
  `&background=1`, `&little=1`), `yor://commandbar?query=…` (`&mode=edit`), `yor://dismiss`. Of Chromium's pages only those that show something:
  `yor://restart`, `quit` and the ones that crash do nothing.
- From a web page: only after a click, and only to open one of those Chromium pages. It gives the app no order.

`DesktopAddress` decides.

## The data

| | Cra's | Yor's |
|---|---|---|
| Linux, Chromium's profiles | `~/.config/cra` | `~/.config/yor` |
| Linux, spaces, tabs, settings | `~/.local/share/Cra` | `~/.local/share/Yor` |
| Linux, cache | `~/.cache/cra` | `~/.cache/yor` |
| Windows, all of it | `%LOCALAPPDATA%\Cra` | `%LOCALAPPDATA%\Yor` |
| Windows, what Chromium checks the settings against | `HKCU\Software\Cra` | `HKCU\Software\Yor`, a copy |

**An old folder is renamed, never copied and never deleted.** A copy would need twice the room, could stop halfway, and would leave two
sets of sign-ins of which one goes stale. A rename in the same parent folder is one step for the file system: a computer switched off during
it has the folder under one name or the other. Undoing it is renaming it back; a `moved-from-cra.txt` in it says so.

- **Cra is open**: nothing moves (Linux: its `SingletonLock` names a living process; Windows: it refuses to rename a folder with an open file
  in it). Yor uses Cra's folders, hands its links to the open Cra as Chromium does, and moves them at a later start.
- **Cut halfway**: each folder is decided alone, so the next start finds the moved ones and does the others.
- **Both are there**: Yor's is used and Cra's isn't touched.
- **It is a link to another disk**: the link is renamed.
- `CRA_DATA_DIR`: none of this.

Linux: `DesktopDataFolders`, called before Chromium reads its folder (`cra_shell_profile`). Windows: the installer, and `yor.exe` again as it
starts (`engine/chromium/hooks/yor_data_folder.h`). The passwords and cookies stay readable: their key is in the keyring (Linux) or in
`Local State` in the folder itself (Windows), neither of which depends on where the folder is.

An extension loaded unpacked from inside the old profile folder (a `.zip` dropped on `yor://extensions`) is known to Chromium by its whole
path, and has to be loaded again. Extensions from the Web Store are not concerned.

## The program

- **Windows**: `Yor-Setup` finds an installed Cra, asks to close it, installs beside it in `Yor`, renames the data, makes the shortcuts,
  pinned ones, sites installed as apps, "open at login" and the registry point to Yor, then runs Cra's own uninstaller
  (`desktop/windows/takeover.nsh`). Windows lets no program change the default browser, but keeps the class the person chose, `CraHTM`: it stays
  registered and opens Yor, which counts it as its own. A Cra pinned to the task bar keeps that name under the mouse until it is pinned again.
- **Linux**: `install.sh` takes the place of a Cra it installed; the packages replace `cra-browser`, and bring a hidden `cra.desktop` so
  that docks and the default browser still find it. At its start Yor puts its own name in `mimeapps.list`, the autostart entry and
  the launchers of sites installed as apps.

## Updates from the alphas

An installed alpha only knows Cra's names: it wants `Cra-Setup-<version>.exe` or `Cra-<version>-x86_64.AppImage` in the signed list, and in
the folder's archive `cra/cra/version` and `cra/cra-browser`. So **every release carries the same files under those names too**, made by
`scripts/for-installed-cra.sh` before `SHA256SUMS`, for as long as somebody may still have an alpha. The archive's `cra-browser` is a
small script that has Yor's `install.sh` take over, then opens Yor. The signing key and its secret, `DESKTOP_UPDATE_KEY`, are the same.

## Tests

| | |
|---|---|
| `DesktopDataFoldersTests`, `scripts/test-desktop-shell.sh` (`moved`) | the folders, on made-up ones: Cra open, cut halfway, both there |
| `scripts/test-update-from-alpha4.sh` | alpha 4's own code, from its commit, updates itself to a made-up release |
| `scripts/test-packages-from-cra.sh` | the `.deb`, `.rpm` and Arch packages over alpha 4's; pacman asks before it takes `cra-browser` away |
| `scripts/test-desktop-installer-windows.sh` | alpha 4's own installer, then Yor's over it, under Wine |
| `DesktopAddressTests`, `address_checks.inc`, `desktop/tests/address_test.mjs` | `yor://` |
| `desktop/tests/moved_test.mjs` | the folders and a cookie, in the real browser |
| `DesktopBrandTests`, `desktop/ui/test/l10n.test.ts`, `Tests/test_desktop_says_cra.py`, `Tests/test_rebrand_strings.py` | the words |
