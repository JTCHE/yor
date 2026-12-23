# Installing Yor with a command

| | People type | Where it is |
|---|---|---|
| Debian, Ubuntu, Mint | `sudo apt install yor-browser`, once the repository is added | `packages.yorbrowser.com/apt`, ours |
| Fedora, openSUSE | `sudo dnf install yor-browser` or `sudo zypper install yor-browser`, the same | `packages.yorbrowser.com/rpm`, ours |
| Arch | `yay -S yor-browser-bin`, or another AUR helper | the AUR, which has only the recipe |
| Windows | `winget install YorBrowser.Yor` | `microsoft/winget-pkgs`, which has only the address and the sum |

Nothing of this is public yet. Adding the repository is one command, for the site:

    # Debian 12 and later, Ubuntu 22.04 and later
    sudo curl -fsSo /etc/apt/sources.list.d/yor.sources https://packages.yorbrowser.com/apt/yor.sources && sudo apt update && sudo apt install yor-browser
    # Fedora
    sudo curl -fsSo /etc/yum.repos.d/yor.repo https://packages.yorbrowser.com/rpm/yor.repo && sudo dnf install yor-browser
    # openSUSE
    sudo curl -fsSo /etc/zypp/repos.d/yor.repo https://packages.yorbrowser.com/rpm/yor.repo && sudo zypper install yor-browser

## The files

| | |
|---|---|
| `scripts/release-sums.sh` | a release's `SHA256SUMS`, refused unless signed with Yor's key. The three others begin with it |
| `scripts/package-repositories.sh <version> <folder> <key>` | both repositories and their container |
| `scripts/aur-package.sh <version> <folder>` | `PKGBUILD`, `.SRCINFO`, `LICENSE` |
| `scripts/winget-manifests.sh <version> <folder>` | the three manifests |
| `desktop/repositories/` | what they fill in |
| `scripts/test-package-repositories.sh`, `scripts/test-aur-package.sh` | below |

They only write files: none sends anything anywhere. `RELEASE=<folder>` takes a release that is downloaded already.

## apt and dnf

One name for both, so one address, one certificate and one container. It holds the lists alone, under 1 MB: a list names a package as
`pool/desktop-v<version>/<file>`, and the server answers that address with a redirect to the file of the GitHub release, which apt,
dnf and zypper follow. Without GitHub, the server would need about 460 MB for each version, and send as much with every install.

- **What is trusted**: gpg signs `InRelease` and `repomd.xml`; these have the sums of the lists, and the lists those of the packages. A package changed on GitHub
  or on the way is refused. The packages have no signature of their own (`gpgcheck=0`, `repo_gpgcheck=1`), and dnf says
  so once: "skipped OpenPGP checks for 1 package". Signing an `.rpm` changes the file, so it would have to be done by the release workflow, with the key there.
- **The first time**, the key comes from the same https address as the repository, as with Chrome's or Brave's. apt keeps it in `yor.sources` and takes no
  other. dnf and zypper show a new one and ask, but `-y` answers yes.
- **Only the newest version** is listed. Older ones stay on GitHub. The lists before are kept beside the new ones, for a computer that was reading them.
- **Prereleases** are given to everyone who has the repository until the first final version; after it the script refuses them, for they would go to people who never asked.
- The script also refuses an older version, and another key than the last time's.
- The lists have no end date (`Valid-Until`): with one, a month with no release would break `apt update`. So whoever holds the server could go on showing an old list, never a false one.
- 64-bit ARM needs nothing here: a release's `arm64.deb` and `aarch64.rpm` are listed as they come.

### The key

A gpg key made for this and nothing else, on the computer of the person who publishes. Not Yor's update key (`DESKTOP_UPDATE_KEY`). It is never
on the server, in a repository or in GitHub's secrets: the lists are signed before they leave. **Lost**, no new version can reach the people who have the
repository until they add it again. **Leaked**, whoever has it and the server can install programs as root on their computers.

### The server

`scripts/package-repositories.sh` writes a folder with a `Dockerfile` (nginx), `nginx.conf` and `site/`. That folder is a small public git repository
of its own, `yorbrowser/packages`, which Dokploy builds: everything in it is public and signed. The domain and the certificate are Dokploy's; the container listens on
port 80 and there is no compose file. A release is a commit and a push there. To go back, `git revert` and push.

## Who updates Yor

A Yor that a repository updates must not download the same package itself. It says that a version is out, and how it was installed is
how it is updated ([desktop-updates.md](desktop-updates.md)).

- **apt, dnf, zypper**: the package is the same file as the release's, so nothing in it can tell. Yor looks at the computer's own settings:
  `/etc/apt/sources.list`, `sources.list.d`, `/etc/yum.repos.d`, `/etc/dnf/repos.override.d` and `/etc/zypp/repos.d`. `packages.yorbrowser.com` there and switched on: the repository's. Removed or
  switched off: Yor offers its own updates again.
- **AUR**: the package has another name, and leaves out `yor/install-package.sh`, without which Yor installs no package. This works from beta 2 on.
- **winget**: Yor goes on updating itself. winget runs the same installer, for the same person, in the same folder, and updates nothing until it is asked; a Yor that waited
  for it would stay old. The installer writes Yor's version in Windows' list of programs, where winget reads it, so neither does the other's work twice.

`DesktopUpdate.manager` decides (`DesktopUpdateTests.aPackageOfARepositoryIsLeftToIt`), `UpdatePackages.manager` reads (`scripts/test-desktop-shell.sh`).

**Begin with 0.1.0-beta.3.** Betas 1 and 2 don't look for a repository, and would offer their own update beside apt's. On Windows they say they are "0.1.0",
which winget takes for later than every beta.

## The rules of each place

Read on 23 December 2026. The AUR's are from the wiki's own offline copy (`arch-wiki-docs` 20261101): the wiki and the AUR's site refuse programs that read them.

**AUR**, [submission guidelines](https://wiki.archlinux.org/title/AUR_submission_guidelines):

- "Packages that use prebuilt deliverables, when the sources are available, must use the -bin suffix."
- "Do not use replaces in an AUR PKGBUILD unless the package is to be renamed": the PKGBUILD has `conflicts` and `provides`.
- On automation: "Automation is a valuable tool for maintainers, but it can not replace manual intervention […]. Automated PKGBUILD updates are used at your own risk and any
  malfunctioning accounts and their packages may be removed without prior notice." Nothing in that page, nor in the Arch package guidelines, speaks of AI.
- `.SRCINFO` goes with every push, on the branch `master`. Commits show the name and address of the git settings for good.
- **New accounts**: closed in June 2026 after a wave of malicious packages, opened, then closed again. On 18 December 2026 a member of the
  [forum](https://bbs.archlinux.org/viewtopic.php?pid=2316829#p2316829) still answered "the registrations are still closed". That is not an announcement by Arch: look at [the page](https://aur.archlinux.org/register).

**winget**, [policies](https://learn.microsoft.com/windows/package-manager/package/windows-package-manager-policies), [the repository's own](https://github.com/microsoft/winget-pkgs/blob/master/doc/Policies.md),
[validation](https://github.com/microsoft/winget-pkgs/blob/master/doc/Validation.md):

- Nothing found asks for a signed installer or refuses a beta, and nothing speaks of AI-made pull requests (the repository has an `AGENTS.md` for such tools).
- "If a package is flagged by any of the security scans in the validation pipeline, it cannot be accepted into the repository, regardless of the application's legitimacy or intent." The installer isn't signed, so this is the likeliest refusal.
- "Packages submitted to the community repository must install without requiring user interaction." It is installed there as a standard user: ours asks for no administrator.
- "any URLs for installers need to be discoverable on the publishers website": yorbrowser.com has to link to the GitHub release, and does.
- One package and one version for each pull request, three files (no single one), schema 1.28.0, Microsoft's contributor agreement signed by the person who sends it.

**Debian**, [third-party repositories](https://wiki.debian.org/DebianRepository/UseThirdParty): "The certificate MUST NOT be placed in /etc/apt/trusted.gpg.d or loaded by apt-key add." That page also wants
`Signed-By` to name a file; [sources.list(5)](https://manpages.debian.org/trixie/apt/sources.list.5.en.html) says "The option may also be set directly to an embedded GPG public key block", which we use for one command instead of two. It is a guide for others' repositories: nobody accepts or refuses ours.

**Fedora**: [dnf's settings](https://dnf5.readthedocs.io/en/latest/dnf5.conf.5.html), "repo_gpgcheck […] will perform OpenPGP signature check on this repository’s metadata".

## What the owner does, once

apt and dnf first: they depend on nobody else.

1. **Publish 0.1.0-beta.3** as usual, with these changes in it.
2. **Make the key**, on your own computer: `gpg --quick-gen-key "Yor packages" ed25519 sign never`, with a password. Note the long number it shows, the fingerprint.
3. **Keep a copy** of it off that computer: `gpg --armor --export-secret-keys <fingerprint> > yor-packages.key`, on a USB key or in a password manager, then delete that file.
4. **Create the repository** `yorbrowser/packages` on GitHub, public and empty, and clone it: `git clone git@github.com:yorbrowser/packages.git ~/yor-packages`.
5. **Fill it**, in Yor's folder: `scripts/package-repositories.sh 0.1.0-beta.3 ~/yor-packages <fingerprint>`. It downloads about 460 MB. Commit and push `~/yor-packages`.
6. **The name**: at your domain's DNS, point `packages.yorbrowser.com` to the server.
7. **In Dokploy**: a new application from the GitHub repository `yorbrowser/packages`, branch `main`, build type Dockerfile (path `Dockerfile`, context `.`), deployed at each push. Then the domain `packages.yorbrowser.com`, port 80, HTTPS on. No volume, no secret.
8. **Try it** on a computer or a virtual machine with the commands at the top of this page, then put them on yorbrowser.com.
9. **winget**: fork `microsoft/winget-pkgs`, run `scripts/winget-manifests.sh 0.1.0-beta.3 <your clone>`. On a Windows PC: `winget settings --enable LocalManifestFiles`, `winget validate --manifest <the folder it says>`, then `winget install --manifest <the folder>`.
   Open a pull request with those three files, named "New package: YorBrowser.Yor version 0.1.0-beta.3", and sign Microsoft's agreement when its bot asks. Answer within five days.
10. **AUR**: when accounts are open, create one, make a key for it (`ssh-keygen -f ~/.ssh/aur`) and paste its public half in your profile. Then `git -c init.defaultBranch=master clone ssh://aur@aur.archlinux.org/yor-browser-bin.git`,
    set the name and address you accept to show (`git config user.name`, `git config user.email`), run `MAINTAINER="Name <address at domain dot tld>" scripts/aur-package.sh 0.1.0-beta.3 <that folder>`, read the PKGBUILD, try `makepkg -si`, and commit and push `PKGBUILD`, `.SRCINFO` and `LICENSE`.

## At each release

1. `scripts/package-repositories.sh <version> ~/yor-packages <fingerprint>`, then commit and push there.
2. `scripts/aur-package.sh <version> <the AUR's clone>`, `makepkg -si` to try, commit and push. The maintainer's line stays.
3. `scripts/winget-manifests.sh <version> <the clone of winget-pkgs>`, a pull request "Update: YorBrowser.Yor to <version>".

## Tests

- `scripts/test-package-repositories.sh <older> <folder> <newer> <folder> [debian] [ubuntu] [fedora] [opensuse]`, on two downloaded releases: made with a throwaway key and served by their own Dockerfile, Yor is installed by apt, dnf or zypper and updated;
  a package that was changed and lists signed with another key are refused. A second server stands for GitHub, or GitHub itself with `GITHUB=1`.
- `scripts/test-aur-package.sh <version> <folder>`: `makepkg` as a normal user, `namcap`, `pacman` over the release's own package. namcap's one error, "ELF files outside of a valid path", is `/opt`.
- The manifests were checked against Microsoft's JSON schemas. `winget validate` and `winget install` need Windows, and weren't run.
