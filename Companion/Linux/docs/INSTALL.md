# Installing the Offhand Companion for Linux from the terminal

Released builds are public, in [offhand-linux-companion-releases](https://github.com/Abysmal-Kabal/offhand-linux-companion-releases)
(packages only, no source): anyone can download them, no GitHub account needed. Every push to `main` that passes all
the builds and tests updates that release. The commands below are the same as on that repository's front page.
Run them one at a time.

The package manager installs everything the Companion needs by itself (Python 3, GTK 4, python-xlib, xrandr,
xwininfo, xprop and xdotool), and every package includes the frame helper. The Companion doesn't install WoW, Wine
or Lutris; it works with the game setup you already have.

## Ubuntu 22.04+, Debian 12+, Linux Mint, Pop!_OS, Zorin, elementary

```sh
cd ~/Downloads
```
```sh
curl -LO https://github.com/Abysmal-Kabal/offhand-linux-companion-releases/releases/latest/download/offhand-companion_all.deb
```
```sh
sudo apt install ./offhand-companion_all.deb
```
```sh
rm offhand-companion_all.deb
```

## Fedora 38+, Nobara, Ultramarine

```sh
cd ~/Downloads
```
```sh
curl -LO https://github.com/Abysmal-Kabal/offhand-linux-companion-releases/releases/latest/download/offhand-companion-fedora.noarch.rpm
```
```sh
sudo dnf install ./offhand-companion-fedora.noarch.rpm
```
```sh
rm offhand-companion-fedora.noarch.rpm
```

## openSUSE Tumbleweed, GeckoLinux

```sh
cd ~/Downloads
```
```sh
curl -LO https://github.com/Abysmal-Kabal/offhand-linux-companion-releases/releases/latest/download/offhand-companion-opensuse.noarch.rpm
```
```sh
sudo zypper install --allow-unsigned-rpm ./offhand-companion-opensuse.noarch.rpm
```
```sh
rm offhand-companion-opensuse.noarch.rpm
```

`--allow-unsigned-rpm`: the package isn't signed by a repository, and zypper won't install it without this.

## Arch, Manjaro, EndeavourOS, CachyOS, Garuda

```sh
cd ~/Downloads
```
```sh
curl -LO https://github.com/Abysmal-Kabal/offhand-linux-companion-releases/releases/latest/download/offhand-companion-any.pkg.tar.zst
```
```sh
sudo pacman -U ./offhand-companion-any.pkg.tar.zst
```
```sh
rm offhand-companion-any.pkg.tar.zst
```

## Bazzite, Fedora Silverblue and Kinoite (per-user install: no sudo, no reboot)

```sh
cd ~/Downloads
```
```sh
curl -LO https://github.com/Abysmal-Kabal/offhand-linux-companion-releases/releases/latest/download/offhand-companion-per-user.tar.gz
```
```sh
tar -xzf offhand-companion-per-user.tar.gz
```
```sh
sh offhand-companion-*/install.sh
```
```sh
rm -r offhand-companion-per-user.tar.gz offhand-companion-*/
```

This copies the Companion into `~/.local`, so the download can go afterwards. Bazzite already has everything the
Companion needs. To remove it later, download and unpack it again and run `sh install.sh uninstall` from its folder.

## Why sudo

Everywhere except the per-user install, the package goes in system-wide (under `/usr`) and the package manager
fetches the dependencies from the distribution's own repositories; both need administrator rights.

## After installing

Open **Offhand Companion** from your app menu. From here on, you won't need the terminal again.

### Updates: one click

The Companion keeps itself, and the Offhand addon, up to date:

- It checks when you open it, and every few hours while it's open. When a newer Companion or Offhand addon is out,
  the **Check for Updates** button turns green and says **Update Available**.
- **Click it.** The Companion downloads the update, checks it against the release's checksums, installs it, and
  restarts on the new version.
  - **Companion updates** ask for your password, because the Companion is installed system-wide (the Bazzite
    per-user install doesn't ask).
  - **Offhand addon updates** go into the WoW folder the Companion uses: close WoW first. The previous addon folder
    is kept as a backup, and your layout keeps working without spanning again.
- You can click the button any time to check right away.

Versions before 0.8.1 can't update themselves: install once more with the line for your distribution above, and
the button takes over from there.

On GNOME, a layout that splits one display also needs the **Hide Top Bar** extension (install it with Extension
Manager).

**Checking a download** (optional): each release has `SHA256SUMS.txt`; in the folder holding the download,
`curl -LO https://github.com/Abysmal-Kabal/offhand-linux-companion-releases/releases/latest/download/SHA256SUMS.txt` and `sha256sum --check --ignore-missing SHA256SUMS.txt` should say `OK`.

## Testing a build that isn't released (other branches)

Builds from other branches are only in this private repository's Actions, so they need a GitHub login with access
to it, through the GitHub CLI (`gh`, from the distribution's packages; `github-cli` on Arch, `brew install gh` on
Bazzite):

```sh
gh auth login
```
```sh
RUN=$(gh api "repos/Abysmal-Kabal/offhand-linux-companion/actions/workflows/linux-app.yml/runs?branch=BRANCH&status=success&per_page=1" -q '.workflow_runs[0].id')
```
```sh
gh run download "$RUN" -R Abysmal-Kabal/offhand-linux-companion -n deb -D ~/Downloads/offhand-companion
```

Replace `BRANCH` with the branch, and `deb` with `rpm-fedora`, `rpm-opensuse`, `arch` or `per-user-install`. Then
install from `~/Downloads/offhand-companion` with the same install command as above, and `rm -r
~/Downloads/offhand-companion` afterwards.
