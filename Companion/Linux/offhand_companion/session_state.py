"""Remember which real client and installation a successful operation owns."""
import hashlib
import json
import os
from dataclasses import replace
from pathlib import Path

from . import topology, window
from .geometry import Rect


def state_path(directory, folder):
    key = hashlib.sha256(os.fsencode(os.path.realpath(folder))).hexdigest()
    return Path(directory) / ("session-" + key + ".json")


def load(directory, folder):
    try:
        return json.loads(state_path(directory, folder).read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {}


def store(directory, folder, record):
    topology.write_atomic(str(state_path(directory, folder)), json.dumps(record))


def signature(plan):
    # A package update is not a layout change. Preserve the exact confirmation
    # key written by 0.9.0 without using those versions in the live bridge.
    if plan.controller_aim is False:
        plan = replace(plan, controller_aim=None)
    return topology.lua(plan, "", version="2.1.9-beta.4", platform_version="0.9.0") + str(plan.frame)


def visible_rect(original, displays):
    if not displays:
        raise ValueError("Waiting for a connected display.")
    if original:
        for d in displays:
            if d.frame.intersection(original) == original:
                return original
    monitor = next((d for d in displays if d.primary), displays[0]).frame
    width = min(original.width if original else 1280, monitor.width)
    height = min(original.height if original else 720, monitor.height)
    return Rect(monitor.x + (monitor.width-width)//2, monitor.y + (monitor.height-height)//2, width, height)


def client_folder(wid):
    identity = window.client_identity(wid)
    if identity:
        try:
            folder = Path("/proc/%s/cwd" % identity["pid"]).resolve(strict=True)
            if (folder / "Interface").is_dir():
                return str(folder)
        except OSError:
            pass
    return ""


def forever_restart(selected, folder):
    """Return only a verified new process in the same Forever installation.

    A recreated X window, hidden client, different login or ambiguous set of
    windows always needs an explicit selection.
    """
    if not selected or not folder or Path(folder).name.lower() != "_forever_":
        return None
    pid = selected.get("pid")
    if not isinstance(pid, int) or pid <= 0:
        return None
    ids = window.wow_windows()
    if len(ids) != 1:
        return None
    wid = ids[0]
    new = window.client_identity(wid)
    if (not new or not new.get("pid") or new["pid"] == pid
            or not all(new.get(k) and new[k] == selected.get(k) for k in ("boot", "display"))
            or not str(selected.get("start")).isdigit() or not str(new.get("start")).isdigit()
            or int(new["start"]) <= int(selected["start"])):
        return None
    try:
        os.kill(pid, 0)  # existence check only, no signal is delivered
    except ProcessLookupError:
        pass
    except (OSError, OverflowError):
        return None
    else:
        return None
    if (client_folder(wid) == os.path.realpath(folder)
            and window.find_wow(selected=new) == wid and window.wow_windows() == [wid]
            and window.client_identity(wid) == new):
        return new
    return None


def require_restored(settings):
    from .core import STATE_DIR
    if settings.wow_folder:
        record = load(STATE_DIR, settings.wow_folder)
        previous = record.get("client", {})
        wid = previous.get("window")
        if record.get("active") and wid in window.wow_windows() and window.client_identity(wid) == previous:
            raise ValueError("Restore the spanned window before switching clients or installations.")


def select(settings, wid, folder, *, expected=None):
    require_restored(settings)
    if wid not in window.wow_windows():
        raise ValueError("Choose a running WoW window.")
    identity = window.client_identity(wid)
    if expected is not None and identity != expected:
        raise ValueError("The client changed while the picker was open. Reopen the picker and select it again.")
    if not identity:
        raise ValueError("This desktop did not expose a stable process ID for that window.")
    actual = client_folder(wid)
    if actual and os.path.realpath(folder) != actual:
        raise ValueError("That client is running from " + actual)
    if not (Path(folder) / "Interface").is_dir():
        raise ValueError("Choose this client's installation folder containing Interface.")
    settings.selected_client = identity
    settings.wow_folder = os.path.realpath(folder)
    settings.save()


def check_binding(settings, wid):
    folder = os.path.realpath(settings.wow_folder)
    actual = client_folder(wid)
    if settings.selected_client and window.client_identity(wid) != settings.selected_client:
        raise ValueError("The selected client changed. Select its replacement.")
    if actual and folder != actual:
        raise ValueError("The running window belongs to " + actual + ". Select that installation.")
    if settings.selected_client:
        for other in window.wow_windows():
            if other != wid and client_folder(other) in ("", folder):
                raise ValueError("Another window shares this installation or its folder is unknown. Close it before writing the shared addon layout.")
