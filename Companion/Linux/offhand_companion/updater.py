"""Updates from the public releases repository: find the newest release, and on request download, verify and
install it the same way the Companion was installed (its package manager, or the per-user install).

Only a newer version number counts as an update. Every download is checked against the release's SHA256SUMS.txt
before anything is installed. Installing a system package asks for the administrator password (pkexec), because
the package goes in system-wide; the per-user install needs no password.
"""
import hashlib
import json
import os
import re
import shutil
import subprocess
import tarfile
import tempfile
import time
import urllib.request
import zipfile

from . import __version__, addon

REPO = "N4UX-GIT/Offhand-DualMonitor"
RELEASES = "https://github.com/" + REPO + "/releases"
LINUX_GUIDE = "https://github.com/" + REPO + "/blob/main/Companion/Linux.md"

# what each kind of install downloads (the fixed names the releases repository keeps)
ASSETS = {
    "deb": "offhand-companion_all.deb",
    "fedora": "offhand-companion-fedora.noarch.rpm",
    "opensuse": "offhand-companion-opensuse.noarch.rpm",
    "arch": "offhand-companion-any.pkg.tar.zst",
    "user": "offhand-companion-per-user.tar.gz",
}
SYSTEM_LAUNCHER = "/usr/bin/offhand-companion"
SYSTEM_APP = "/usr/lib/offhand-companion"
HEADERS = {"User-Agent": "Offhand-Linux-Companion/" + __version__}


class UpdateError(ValueError):
    pass


def _get(url, accept="application/vnd.github+json", timeout=20):
    req = urllib.request.Request(url, headers=dict(HEADERS, Accept=accept))
    with urllib.request.urlopen(req, timeout=timeout) as response:
        return response.read()


def _version_of(tag):
    # Addon, Windows Companion and historical probe releases share this repository.
    if not isinstance(tag, str) or not tag.startswith("linux-companion-v"):
        return None
    try:
        return addon.release_key(tag[len("linux-companion-"):])
    except ValueError:
        return None


def newest():
    """(version key, tag, release) of the newest published release, or None when there is none."""
    found = []
    page = 1
    while True:
        try:
            releases = json.loads(_get("https://api.github.com/repos/%s/releases?per_page=100&page=%d" % (REPO, page),
                                       timeout=8))
        except (OSError, ValueError) as exc:
            raise UpdateError("Couldn't reach the releases. Check your connection, or download from " + LINUX_GUIDE) from exc
        for release in releases:
            if release.get("draft") or (release.get("prerelease") and "-beta." not in __version__):
                continue
            key = _version_of(release.get("tag_name", ""))
            if key is None:
                continue
            names = {asset.get("name") for asset in release.get("assets", [])}
            if names.issuperset({"SHA256SUMS.txt", *ASSETS.values()}):
                found.append((key, release["tag_name"], release))
        if len(releases) < 100:
            break
        page += 1
    return max(found, key=lambda item: item[0]) if found else None


def available():
    """The newer release (tag, release), or None when this version is the newest."""
    best = newest()
    if best is None or best[0] <= addon.release_key(__version__):
        return None
    return best[1], best[2]


def check_message():
    best = newest()
    if best is None:
        return "No eligible Linux update found. " + LINUX_GUIDE
    if best[0] > addon.release_key(__version__):
        return "Update available: %s (you have %s). %s/tag/%s" % (best[1], __version__, RELEASES, best[1])
    return "Up to date (%s is the newest release)." % __version__


# --- how this copy was installed --------------------------------------------------------------------------------

def _quiet(cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=20)
    except (OSError, subprocess.SubprocessError):
        return None


def _os_release():
    ids = ""
    try:
        with open("/etc/os-release", encoding="utf-8") as f:
            for line in f:
                key, _, value = line.strip().partition("=")
                if key in ("ID", "ID_LIKE"):
                    ids += " " + value.strip('"').lower()
    except OSError:
        pass
    return ids


def user_app_dir():
    return os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share"), "offhand-companion")


def install_kind(app_dir=None):
    """'deb', 'fedora', 'opensuse', 'arch' or 'user', from where this copy runs and which package manager owns it;
    None when it runs from somewhere else (a source checkout), which can't be updated automatically."""
    here = os.path.realpath(app_dir or os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    if here == os.path.realpath(user_app_dir()):
        return "user"
    if here != SYSTEM_APP:
        return None
    if shutil.which("dpkg-query"):
        r = _quiet(["dpkg-query", "-W", "-f=${Status}", "offhand-companion"])
        if r is not None and r.returncode == 0 and "install ok installed" in r.stdout:
            return "deb"
    if shutil.which("pacman"):
        r = _quiet(["pacman", "-Q", "offhand-companion"])
        if r is not None and r.returncode == 0:
            return "arch"
    if shutil.which("rpm"):
        r = _quiet(["rpm", "-q", "offhand-companion"])
        if r is not None and r.returncode == 0:
            return "opensuse" if "suse" in _os_release() else "fedora"
    return None


def install_command(kind, path):
    """The command that installs a downloaded package (system packages through pkexec: it asks for the
    administrator password, as the package goes in system-wide)."""
    return {
        "deb": ["pkexec", "apt-get", "install", "-y", path],
        "fedora": ["pkexec", "dnf", "install", "-y", path],
        "opensuse": ["pkexec", "zypper", "--non-interactive", "install", "--allow-unsigned-rpm", path],
        "arch": ["pkexec", "pacman", "-U", "--noconfirm", path],
    }[kind]


def launcher(kind):
    return os.path.expanduser("~/.local/bin/offhand-companion") if kind == "user" else SYSTEM_LAUNCHER


# --- download, verify, install ----------------------------------------------------------------------------------

def _find(release, name):
    for asset in release.get("assets", []):
        if asset.get("name") == name:
            return asset
    return None


def _download_url(asset):
    """The asset's download address, only over https (urllib would otherwise also open file: and ftp: addresses)."""
    url = str(asset.get("browser_download_url") or "")
    if not url.startswith("https://"):
        raise UpdateError("The release lists %s at an address that isn't https; nothing installed." % asset.get("name"))
    return url


def _asset(release, name):
    asset = _find(release, name)
    if asset is None:
        raise UpdateError("The release has no %s. Download it from %s" % (name, LINUX_GUIDE))
    return _download_url(asset)


def _expected_sha256(release, name, sums_name):
    """The file's SHA-256: from the release's checksums file, or, when the release has none, from GitHub's own
    record of the uploaded file (every release asset carries a "sha256:..." digest)."""
    sums_asset = _find(release, sums_name)
    if sums_asset is not None:
        sums = _get(_download_url(sums_asset), accept="application/octet-stream").decode("utf-8-sig")
        for line in sums.splitlines():
            parts = line.split()
            if len(parts) == 2 and parts[1].lstrip("*") == name:      # "<sha256>  <name>" (either case)
                return parts[0].lower()
        raise UpdateError("The release's checksums don't list %s; nothing installed." % name)
    digest = str((_find(release, name) or {}).get("digest") or "")
    if re.fullmatch(r"sha256:[0-9a-fA-F]{64}", digest):
        return digest[7:].lower()
    raise UpdateError("The release has no checksum for %s, so the download can't be checked; nothing installed." % name)


def _verified_download(release, name, folder, sums_name="SHA256SUMS.txt"):
    if _find(release, name) is None:
        raise UpdateError("The release has no %s." % name)
    expected = _expected_sha256(release, name, sums_name)
    data = _get(_asset(release, name), accept="application/octet-stream", timeout=120)
    if hashlib.sha256(data).hexdigest() != expected:
        raise UpdateError("The download didn't match its checksum; nothing installed. Try again later.")
    path = os.path.join(folder, name)
    with open(path, "wb") as f:
        f.write(data)
    os.chmod(path, 0o644)          # readable by the package manager's own user (apt's "_apt")
    return path


def install_update(say=print, kind=None):
    """Installs the newest release if it is newer. Returns the launcher to restart with, or None when already up to
    date. Raises UpdateError (with what to do instead) when it can't."""
    found = available()
    if found is None:
        say("Up to date (%s is the newest release)." % __version__)
        return None
    tag, release = found
    kind = kind or install_kind()
    if kind is None:
        raise UpdateError("Update %s is available, but this copy wasn't installed from a package, so it can't update "
                          "itself. Download it from %s/tag/%s" % (tag, RELEASES, tag))
    if kind != "user" and not shutil.which("pkexec"):
        raise UpdateError("Update %s is available. Installing it needs pkexec (polkit) to ask for your password; "
                          "install it with the commands at %s" % (tag, LINUX_GUIDE))
    say("Downloading %s..." % tag)
    folder = tempfile.mkdtemp(prefix="offhand-update-")
    os.chmod(folder, 0o755)
    try:
        try:
            path = _verified_download(release, ASSETS[kind], folder)
        except UpdateError as exc:
            raise UpdateError("%s Download it from %s" % (exc, LINUX_GUIDE)) from exc
        if kind == "user":
            say("Installing %s for this user..." % tag)
            with tarfile.open(path) as tar:
                members = [m for m in tar.getmembers()
                           if not (m.name.startswith("/") or ".." in m.name.split("/")) and (m.isfile() or m.isdir())]
                if hasattr(tarfile, "data_filter"):
                    tar.extractall(folder, members=members, filter="data")
                else:
                    tar.extractall(folder, members=members)
            scripts = [os.path.join(folder, d, "install.sh") for d in os.listdir(folder)
                       if os.path.isfile(os.path.join(folder, d, "install.sh"))]
            if not scripts:
                raise UpdateError("The download has no install.sh; nothing installed.")
            cmd = ["sh", scripts[0]]
        else:
            say("Installing %s: enter your password when asked (the package installs system-wide)." % tag)
            cmd = install_command(kind, path)
        try:
            r = subprocess.run(cmd, capture_output=True, text=True, timeout=900)
        except (OSError, subprocess.SubprocessError) as exc:
            raise UpdateError("Couldn't run the installer: %s" % exc) from exc
        if r.returncode in (126, 127) and cmd[0] == "pkexec":
            raise UpdateError("Update cancelled: the password prompt was closed or refused. Nothing changed.")
        if r.returncode != 0:
            detail = (r.stderr or r.stdout).strip().splitlines()[-3:]
            raise UpdateError("The installer stopped (%d): %s" % (r.returncode, " | ".join(detail) or "no details"))
    finally:
        shutil.rmtree(folder, ignore_errors=True)       # the download doesn't stay behind
    say("Installed %s." % tag)
    return launcher(kind)


# --- the Offhand addon: N4UX's releases ----------------------------------------------------------------------------

ADDON_REPO = REPO
ADDON_RELEASES = "https://github.com/" + ADDON_REPO + "/releases"
_ADDON_ZIP = re.compile(r"Offhand-v(\d+\.\d+\.\d+(?:-beta\.\d+)?)\.zip")


def installed_addon_version(status):
    """'2.1.5-beta.42' from the installed toc (Version plus X-Offhand-Release), or None."""
    if status is None or not getattr(status, "installed", False) or not status.version:
        return None
    release = status.release or ""
    return status.version + ("-" + release if re.fullmatch(r"beta\.\d+", release) else "")


def addon_update(status):
    """(version, release page) of a newer Offhand addon than the installed one, or None. Each addon release carries
    'Offhand-v<version>.zip' (Companion-only releases don't), which is what tells the addon's version."""
    found = _addon_newer(status)
    return (found[0], found[1]) if found else None


def _addon_newer(status):
    """(version, release page, release) of a newer addon, or None."""
    current = installed_addon_version(status)
    if current is None:
        return None
    try:
        mine = addon.release_key(current)
    except ValueError:
        return None
    beta = "-beta." in current
    try:
        releases = json.loads(_get("https://api.github.com/repos/%s/releases?per_page=30" % ADDON_REPO, timeout=8))
    except (OSError, ValueError) as exc:
        raise UpdateError("Couldn't reach the Offhand releases.") from exc
    best = None
    for release in releases:
        if release.get("draft") or (release.get("prerelease") and not beta):
            continue
        for asset in release.get("assets", []):
            m = _ADDON_ZIP.fullmatch(asset.get("name", ""))
            if m:
                key = addon.release_key(m[1])
                if best is None or key > best[0]:
                    best = (key, m[1], release.get("html_url") or ADDON_RELEASES, release)
    return (best[1], best[2], best[3]) if best and best[0] > mine else None


# files the Companion itself writes into the addon: carried over to the new addon folder, so the confirmed layout
# (and a Forever recovery snapshot) keep working without spanning again
COMPANION_FILES = ("CompanionTopology.lua", "ForeverState.lua")
from .window import WOW_EXE as _WOW    # Wow.exe, WowClassic.exe, ... anywhere


def wow_running(cmdlines=None):
    from . import helper
    for c in (cmdlines if cmdlines is not None else helper._cmdlines()):
        if _WOW.search(c):
            return True
    return False


def install_addon(status, wow_folder, backup_root, say=print, cmdlines=None):
    """Download the newer Offhand addon, check it against the release's checksums, and put it in this WoW's
    Interface/AddOns/Offhand. The old folder is kept in backup_root (outside WoW). Returns the version installed,
    or None when the addon is already the newest. Raises UpdateError (nothing changed) when it can't."""
    found = _addon_newer(status)
    if found is None:
        return None
    version, page, release = found
    if wow_running(cmdlines):
        raise UpdateError("Offhand addon v%s is available: close WoW, then click again to install it." % version)
    addons = os.path.join(wow_folder, "Interface", "AddOns")
    target = os.path.join(addons, "Offhand")
    if not os.path.isdir(addons):
        raise UpdateError("WoW's Interface/AddOns folder wasn't found in %s." % wow_folder)
    say("Downloading Offhand addon v%s..." % version)
    work = tempfile.mkdtemp(prefix="offhand-addon-")
    try:
        name = "Offhand-v%s.zip" % version
        try:
            path = _verified_download(release, name, work, sums_name="checksums-sha256.txt")
        except UpdateError as exc:
            raise UpdateError("Offhand addon v%s: %s Download it by hand: %s" % (version, exc, page)) from exc
        unpacked = os.path.join(work, "unpacked")
        with zipfile.ZipFile(path) as z:
            for entry in z.infolist():
                parts = entry.filename.replace("\\", "/").split("/")
                if parts[0] != "Offhand" or ".." in parts or entry.filename.startswith("/"):
                    raise UpdateError("The addon download has unexpected files; nothing installed.")
            z.extractall(unpacked)
        fresh = os.path.join(unpacked, "Offhand")
        if not os.path.isfile(os.path.join(fresh, "Offhand.toc")):
            raise UpdateError("The addon download has no Offhand.toc; nothing installed.")
        if os.path.isdir(os.path.join(target, "Core")):
            os.makedirs(os.path.join(fresh, "Core"), exist_ok=True)
            for f in COMPANION_FILES:
                old = os.path.join(target, "Core", f)
                if os.path.isfile(old):
                    shutil.copy2(old, os.path.join(fresh, "Core", f))
        say("Installing Offhand addon v%s..." % version)
        backup = None
        if os.path.exists(target):
            os.makedirs(backup_root, exist_ok=True)
            backup = os.path.join(backup_root, "Offhand-before-v%s-%s" % (version, time.strftime("%Y%m%d-%H%M%S")))
            shutil.move(target, backup)
        try:
            shutil.move(fresh, target)
        except OSError as exc:
            if backup and not os.path.exists(target):
                shutil.move(backup, target)        # put the old addon back
            raise UpdateError("Couldn't put the new addon in place (%s); the old one is back." % exc) from exc
        # keep the two newest backups (by when they were made: the name's ending; its version sorts 2.1.10 before 2.1.9)
        old = sorted((d for d in os.listdir(backup_root) if d.startswith("Offhand-before-")),
                     key=lambda d: d[-15:]) if backup else []
        for d in old[:-2]:
            shutil.rmtree(os.path.join(backup_root, d), ignore_errors=True)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    say("Installed Offhand addon v%s%s." % (version, " (the old one is saved in %s)" % backup if backup else ""))
    return version


def scan(status):
    """For the periodic check: {'companion': tag or None, 'addon': (version, page) or None}. Quiet: an unreachable
    server just means nothing new is shown this time."""
    found = {"companion": None, "addon": None}
    try:
        newer = available()
        found["companion"] = newer[0] if newer else None
    except (UpdateError, ValueError):
        pass
    try:
        found["addon"] = addon_update(status)
    except (UpdateError, ValueError):
        pass
    return found
