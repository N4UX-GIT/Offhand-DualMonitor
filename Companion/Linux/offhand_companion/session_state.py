"""Remember which real client and installation a successful operation owns."""
import hashlib
import json
import os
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
    return topology.lua(plan, "") + str(plan.frame)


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
