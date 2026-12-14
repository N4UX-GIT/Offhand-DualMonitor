# Install Offhand Companion on Linux

Choose one package from [Linux Companion 0.9.0](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/linux-companion-v0.9.0).
Run the commands for your system in a fresh download folder. A checksum
failure means you should stop and download the files again. WoW and your
Wine or Proton setup must already work.

## Ubuntu 22.04+, Debian 12+, Linux Mint, Pop!_OS, Zorin, elementary

```sh
mkdir -p ~/Downloads
cd "$(mktemp -d ~/Downloads/offhand.XXXXXXXX)" || exit 1
curl -fLO https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/linux-companion-v0.9.0/SHA256SUMS.txt || exit 1
curl -fLO https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/linux-companion-v0.9.0/offhand-companion_all.deb || exit 1
sha256sum --check --ignore-missing SHA256SUMS.txt || exit 1
sudo apt install ./offhand-companion_all.deb
```

## Fedora 38+, Nobara, Ultramarine

```sh
mkdir -p ~/Downloads
cd "$(mktemp -d ~/Downloads/offhand.XXXXXXXX)" || exit 1
curl -fLO https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/linux-companion-v0.9.0/SHA256SUMS.txt || exit 1
curl -fLO https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/linux-companion-v0.9.0/offhand-companion-fedora.noarch.rpm || exit 1
sha256sum --check --ignore-missing SHA256SUMS.txt || exit 1
sudo dnf install ./offhand-companion-fedora.noarch.rpm
```

## openSUSE Tumbleweed, GeckoLinux

```sh
mkdir -p ~/Downloads
cd "$(mktemp -d ~/Downloads/offhand.XXXXXXXX)" || exit 1
curl -fLO https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/linux-companion-v0.9.0/SHA256SUMS.txt || exit 1
curl -fLO https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/linux-companion-v0.9.0/offhand-companion-opensuse.noarch.rpm || exit 1
sha256sum --check --ignore-missing SHA256SUMS.txt || exit 1
sudo zypper install --allow-unsigned-rpm ./offhand-companion-opensuse.noarch.rpm
```

`--allow-unsigned-rpm`: the package isn't signed by a repository, and zypper won't install it without this.

## Arch, Manjaro, EndeavourOS, CachyOS, Garuda

```sh
mkdir -p ~/Downloads
cd "$(mktemp -d ~/Downloads/offhand.XXXXXXXX)" || exit 1
curl -fLO https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/linux-companion-v0.9.0/SHA256SUMS.txt || exit 1
curl -fLO https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/linux-companion-v0.9.0/offhand-companion-any.pkg.tar.zst || exit 1
sha256sum --check --ignore-missing SHA256SUMS.txt || exit 1
sudo pacman -U ./offhand-companion-any.pkg.tar.zst
```

## Bazzite, Fedora Silverblue and Kinoite (per-user install: no sudo, no reboot)

```sh
mkdir -p ~/Downloads
cd "$(mktemp -d ~/Downloads/offhand.XXXXXXXX)" || exit 1
curl -fLO https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/linux-companion-v0.9.0/SHA256SUMS.txt || exit 1
curl -fLO https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/linux-companion-v0.9.0/offhand-companion-per-user.tar.gz || exit 1
sha256sum --check --ignore-missing SHA256SUMS.txt || exit 1
tar -xzf offhand-companion-per-user.tar.gz
sh offhand-companion-0.9.0/install.sh
```

This copies the Companion into `~/.local`, so the download can go afterwards. Bazzite already has everything the
Companion needs. To remove it later, download and unpack it again and run `sh install.sh uninstall` from its folder.

## Why sudo

Everywhere except the per-user install, the package goes in system-wide (under `/usr`) and the package manager
fetches the dependencies from the distribution's own repositories; both need administrator rights.

## After installing

Start WoW in Windowed mode and open **Offhand Companion**. Confirm the
WoW folder and Mainhand display, click **Span WoW Now** and type `/reload`
in WoW. Choose **Restore Window** to undo. See [Getting started](GETTING_STARTED.md)
for Lutris setup and troubleshooting.

If you already run 0.9.0, keep your installation. Its update button still
uses the original feed. Check the [official Linux guide](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/main/Companion/Linux.md)
for subsequent packages. Close WoW before updating the addon.
