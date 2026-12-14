"""Read-only compositor diagnostics, launch actions and user-initiated release checks (see updater)."""
import json
import os
import shutil
import subprocess


def updates():
    """The check only (the window's Check for Updates also installs; see updater)."""
    from . import updater
    return updater.check_message()


def output_info():
    desktop = os.environ.get("XDG_CURRENT_DESKTOP", "").upper()
    if "KDE" in desktop and shutil.which("kscreen-doctor"):
        try:
            r = subprocess.run(["kscreen-doctor", "-j"], timeout=4, capture_output=True, text=True, check=True)
            return {o["name"]: (o.get("scale"), o.get("hdr"))
                    for o in json.loads(r.stdout)["outputs"] if o.get("enabled")}
        except (OSError, ValueError, KeyError, subprocess.SubprocessError):
            return {}
    if "GNOME" in desktop:
        try:
            from gi.repository import Gio
            bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
            state = bus.call_sync("org.gnome.Mutter.DisplayConfig", "/org/gnome/Mutter/DisplayConfig",
                                  "org.gnome.Mutter.DisplayConfig", "GetCurrentState", None, None,
                                  Gio.DBusCallFlags.NONE, 2500, None).unpack()
            color = {spec[0]: {0: False, 1: True, 2: False}.get(props.get("color-mode"))
                     for spec, modes, props in state[1]}
            return {spec[0]: (scale, color.get(spec[0])) for x, y, scale, transform, primary, specs, props
                    in state[2] for spec in specs}
        except (ImportError, ValueError, RuntimeError):
            return {}
        except Exception:  # GLib.Error when the compositor does not expose this interface
            return {}
    return {}


def diagnostic_lines():
    info = output_info()
    lines = []
    for name, (scale, hdr) in info.items():
        scaling = "%.0f%%" % (scale*100) if isinstance(scale, (int, float)) else "unknown"
        color = {True: "HDR", False: "SDR"}.get(hdr, "unknown")
        lines.append("%s: desktop scale %s, active color mode %s" % (name, scaling, color))
    if {hdr for _, hdr in info.values()} >= {True, False}:
        lines.append("Mixed HDR and SDR outputs: compare brightness on each display.")
    return lines or ["Per-output scale and active HDR mode unavailable from this session."]


def tray():
    if not shutil.which("yad"):
        raise ValueError("Install yad for a tray icon, or use the Offhand application launcher actions.")
    return subprocess.call(["yad", "--notification", "--image=offhand-companion", "--text=Offhand Companion",
                            "--command=offhand-companion app",
                            "--menu=Open!offhand-companion app|Span!offhand-companion span|Restore!offhand-companion restore|Pause!offhand-companion pause|Resume!offhand-companion resume|Quit tray!quit"])
