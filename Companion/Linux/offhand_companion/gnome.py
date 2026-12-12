"""Temporarily hide the GNOME dock and top bar when the player opts in."""
from __future__ import annotations

import fcntl
import json
import os
from pathlib import Path
import shutil
from . import topology
import subprocess
from typing import List

HIDE_TOP_BAR = "hidetopbar@mathieu.bidon.ca"     # extensions.gnome.org/extension/545/hide-top-bar
DOCK = "org.gnome.shell.extensions.dash-to-dock"  # Ubuntu Dock (and Dash to Dock)


def _run(cmd: List[str], timeout: float = 15) -> subprocess.CompletedProcess:
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired) as e:
        return subprocess.CompletedProcess(cmd, 1, "", str(e))


def gnome_session() -> bool:
    import os
    return "GNOME" in (os.environ.get("XDG_CURRENT_DESKTOP") or "").upper()


def set_dock_hidden(hidden: bool) -> bool:
    """Ubuntu Dock / Dash to Dock: hides itself until the pointer reaches it (Ubuntu's "Auto-hide the Dock")."""
    if not shutil.which("gsettings") or _run(["gsettings", "get", DOCK, "dock-fixed"]).returncode != 0:
        return False                                   # no such dock here
    return _run(["gsettings", "set", DOCK, "dock-fixed", "false" if hidden else "true"]).returncode == 0


def top_bar_installed() -> bool:
    return bool(shutil.which("gnome-extensions")) and _run(["gnome-extensions", "info", HIDE_TOP_BAR]).returncode == 0


def set_top_bar_hidden(hidden: bool) -> bool:
    if not top_bar_installed():
        return False
    return _run(["gnome-extensions", "enable" if hidden else "disable", HIDE_TOP_BAR]).returncode == 0


def while_playing(playing: bool) -> None:
    """WoW running: dock and top bar hide; WoW closed: both back as GNOME normally has them."""
    state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "offhand-companion"
    state.mkdir(parents=True, exist_ok=True)
    path = state / "gnome-bars.json"
    with (state / "gnome-bars.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        prior = json.loads(path.read_text()) if path.exists() else {}
        if not playing and not prior:
            return
        dock = _run(["gsettings", "get", DOCK, "dock-fixed"])
        enabled = _run(["gnome-extensions", "list", "--enabled"])
        current = {
            "dock": dock.stdout.strip() == "false" if dock.returncode == 0 else None,
            "top": HIDE_TOP_BAR in enabled.stdout.splitlines() if enabled.returncode == 0 and top_bar_installed() else None,
        }
        for key, setter in (("dock", set_dock_hidden), ("top", set_top_bar_hidden)):
            if current[key] is None:
                continue
            if playing:
                if key in prior or current[key]:
                    continue
                prior[key] = current[key]
                topology.write_atomic(str(path), json.dumps(prior))
                setter(True)
            elif key in prior:
                if current[key] == prior[key] or setter(prior[key]):
                    del prior[key]
                    topology.write_atomic(str(path), json.dumps(prior))
        if not prior:
            path.unlink(missing_ok=True)


def extension_on(info: str) -> bool:
    """From "gnome-extensions info": on if its state is ACTIVE/ENABLED or it says "Enabled: Yes"."""
    for line in info.splitlines():
        key, _, value = line.strip().partition(":")
        key, value = key.strip().lower(), value.strip().upper()
        if (key == "state" and value in ("ACTIVE", "ENABLED")) or (key == "enabled" and value == "YES"):
            return True
    return False


def install_top_bar() -> str:
    """Hide Top Bar installed (through GNOME, which asks first), for the watcher to turn on while WoW runs."""
    if top_bar_installed():
        return "Hide Top Bar is installed."
    if not shutil.which("gdbus"):
        return "Install the Hide Top Bar extension (Extension Manager > Browse) for WoW's full height."
    # GNOME's own install: it shows its dialog and waits for the player's answer
    r = _run(["gdbus", "call", "--session", "--dest", "org.gnome.Shell.Extensions",
              "--object-path", "/org/gnome/Shell/Extensions",
              "--method", "org.gnome.Shell.Extensions.InstallRemoteExtension", HIDE_TOP_BAR], timeout=300)
    if r.returncode == 0 and "successful" in r.stdout:
        return "Hide Top Bar installed."
    if "cancelled" in r.stdout:
        return "Hide Top Bar wasn't installed (you said no): while WoW runs, the top bar keeps 32 pixels of its height."
    return ("Couldn't install Hide Top Bar (%s): install it with Extension Manager > Browse."
            % ((r.stderr or r.stdout).strip()[:120] or "no answer"))
