"""Finding WoW's window and stretching it over the two displays.

WoW runs in Wine or Proton, so its window is an X11 window: on X11 desktops, and on Wayland desktops through
XWayland. Three ways to place it, tried in this order:

1. KDE Plasma on Wayland: a small KWin script, sent over D-Bus (KWin doesn't take X11 placement requests
   for windows bigger than a screen there).
2. Full screen over chosen monitors (_NET_WM_FULLSCREEN_MONITORS): the window manager itself stretches WoW
   over exactly those displays, with no border. GNOME, KDE, Xfce, Cinnamon and MATE support it.
3. A borderless window, moved and sized in one request (_NET_MOVERESIZE_WINDOW).

Each way is used only if the window manager says it supports it (_NET_SUPPORTED). Afterwards the window's
real place is read back, and the layout file is written from where it really is. Where WoW was before is
kept, so Restore puts it back exactly. (The checks before acting, the one-request move and the exact restore
follow N4UX's Offhand Linux probe.)
Only the window is touched: nothing is sent to the game itself.
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import tempfile
import threading
import time
from contextlib import contextmanager
from dataclasses import dataclass
from typing import List, Optional

from .geometry import Display, Rect

# Wine names a window's class after the program. Only a whole class part counts, never the title, so the
# Battle.net launcher or a browser tab about WoW is never taken for the game. (The same rule as N4UX's
# Offhand Linux probe, MIT, (c) N4UX.)
_GAME_CLASS = re.compile(r"^(?:wow(?:classic(?:era|t|b)?|forever|t|b)?|ascension)\.exe$", re.I)   # Ascension.exe: Project Ascension (Conquest of Azeroth)
# Proton (Steam, including Battle.net added as a non-Steam game; UMU launchers such as Faugus) names every window in
# the prefix after the Steam app: "steam_app_<id>", or "steam_app_default" when UMU has no game ID, so WoW's and
# Battle.net's windows look alike; the title or the program tells them apart
_PROTON_CLASS = re.compile(r"^steam_app_[\w-]+$|^steam_proton$", re.I)   # steam_app_<id>; steam_app_default (UMU: Faugus...)
WOW_TITLE = "world of warcraft"


def _run(args: List[str], timeout: float = 5) -> subprocess.CompletedProcess:
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.SubprocessError) as e:
        return subprocess.CompletedProcess(args, 127, "", str(e))


@dataclass
class Session:
    kind: str          # "x11" or "wayland"
    desktop: str       # "KDE", "GNOME", "XFCE"... (XDG_CURRENT_DESKTOP's first word)

    @property
    def label(self) -> str:
        kind = "Wayland" if self.kind == "wayland" else "X11"
        return "%s on %s" % (self.desktop.split(":")[-1] or "Unknown desktop", kind)

    @property
    def kde_wayland(self) -> bool:
        return self.kind == "wayland" and "KDE" in self.desktop.upper()

    @property
    def gnome_wayland(self) -> bool:
        return self.kind == "wayland" and "GNOME" in self.desktop.upper()


def session(env=None) -> Session:
    env = env if env is not None else os.environ
    kind = (env.get("XDG_SESSION_TYPE") or "").lower()
    if kind not in ("x11", "wayland"):
        kind = "wayland" if env.get("WAYLAND_DISPLAY") else "x11"
    # Ubuntu says "ubuntu:GNOME", Kubuntu "KDE": keep every part for the checks
    desktop = env.get("XDG_CURRENT_DESKTOP") or env.get("DESKTOP_SESSION") or ""
    return Session(kind, desktop)


def missing_tools() -> List[str]:
    """Debian packages still needed."""
    need = []
    if not shutil.which("xrandr"):
        need.append("x11-xserver-utils")
    if not shutil.which("xwininfo") or not shutil.which("xprop"):
        need.append("x11-utils")
    if not shutil.which("xdotool"):
        need.append("xdotool")
    import importlib.util
    if importlib.util.find_spec("Xlib") is None:
        need.append("python3-xlib")
    return need


# --- talking to the X server ------------------------------------------------------------------------------

class X11:
    """One connection to the X server (WoW's window lives there, under XWayland too)."""

    def __init__(self):
        from Xlib import X, Xatom, display, error, protocol
        self.X, self.Xatom, self.error, self.protocol = X, Xatom, error, protocol
        self.d = display.Display()
        self.root = self.d.screen().root

    def close(self):
        self.d.close()

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()

    def atom(self, name: str) -> int:
        return self.d.intern_atom(name)

    def words(self, window, name: str, kind) -> List[int]:
        try:
            p = window.get_full_property(self.atom(name), kind)
        except self.error.XError:
            return []
        return list(p.value) if p is not None else []

    def supported(self, name: str) -> bool:
        return self.atom(name) in self.words(self.root, "_NET_SUPPORTED", self.Xatom.ATOM)

    def window(self, wid: int):
        return self.d.create_resource_object("window", wid)

    def classes(self, wid: int) -> List[str]:
        try:
            c = self.window(wid).get_wm_class()
        except self.error.XError:
            return []
        return [x.lower() for x in (c or ()) if x]

    def title(self, wid: int) -> str:
        """The window's title (_NET_WM_NAME, else WM_NAME)."""
        try:
            w = self.window(wid)
            p = w.get_full_property(self.atom("_NET_WM_NAME"), self.atom("UTF8_STRING"))
            if p is not None and p.value:
                v = p.value
                return v.decode("utf-8", "replace") if isinstance(v, bytes) else str(v)
            name = w.get_wm_name()
            return name.decode("latin-1", "replace") if isinstance(name, bytes) else (name or "")
        except self.error.XError:
            return ""

    def pid(self, wid: int) -> Optional[int]:
        pids = self.words(self.window(wid), "_NET_WM_PID", self.Xatom.CARDINAL)
        return pids[0] if len(pids) == 1 else None

    def bounds(self, wid: int) -> Optional[Rect]:
        """The window's inside in screen pixels (what WoW draws in): no title bar or border."""
        try:
            w = self.window(wid)
            g = w.get_geometry()
            t = w.translate_coords(self.root, 0, 0)
            return Rect(-t.x, -t.y, g.width, g.height)
        except self.error.XError:
            return None

    def viewable(self, wid: int) -> bool:
        try:
            a = self.window(wid).get_attributes()
            return a.map_state == self.X.IsViewable and not a.override_redirect
        except self.error.XError:
            return False

    def send(self, wid: int, name: str, data: List[int]) -> None:
        # 32-bit fields: a negative position (a window partly off the left or top of the screen) is sent as the
        # two's-complement value the window manager reads back as signed
        data = [int(v) & 0xFFFFFFFF for v in (data + [0] * 5)[:5]]
        ev = self.protocol.event.ClientMessage(window=self.window(wid), client_type=self.atom(name), data=(32, data))
        self.root.send_event(ev, event_mask=self.X.SubstructureRedirectMask | self.X.SubstructureNotifyMask)
        self.d.flush()

    def state(self, wid: int, add: bool, *names: str) -> None:
        atoms = [self.atom("_NET_WM_STATE_" + n) for n in names] + [0]
        self.send(wid, "_NET_WM_STATE", [1 if add else 0, atoms[0], atoms[1], 2])

    def moveresize(self, wid: int, r: Rect) -> None:
        """Static gravity (the inside's own corner), x, y, width and height, from a desktop tool (source 2)."""
        if self.supported("_NET_MOVERESIZE_WINDOW"):
            self.send(wid, "_NET_MOVERESIZE_WINDOW",
                      [10 | 0xF00 | 0x2000, int(r.x), int(r.y), int(r.width), int(r.height)])
        else:
            self.window(wid).configure(x=int(r.x), y=int(r.y), width=int(r.width), height=int(r.height))
            self.d.flush()

    def decorations(self, wid: int, on: bool) -> None:
        hints = self.atom("_MOTIF_WM_HINTS")
        w = self.window(wid)
        if on:
            w.delete_property(hints)
        else:
            w.change_property(hints, hints, 32, [2, 0, 0, 0, 0])      # flags=decorations, decorations=none
        self.d.flush()

    def xinerama(self) -> List[Rect]:
        if not self.d.has_extension("XINERAMA"):
            return []
        return [Rect(s["x"], s["y"], s["width"], s["height"]) for s in self.d.xinerama_query_screens().screens]


_shared = threading.local()     # .x: the connection a watcher check reuses on this thread (shared_connection)


@contextmanager
def shared_connection():
    """Within this block, the read-only lookups (_with_x) share one X connection instead of opening one each: a
    watcher check makes about five, and opening a connection is most of what each costs. Placing a window keeps
    its own connections, and so does every other thread (the app's span and test work run on their own). Inside
    an outer block (the app's timer runs the watcher's check), the outer connection is the one used."""
    if getattr(_shared, "x", None) is not None:
        yield
        return
    try:
        _shared.x = X11()
    except Exception:  # noqa: BLE001 - no X server or python3-xlib: each lookup tries (and reports) on its own
        _shared.x = None
    try:
        yield
    finally:
        x, _shared.x = _shared.x, None
        if x is not None:
            try:
                x.close()
            except Exception:  # noqa: BLE001 - a server that went away: nothing left to close
                pass


def _with_x(fn, default=None, own=False):
    """fn(x) on an X connection, or default without one. own=True: always a connection of its own, closed (and so
    sent) when fn returns, for anything that changes a window."""
    shared = None if own else getattr(_shared, "x", None)
    if shared is not None:
        try:
            return fn(shared)
        except shared.error.XError:
            return default         # a reply error (a window that just closed): the connection itself is fine
        except Exception:  # noqa: BLE001 - the connection broke (X restarted): go on with fresh ones, as before
            _shared.x = None
            try:
                shared.close()
            except Exception:  # noqa: BLE001 - already gone
                pass
    try:
        with X11() as x:
            return fn(x)
    except Exception:  # noqa: BLE001 - no X server, no python3-xlib: the caller reports "not found"
        return default


# --- finding the window ---------------------------------------------------------------------------------

def is_game_class(parts: List[str]) -> bool:
    return any(_GAME_CLASS.match(p) for p in parts)


def _program_is_wow(pid: Optional[int]) -> bool:
    """Whether the process behind a window runs a Wow*.exe (Wine and Proton keep the Windows program in its
    command line)."""
    if not pid:
        return False
    try:
        with open("/proc/%d/cmdline" % pid, "rb") as f:
            args = f.read().decode("utf-8", "replace").split("\0")
    except OSError:
        return False
    return any(is_game_class([re.split(r"[\\/]", a)[-1]]) for a in args[:3] if a)


def is_wow_window(x, wid: int) -> bool:
    """WoW's game window: its class (wow.exe and the other clients' names under Wine), or under Proton a
    steam_app_<id> window titled "World of Warcraft" or run by a Wow*.exe (not Battle.net's, which is in the same
    prefix)."""
    parts = x.classes(wid)
    if is_game_class(parts):
        return True
    if any(_PROTON_CLASS.match(p) for p in parts):
        if x.title(wid).strip().lower() == WOW_TITLE:
            return True
        return _program_is_wow(x.pid(wid))
    return False


class MultipleWindows(Exception):
    pass


def wow_windows() -> List[int]:
    def look(x: X11):
        ids = x.words(x.root, "_NET_CLIENT_LIST", x.Xatom.WINDOW)
        if not ids:
            out = _run(["xdotool", "search", "--classname", "[Ww][Oo][Ww]|[Aa]scension\\.exe|steam_app_"]).stdout
            ids = [int(i) for i in out.split() if i.isdigit()]
        return [wid for wid in dict.fromkeys(ids) if is_wow_window(x, wid)]

    return _with_x(look, [])


def client_identity(wid):
    """XID plus Linux process start time and boot identity survives separate CLI calls."""
    from pathlib import Path
    pids = _with_x(lambda x: x.words(x.window(wid), "_NET_WM_PID", x.Xatom.CARDINAL), [])
    if len(pids) != 1:
        return {}
    pid = pids[0]
    try:
        fields = Path("/proc/%d/stat" % pid).read_text().rsplit(")", 1)[1].split()
        return {"window": wid, "pid": pid, "start": fields[19],
                "boot": Path("/proc/sys/kernel/random/boot_id").read_text().strip(),
                "display": os.environ.get("DISPLAY", "")}
    except (IndexError, OSError, UnicodeError):
        return {}


def replaced_window(previous, candidate):
    """A different X window belonging to the same verified process and X session."""
    return bool(previous and candidate and previous.get("window") and candidate.get("window")
                and previous["window"] != candidate["window"]
                and all(previous.get(k) and previous[k] == candidate.get(k)
                        for k in ("pid", "start", "boot", "display")))


def find_wow(strict: bool = False, selected=None, previous=None) -> Optional[int]:
    ids = wow_windows()
    last = selected or previous
    if last:
        wid = last.get("window")
        if wid in ids and client_identity(wid) == last:
            if selected:
                if _with_x(lambda x: x.viewable(wid)):
                    return wid
                if strict:
                    raise MultipleWindows("The selected WoW window is still hidden. Wait for it to appear.")
                return None
        elif any(replaced_window(last, client_identity(other)) for other in ids):
            if strict:
                raise MultipleWindows("WoW replaced its window. Select PID %s in Advanced > Clients, workspace plans "
                                      "and recovery, then span again. In the terminal, use clients to find its new window ID."
                                      % last["pid"])
            return None
        elif selected:
            if strict:
                raise MultipleWindows("The selected WoW client has closed or changed. Select its replacement.")
            return None
    if len(ids) > 1 and strict:
        raise MultipleWindows("Several WoW windows are open. Select a client and its installation in Advanced or with the client command.")
    if len(ids) == 1 and _with_x(lambda x: x.viewable(ids[0])):
        return ids[0]
    return None


WOW_EXE = re.compile(r"(?:^|[\\/\s])(?:wow[a-z0-9_-]*|ascension)\.exe\b", re.I)    # Wow.exe, WowClassic.exe, Ascension.exe, ... anywhere
_WAYLAND_DRIVER = ("PROTON_ENABLE_WAYLAND=1", "PROTON_USE_WAYLAND=1")
NOT_RUNNING = "WoW isn't running (no window found)."


def missing_reason(proc: str = "/proc") -> str:
    """Why no WoW window was found: not running at all, running under Wine's Wayland driver (no X11 window, so
    nothing the Companion may move), or running with its window not shown yet."""
    running = wayland = False
    try:
        pids = [p for p in os.listdir(proc) if p.isdigit()]
    except OSError:
        pids = []
    for pid in pids:
        try:
            with open(os.path.join(proc, pid, "cmdline"), "rb") as f:
                cmd = f.read().replace(b"\0", b" ").decode("utf-8", "replace")
        except OSError:
            continue
        if not WOW_EXE.search(cmd):
            continue
        running = True
        try:
            with open(os.path.join(proc, pid, "environ"), "rb") as f:
                env = f.read().decode("utf-8", "replace").split("\0")
        except OSError:
            env = []
        if any(v in env for v in _WAYLAND_DRIVER):
            wayland = True
    if not running:
        return NOT_RUNNING
    if wayland:
        return ("WoW is running under Wine's Wayland driver, which gives it no window the Companion can move. "
                "Turn Wayland off for WoW in your launcher (remove PROTON_ENABLE_WAYLAND=1), then restart WoW.")
    return ("WoW is running, but its window wasn't found. If it's still loading, wait and try again; if not, "
            "send the output of: offhand-companion status")


def parse_xwininfo(text: str) -> Optional[Rect]:
    """xwininfo's absolute position and size (kept for diagnostics and older setups)."""
    vals = {}
    for key, name in (("Absolute upper-left X", "x"), ("Absolute upper-left Y", "y"), ("Width", "w"), ("Height", "h")):
        m = re.search(r"^\s*" + re.escape(key) + r":\s*(-?\d+)", text, re.M)
        if not m:
            return None
        vals[name] = int(m.group(1))
    return Rect(vals["x"], vals["y"], vals["w"], vals["h"])


def geometry(wid: int) -> Optional[Rect]:
    g = _with_x(lambda x: x.bounds(wid))
    return g if g is not None else parse_xwininfo(_run(["xwininfo", "-id", str(wid)]).stdout)


def capabilities() -> List[str]:
    """What the window manager says it can do, of what the Companion uses (for diagnostics)."""
    names = ("_NET_WM_FULLSCREEN_MONITORS", "_NET_MOVERESIZE_WINDOW", "_NET_WM_STATE_FULLSCREEN")
    return _with_x(lambda x: [n for n in names if x.supported(n)], [])


# --- placing it -----------------------------------------------------------------------------------------

@dataclass
class PlaceResult:
    ok: bool
    method: str
    content: Optional[Rect]
    message: str = ""
    before: Optional[Rect] = None       # where WoW was, for Restore


def monitor_indexes(xinerama: List[Rect], chosen: List[Rect]) -> List[int]:
    """The window manager numbers monitors as Xinerama lists them; find ours there by their rectangles."""
    return [xinerama.index(r) for r in chosen if r in xinerama]


def _fullscreen(x: X11, wid: int, monitors: List[Display]) -> str:
    if not x.supported("_NET_WM_FULLSCREEN_MONITORS"):
        return "the window manager doesn't offer full screen over chosen monitors"
    idx = monitor_indexes(x.xinerama(), [d.frame for d in monitors])
    if len(idx) != len(monitors):
        return "the window manager's monitor list doesn't match the displays"
    frames = x.xinerama()
    top = min(idx, key=lambda i: frames[i].y)
    bottom = max(idx, key=lambda i: frames[i].bottom)
    left = min(idx, key=lambda i: frames[i].x)
    right = max(idx, key=lambda i: frames[i].right)
    x.send(wid, "_NET_WM_FULLSCREEN_MONITORS", [top, bottom, left, right, 2])
    x.state(wid, True, "FULLSCREEN")
    return ""


def _borderless(x: X11, wid: int, target: Rect) -> str:
    x.state(wid, False, "FULLSCREEN")
    x.state(wid, False, "MAXIMIZED_VERT", "MAXIMIZED_HORZ")
    x.decorations(wid, False)
    time.sleep(0.2)
    x.moveresize(wid, target)
    return ""


def kwin_script(rect: Rect, wid: int, trial=False) -> str:
    """KWin (Plasma 5 and 6): WoW's window without a border, not full screen, over the rectangle."""
    return """
(function () {
  var want = { x: %d, y: %d, width: %d, height: %d };
  var list = workspace.windowList ? workspace.windowList() : workspace.clientList();
  var games = list.filter(function(w) {
    var game = /^(?:wow(?:classic(?:era|t|b)?|forever|t|b)?|ascension)\\.exe$/i;
    return game.test(String(w.resourceClass || "")) || game.test(String(w.resourceName || ""));
  });
  var target = %d;
  var matches = games.filter(function(w) { return Number(w.windowId) === target; });
  var w = matches.length === 1 ? matches[0] :
          (games.length === 1 && !games[0].windowId ? games[0] : null);
  if (!w) return;
  w.fullScreen = false;
  if (w.setMaximize) w.setMaximize(false, false);
  %s
  w.frameGeometry = want;
})();
""" % (int(rect.x), int(rect.y), int(rect.width), int(rect.height), wid, "" if trial else "w.noBorder = true;")


def _gdbus(path: str, method: str, *args: str) -> subprocess.CompletedProcess:
    return _run(["gdbus", "call", "--session", "--dest", "org.kde.KWin", "--object-path", path,
                 "--method", method, *args])


def kwin_place(rect: Rect, wid: int, trial=False) -> str:
    """Runs the script once in KWin. Returns "" or what went wrong."""
    if not shutil.which("gdbus"):
        return "gdbus is missing (package libglib2.0-bin)."
    fd, path = tempfile.mkstemp(prefix="offhand-kwin-", suffix=".js")
    with os.fdopen(fd, "w") as f:
        f.write(kwin_script(rect, wid, trial))
    name = "offhand-companion-span"
    try:
        _gdbus("/Scripting", "org.kde.kwin.Scripting.unloadScript", name)
        r = _gdbus("/Scripting", "org.kde.kwin.Scripting.loadScript", path, name)
        m = re.search(r"(-?\d+)", r.stdout)
        if r.returncode != 0 or not m:
            return "KWin didn't take the script: " + (r.stderr.strip() or r.stdout.strip())
        sid = m.group(1)
        for obj in ("/Scripting/Script" + sid, "/" + sid):            # Plasma 6, then Plasma 5
            if _gdbus(obj, "org.kde.kwin.Script.run").returncode == 0:
                break
        else:
            return "KWin loaded the script but didn't run it."
        time.sleep(0.5)
        return ""
    finally:
        _gdbus("/Scripting", "org.kde.kwin.Scripting.unloadScript", name)
        try:
            os.unlink(path)
        except OSError:
            pass


def place(wid: int, sess: Session, monitors: List[Display], target: Rect, method: str = "auto", *, trial=False) -> PlaceResult:
    """Stretches WoW over target (the two displays together) and reads back where it really went."""
    tried = []
    order = [method] if method != "auto" else (
        ["kwin", "fullscreen", "borderless"] if sess.kde_wayland else ["fullscreen", "borderless"])
    # Full screen covers whole monitors: for a window over part of a display, only a moved window will do
    if target != Rect.union([d.frame for d in monitors]):
        order = [m for m in order if m != "fullscreen"] or ["borderless"]
    before = geometry(wid)
    if before is None:
        return PlaceResult(False, method, None, "Original window bounds unavailable.")
    for m in order:
        try:
            if m == "kwin":
                if trial:
                    # Motif hints can be restored exactly. Leave KWin's independent noBorder override alone.
                    with X11() as x:
                        x.decorations(wid, False)
                    err = kwin_place(target, wid, trial=True)
                else:
                    err = kwin_place(target, wid)
            elif m in ("fullscreen", "borderless"):
                with X11() as x:
                    err = _fullscreen(x, wid, monitors) if m == "fullscreen" else _borderless(x, wid, target)
            else:
                return PlaceResult(False, m, None, "Unknown method " + m, before)
        except ImportError:
            err = "needs python3-xlib"
        except Exception as e:  # noqa: BLE001 - the X server can refuse anything; report and try the next way
            err = str(e) or e.__class__.__name__
        if err:
            tried.append("%s: %s" % (m, err))
            continue
        got = _settle(wid, target)
        for _ in range(2):
            if got == target or m == "kwin":
                break
            # Taking the title bar off makes some window managers (Xfce's) rebuild the frame after the move
            # and put the window back: ask again once it has settled
            with X11() as x:
                if m == "fullscreen":
                    _fullscreen(x, wid, monitors)
                else:
                    x.moveresize(wid, target)
            got = _settle(wid, target)
        if got == target:
            return PlaceResult(True, m, got, "", before)
        tried.append("%s left the window at %s (wanted %s)" % (m, got, target))
    got = geometry(wid)
    advice = ""
    if sess.gnome_wayland:
        advice = (" GNOME on Wayland kept WoW from spanning. Place WoW yourself (Windowed, over the displays) and"
                  " use Write From Window, and send the diagnostics so this can be fixed.")
    return PlaceResult(False, order[-1], got, "; ".join(tried) + "." + advice, before)


def _settle(wid: int, target: Rect, wait: float = 3.0) -> Optional[Rect]:
    """The window manager takes a moment (and may clamp late): read until it stops changing."""
    start = time.monotonic()
    last, steady = None, 0
    while True:
        g = geometry(wid)
        steady = steady + 1 if (g is not None and g == last) else 0
        waited = time.monotonic() - start
        if g == target or (steady >= 4 and waited > 0.75) or waited > wait:
            return g
        last = g
        time.sleep(0.15)


def trial_style(wid: int):
    with X11() as x:
        w = x.window(wid)
        hints = w.get_full_property(x.atom("_MOTIF_WM_HINTS"), x.X.AnyPropertyType)
        monitors = w.get_full_property(x.atom("_NET_WM_FULLSCREEN_MONITORS"), x.Xatom.CARDINAL)
        states = x.words(w, "_NET_WM_STATE", x.Xatom.ATOM)
        return {"hints": list(hints.value) if hints is not None else None,
                "monitors": list(monitors.value) if monitors is not None else None,
                "states": [name for name in ("FULLSCREEN", "MAXIMIZED_VERT", "MAXIMIZED_HORZ")
                           if x.atom("_NET_WM_STATE_" + name) in states]}


def restore_trial_style(wid, style, bounds):
    with X11() as x:
        w = x.window(wid)
        hints = x.atom("_MOTIF_WM_HINTS")
        if style["hints"] is None:
            w.delete_property(hints)
        else:
            w.change_property(hints, hints, 32, style["hints"])
        monitors = style["monitors"]
        if monitors:
            x.send(wid, "_NET_WM_FULLSCREEN_MONITORS", monitors[:4] + [2])
        elif monitors is None:
            w.delete_property(x.atom("_NET_WM_FULLSCREEN_MONITORS"))
        x.moveresize(wid, bounds)
        for name in ("MAXIMIZED_VERT", "MAXIMIZED_HORZ", "FULLSCREEN"):
            x.state(wid, name in style["states"], name)
        x.d.sync()
    return _settle(wid, bounds)


def unspan(wid: int, original: Optional[Rect] = None) -> Optional[Rect]:
    """A normal window again (decorated, not full screen), back where it was if that's known."""
    def back(x: X11):
        x.state(wid, False, "FULLSCREEN")
        x.decorations(wid, True)
        if original is not None:
            time.sleep(0.2)
            x.moveresize(wid, original)
        return True
    _with_x(back, own=True)
    if original is None:
        return geometry(wid)
    got = _settle(wid, original)
    for _ in range(2):
        if got is None or got == original:
            break
        # A newly managed replacement may finish maximizing after we put the
        # title bar back. A bare move request then leaves it at desktop size.
        def retry(x):
            x.state(wid, False, "MAXIMIZED_VERT", "MAXIMIZED_HORZ")
            back(x)
        _with_x(retry, own=True)
        got = _settle(wid, original)
    return got
