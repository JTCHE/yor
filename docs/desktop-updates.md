# Updates on Windows and Linux

Yor looks at this repository's GitHub releases (tags `desktop-v…`) as it starts and every 8 hours, downloads the next version,
checks its signature, and installs it as Yor quits, or at once with a click on "An update is ready!". The window, the
banner and the words are the Mac's (`SoftwareUpdater`, `UpdaterWindow`, `UpdateBanner`).

| Installed by | What an update does |
|---|---|
| `Yor-Setup-….exe` | Once Yor has ended, the new setup runs silently over the old version (`/S /WAIT=<process> /OPEN=<0 or 1> /D=<folder>`) |
| `.AppImage` | The file is replaced, under the name it has |
| `yor-linux-x64.tar.zst`, unpacked or installed by its `install.sh` | The folder is replaced. Needs `tar` and `zstd` |
| `.deb`, `.rpm`, `.pkg.tar.zst` | Cra says that a version is out, and downloads nothing by itself. A click downloads the package, another installs it: `pkexec` asks for the person's password, then `cra/install-package.sh` copies the package where only root writes, checks its SHA-256 again and gives it to `apt-get`, `dnf` or `zypper`, or `pacman`. Closed, the question changes nothing. Needs `pkexec`; without it, the next line |
| One of those three, from our apt or dnf repository or the AUR | Yor only says that a version is out, and downloads nothing: the package manager brings it ([package-repositories.md](package-repositories.md)) |
| Another package, or a folder Yor can't write in | Yor only says that a version is out, and opens its page |
| A build with no version (`yor/version`) | "Development builds don’t update." |

- **Which one**: the highest version above the one running. Prereleases count only while the one running is one; drafts never.
- **What is asked**: `api.github.com` for the list of releases, then `github.com` for the files. No cookie, no identifier, `Yor`
  as the agent. Settings ▸ System ▸ About ▸ Updates: *Automatic*, *Only tell me* (nothing is downloaded before a click), *Off*
  (GitHub is asked only by "Check for Updates…").
- **Same windows**: the shell saves them as at any quit. After a restart for an update all come back, whatever "Restore windows" says.
- **A failed install** leaves the old version. It is said at the next start, and that version isn't downloaded again by itself.
- **By itself**: as on the Mac, once the update waits and the person is away (Cra behind the other programs for ten minutes and no key or
  mouse for two, or half an hour without either), Cra restarts with the new version. Not while something downloads, plays, records
  or asks, nor with an incognito window, a Little Window or an installed site's window open. The engine tells how long nothing was
  touched (`system_watch.cc`); on a Wayland desktop that doesn't say, it never happens. A package is never installed this way.
- **A download that breaks** goes on from where it was after 2, 10 and 60 seconds, then at the next look, with the same checks at its end.

## Signature

`SHA256SUMS` lists the release's files, `SHA256SUMS.sig` is its Ed25519 signature (64 bytes). In this order, Yor:

1. checks the signature with the public key built into it (`desktop/shell/UpdateKey.swift`);
2. checks that the list names the setup or AppImage of the version announced, so that an old signed list can't pass for a new one;
3. downloads the file and compares its SHA-256 with the list's.

Anything missing or wrong: nothing is installed, and the window says why. With no public key in the build, Yor only says that a version is out.
Verification is TweetNaCl (`desktop/signature`), unmodified.

## The key, once

`scripts/update-key.sh make <file>`, run by the person who publishes, on their computer: writes the private key in `<file>`,
outside the repository, and prints the public one for `UpdateKey.swift`. Then:

    gh secret set DESKTOP_UPDATE_KEY < <file>

and keep a copy of `<file>` somewhere safe. Lost, installed copies refuse every later version and have to be installed by
hand once; leaked, whoever has it and can publish a release here can install programs on people's computers.
The release workflow signs with it (`scripts/update-key.sh sign`), and stops when the key isn't the one in `UpdateKey.swift`.

An installed alpha was called Cra and looks for Cra's names: every release has its files under those too ([yor-name.md](yor-name.md)).
