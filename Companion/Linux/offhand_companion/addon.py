"""Where WoW Forever is (inside a Wine, Proton, Lutris or Bottles prefix) and what its Offhand addon supports."""
from __future__ import annotations

import glob
import json
import re
import os
from dataclasses import dataclass, field
from typing import Dict, List, Optional

# Inside a Windows drive (a prefix's drive_c): where Battle.net puts WoW (its default, or a folder the player
# picked up to two levels down)
EDITIONS = {
    "_forever_": "Forever", "_retail_": "Mainline", "_classic_": "Classic",
    "_classic_era_": "Vanilla", "_anniversary_": "Vanilla",
    "_classic_ptr_": "Classic", "_ptr_": "Mainline", "_beta_": "Mainline",
}
_IN_DRIVE = [prefix + "World of Warcraft/" + edition
             for prefix in ("", "*/", "*/*/") for edition in EDITIONS] \
    + [prefix + "Ascension Launcher/resources/ascension-live"           # Project Ascension (Conquest of Azeroth)
       for prefix in ("", "*/", "*/*/")]

# Release of the shared bridge contract implemented here. The Linux app has its own version.
BRIDGE_VERSION = "2.1.9-beta.11"


def release_key(value):
    m = re.fullmatch(r"v?(\d+)\.(\d+)\.(\d+)(?:-beta\.(\d+))?", value, re.I)
    if not m:
        raise ValueError("Unrecognized Companion version " + value)
    return tuple(map(int, m.groups()[:3])) + (m[4] is None, int(m[4] or 0))


# Prefixes: where Wine, Lutris, Steam (Proton), Bottles and their Flatpaks keep their Windows drives
_PREFIX_DRIVES = [
    "~/.wine/drive_c",
    "~/Games/*/drive_c",                                                         # Lutris's default
    "~/Games/*/*/drive_c",
    "~/.local/share/lutris/prefixes/*/drive_c",
    "~/.var/app/net.lutris.Lutris/data/lutris/prefixes/*/drive_c",
    "~/.local/share/Steam/steamapps/compatdata/*/pfx/drive_c",                   # Proton
    "~/.steam/steam/steamapps/compatdata/*/pfx/drive_c",
    "~/.steam/debian-installation/steamapps/compatdata/*/pfx/drive_c",
    "~/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/compatdata/*/pfx/drive_c",
    "~/.local/share/bottles/bottles/*/drive_c",                                  # Bottles
    "~/.var/app/com.usebottles.bottles/data/bottles/bottles/*/drive_c",
    "~/.local/share/wineprefixes/*/drive_c",
    "~/.local/share/Faugus/prefixes/*/drive_c",
    "~/Faugus/*/drive_c",                                                        # Faugus Launcher (UMU)
    "~/.config/faugus-launcher/prefixes/*/drive_c",                              # (its older default)
    "~/Games/umu/*/drive_c",                                                     # UMU's own default
]

# Faugus Launcher keeps its games in a list naming each game's prefix, and a default prefix folder in its settings
# (wherever the player chose); the Flatpak keeps both in its own config folder
_FAUGUS_CONFIG = [
    "~/.config/faugus-launcher",
    "~/.var/app/io.github.Faugus.faugus-launcher/config/faugus-launcher",
]


def faugus_prefix_drives(home: str) -> List[str]:
    """The drive_c of every Faugus Launcher prefix: each game's own, and those in Faugus's default prefix folder."""
    drives = []
    for config in _FAUGUS_CONFIG:
        config = config.replace("~", home, 1)
        try:
            with open(os.path.join(config, "games.json"), encoding="utf-8") as f:
                games = json.load(f)
        except (OSError, ValueError):
            games = []
        for game in games if isinstance(games, list) else []:
            prefix = game.get("prefix") if isinstance(game, dict) else None
            if isinstance(prefix, str) and prefix.strip():
                drives.append(os.path.join(os.path.expanduser(prefix.strip()), "drive_c"))
        try:
            with open(os.path.join(config, "config.ini"), encoding="utf-8") as f:
                for line in f:
                    key, _, value = line.partition("=")
                    if key.strip() == "default-prefix" and value.strip():
                        folder = os.path.expanduser(value.strip().strip('"'))
                        drives.extend(glob.glob(os.path.join(glob.escape(folder), "*", "drive_c")))
        except OSError:
            pass
    return list(dict.fromkeys(drives))


# Lutris keeps a small file per installed game, naming its Wine prefix (wherever the player put it, on any drive)
_LUTRIS_GAMES = [
    "~/.config/lutris/games/*.yml",
    "~/.local/share/lutris/games/*.yml",
    "~/.var/app/net.lutris.Lutris/config/lutris/games/*.yml",
    "~/.var/app/net.lutris.Lutris/data/lutris/games/*.yml",
]


_LUTRIS_DB = [
    "~/.local/share/lutris/pga.db",
    "~/.var/app/net.lutris.Lutris/data/lutris/pga.db",
]


def lutris_db_folders(home: str) -> List[str]:
    """The install folder of every game in Lutris's library (its pga.db), read only."""
    import sqlite3
    folders = []
    for pattern in _LUTRIS_DB:
        path = pattern.replace("~", home, 1)
        if not os.path.exists(path):
            continue
        try:
            con = sqlite3.connect("file:%s?mode=ro" % path, uri=True, timeout=1)
            try:
                folders += [r[0] for r in con.execute("SELECT directory FROM games") if r[0]]
            finally:
                con.close()
        except sqlite3.Error:
            continue
    return folders


def lutris_prefix_drives(home: str) -> List[str]:
    """drive_c of every Wine prefix Lutris has installed a game into."""
    drives = [os.path.join(os.path.expanduser(f), "drive_c") for f in lutris_db_folders(home)]
    for pattern in _LUTRIS_GAMES:
        for path in glob.glob(pattern.replace("~", home, 1)):
            try:
                with open(path, encoding="utf-8", errors="replace") as f:
                    text = f.read()
            except OSError:
                continue
            for line in text.splitlines():
                key, _, value = line.strip().partition(":")
                if key == "prefix" and value.strip():
                    prefix = os.path.expanduser(value.strip().strip("'\""))
                    drives.append(os.path.join(prefix, "drive_c"))
    return drives


def candidate_folders(home: Optional[str] = None) -> List[str]:
    """Every WoW Forever folder found in the usual places, most recently used first."""
    home = home or os.path.expanduser("~")
    found = []
    seen = set()
    patterns = [d.replace("~", home, 1) for d in _PREFIX_DRIVES] + [glob.escape(d) for d in lutris_prefix_drives(home)] \
        + [glob.escape(d) for d in faugus_prefix_drives(home)]
    for pattern in patterns:
        for drive in glob.glob(pattern):
            for inside in _IN_DRIVE:
                for folder in glob.glob(os.path.join(glob.escape(drive), inside)):
                    real = os.path.realpath(folder)
                    if os.path.isdir(folder) and real not in seen:
                        seen.add(real)
                        found.append(folder)
    found.sort(key=lambda f: _last_used(f), reverse=True)
    return found


def _last_used(folder: str) -> float:
    for name in ("WTF/Config.wtf", "Interface/AddOns", ""):
        try:
            return os.path.getmtime(os.path.join(folder, name))
        except OSError:
            continue
    return 0.0


def metadata(toc_text: str) -> Dict[str, str]:
    """'## Key: value' lines of a TOC."""
    out = {}
    for raw in toc_text.splitlines():
        line = raw.strip()
        if not line.startswith("##") or ":" not in line:
            continue
        key, value = line[2:].split(":", 1)
        key = key.strip()
        if key:
            out[key] = value.strip()
    return out


@dataclass
class AddonStatus:
    installed: bool
    version: Optional[str] = None
    release: Optional[str] = None
    schemas: List[int] = field(default_factory=list)
    max_workspaces: int = 0
    incompatibility: str = ""

    @property
    def supports_dual_display(self) -> bool:
        return self.installed and not self.incompatibility and (not self.schemas or 1 in self.schemas)

    @property
    def label(self) -> str:
        if not self.installed:
            return "not installed"
        v = self.version or "?"
        return v + ((" " + self.release) if self.release else "")


def status_from_toc(text: Optional[str], core_exists: bool) -> AddonStatus:
    if not core_exists or text is None:
        return AddonStatus(installed=False)
    m = metadata(text)
    schemas = []
    for raw in (m.get("X-Offhand-Topology-Schemas") or "").split(","):
        part = raw.strip()
        if part.isdigit():
            schemas.append(int(part))
    try:
        max_ws = int(m.get("X-Offhand-Max-Workspaces") or 0)
    except ValueError:
        max_ws = 0
    problem = ""
    protocol = m.get("X-Offhand-Companion-Protocol")
    legacy = m.get("X-Offhand-Companion-Version") == "2.1.2"
    if protocol is None and not legacy:
        problem = "Installed addon does not declare its Companion protocol."
    elif protocol is not None and protocol != "1":
        problem = "Unsupported addon protocol " + protocol
    minimum = m.get("X-Offhand-Companion-Min-Version")
    if protocol == "1" and not minimum and not legacy:
        problem = "Installed addon does not declare its minimum Companion version."
    if minimum:
        try:
            if release_key(minimum) > release_key(BRIDGE_VERSION):
                problem = "Addon requires a newer bridge contract: " + minimum
        except ValueError as exc:
            problem = str(exc)
    if "X-Offhand-Topology-Schemas" in m and not schemas:
        problem = "Installed addon declares no recognizable topology schemas."
    return AddonStatus(incompatibility=problem, installed=True, version=m.get("Version"), release=m.get("X-Offhand-Release"),
                       schemas=schemas, max_workspaces=max_ws)


def wow_display_settings(wow_folder: str) -> Dict[str, str]:
    """WoW's display settings (WTF/Config.wtf), keys lower-cased: gxmaximize, gxwindowedresolution..."""
    out = {}
    try:
        with open(os.path.join(wow_folder, "WTF", "Config.wtf"), encoding="utf-8", errors="replace") as f:
            for line in f:
                parts = line.strip().split(None, 2)
                if len(parts) == 3 and parts[0].upper() == "SET" and parts[1].lower().startswith("gx"):
                    out[parts[1].lower()] = parts[2].strip().strip('"')
    except OSError:
        pass
    return out


def display_mode_problem(settings: Dict[str, str]) -> Optional[str]:
    """Why WoW's display mode doesn't suit Offhand, or None. Offhand's setup requires plain Windowed
    (gxMaximize 0); exclusive Fullscreen can't span at all."""
    if not settings:
        return None
    if settings.get("gxwindow") == "0":
        return "WoW is in exclusive Fullscreen, which can't span. Set Display Mode to Windowed in WoW's menu."
    if settings.get("gxmaximize") == "1":
        return ("WoW's Display Mode is Windowed (Fullscreen). If scenery and text look blurry across displays, "
                "use Restore Window, apply plain Windowed in WoW's Graphics settings, then span again.")
    return None


class AddonInstall:
    """Offhand inside a WoW Forever folder."""

    def __init__(self, wow_folder: str):
        self.wow_folder = wow_folder

    @property
    def addon_folder(self) -> str:
        return os.path.join(self.wow_folder, "Interface", "AddOns", "Offhand")

    @property
    def core_folder(self) -> str:
        return os.path.join(self.addon_folder, "Core")

    @property
    def topology_file(self) -> str:
        return os.path.join(self.core_folder, "CompanionTopology.lua")

    def status(self) -> AddonStatus:
        text = None
        edition = EDITIONS.get(os.path.basename(os.path.normpath(self.wow_folder)))
        names = ["Offhand_" + edition + ".toc"] if edition else []
        for name in names + ["Offhand.toc"]:
            try:
                with open(os.path.join(self.addon_folder, name), encoding="utf-8", errors="replace") as f:
                    text = f.read()
                break
            except OSError:
                continue
        return status_from_toc(text, os.path.isdir(self.core_folder))
