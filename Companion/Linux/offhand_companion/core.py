"""What the app and the command line both do: settings, span, write, restore, status, and the watcher."""
from __future__ import annotations

import fcntl
import json
import os
import time
from pathlib import Path
from functools import wraps
from dataclasses import asdict, dataclass, field, replace
from typing import Callable, List, Optional

from . import __version__, addon, clipping, coverage, displays, gnome, helper, layouts, session_state, topology, trial, window
from .geometry import Display, PlanError, Rect, SpanPlan, aim_bounds, plan, plan_partial, plan_split

CONFIG_DIR = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"), "offhand-companion")
CONFIG_FILE = os.path.join(CONFIG_DIR, "settings.json")
STATE_DIR = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "offhand-companion")
LOG_FILE = os.path.join(STATE_DIR, "companion.log")
AUTOSTART = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"),
                         "autostart", "offhand-companion-watch.desktop")

ORIGINAL_FILE = os.path.join(STATE_DIR, "original-window.json")

START_DELAY = 15        # seconds after WoW's window appears, as the Mac Companion (WoW sizes itself first)
CHANGE_DELAY = 3        # seconds after displays change, to let them settle


@dataclass
class Settings:
    wow_folder: str = ""
    mainhand: str = ""         # output names ("DP-1")
    workspace: str = ""
    selected_client: dict = field(default_factory=dict)
    profiles: dict = field(default_factory=dict)
    active_profile: str = ""
    forever_recovery: bool = False
    graphics_recovery: bool = False
    controller_aim: bool = False
    startup_policy: int = 1
    auto_span: bool = False
    method: str = "auto"       # auto, kwin, fullscreen, borderless
    layout: str = "auto"       # auto (split when only one display), dual, split, partial (custom, one display)
    game_on_left: bool = False # split: the game's half (the Windows Companion's default is the right)
    # Wine draws a Windows title bar and border inside WoW's window in plain Windowed mode (which Offhand's
    # setup requires). WoW draws only inside them: left, top, right, bottom, in pixels.
    wine_frame: List[int] = field(default_factory=lambda: [0, 0, 0, 0])
    # Make WoW's window that much bigger than the layout, so Wine's title bar and border sit just off the screen
    # (the Windows Companion removes them; from outside Wine they can only be moved out of sight)
    hide_wine_frame: bool = True
    start_delay: int = 15      # seconds after WoW's window appears before the automatic span (0-60)
    # Custom one-display layout (the Windows Companion's partial span): WoW's window width, Offhand's workspace
    # width inside it, and which edge of the display the window sits against.
    partial_width: int = 3840
    partial_workspace: int = 1280
    partial_edge: str = "left"
    # GNOME: the dock and top bar hide while WoW runs (so its window gets the display's full height), and come
    # back when it closes. Selected separately in Advanced.
    hide_bars_while_playing: bool = False

    @classmethod
    def load(cls) -> "Settings":
        try:
            with open(CONFIG_FILE, encoding="utf-8") as f:
                data = json.load(f)
            if "startup_policy" not in data:
                data["auto_span"] = False  # older builds saved the automatic default even without a choice
            return cls(**{k: v for k, v in data.items() if k in cls.__dataclass_fields__})
        except (OSError, ValueError, TypeError):
            return cls()

    def save(self) -> None:
        os.makedirs(CONFIG_DIR, exist_ok=True)
        topology.write_atomic(CONFIG_FILE, json.dumps(asdict(self), indent=2) + "\n")


LOG_LIMIT = 1024 * 1024     # past this the log moves to companion.log.1 (one kept): at most about 2 MB in all


def log(message: str) -> None:
    try:
        os.makedirs(STATE_DIR, exist_ok=True)
        try:
            if os.path.getsize(LOG_FILE) > LOG_LIMIT:
                os.replace(LOG_FILE, LOG_FILE + ".1")
        except FileNotFoundError:
            pass
        with open(LOG_FILE, "a", encoding="utf-8") as f:
            f.write(time.strftime("%Y-%m-%d %H:%M:%S ") + message + "\n")
    except OSError:
        pass


class Problem(Exception):
    pass


def find_client(s: Settings, strict=False):
    previous = None
    if s.selected_client and not trial.pending_path(STATE_DIR, s.wow_folder).exists():
        replacement = session_state.forever_restart(s.selected_client, s.wow_folder)
        if replacement:
            # Do not rewrite preferences from a watcher or carry the old
            # window's restore geometry into this process.
            s.selected_client = replacement
    if not s.selected_client and s.wow_folder:
        record = session_state.load(STATE_DIR, s.wow_folder)
        if record.get("active") or record.get("paused"):
            previous = record.get("client")
    return window.find_wow(strict=strict, selected=s.selected_client, previous=previous)


def wow_folder(s: Settings) -> str:
    if s.wow_folder:
        if os.path.isdir(s.wow_folder):
            return s.wow_folder
        raise Problem("The selected WoW folder is unavailable. Choose the installed client again.")
    found = addon.candidate_folders()
    if len(found) > 1:
        raise Problem("Several WoW installations were found. Choose the folder used by this client.")
    if found:
        s.wow_folder = found[0]
        s.save()
        return found[0]
    raise Problem("Choose the installed WoW edition folder inside your Wine or Proton prefix.")


def without_frame_if_helper(s: Settings) -> Settings:
    """The settings to place WoW with: no Wine frame to allow for while the frame helper has taken it off."""
    if any(s.wine_frame) and s.wow_folder and helper.running_in_prefix(helper.prefix_of(s.wow_folder)):
        return replace(s, wine_frame=[0, 0, 0, 0])
    return s


def placement_note(s: Settings, ds: List[Display]) -> str:
    """Why the placement chosen won't be the one used, or "" (full screen can only cover whole displays)."""
    s = without_frame_if_helper(s)
    if s.method not in ("auto", "fullscreen"):
        return ""
    if s.layout == "partial" and ds:
        d = next((x for x in ds if x.output == split_display(s, ds)), None)
        if d is not None and int(s.partial_width) < int(d.frame.width):
            return ("Your custom layout covers part of a display, so WoW is placed as a borderless window: full "
                    "screen only covers whole displays. For the full height on GNOME (over its top bar, without "
                    "Wine's title bar), set the combined width to the display's full width (%d)." % d.frame.width)
    if s.hide_wine_frame and any(s.wine_frame):
        return ("With Wine's title bar hidden, WoW is placed as a borderless window a little bigger than the "
                "screen: full screen would keep the title bar in view.")
    return ""


def needs_free_edges(s: Settings, ds: List[Display]) -> bool:
    """Whether WoW is placed as an ordinary (borderless) window, which GNOME keeps out of its dock and top bar.

    Full screen (two displays, the 32:9 split, a custom layout as wide as the display) covers them by itself, so
    only a layout over part of a display, or borderless chosen by hand, needs them out of the way."""
    return s.method == "borderless" or bool(placement_note(s, ds))


def start_delay(s: Settings) -> int:
    """The automatic span's wait after WoW's window appears, kept to 0-60 seconds as the other Companions do."""
    try:
        return max(0, min(60, int(s.start_delay)))
    except (TypeError, ValueError):
        return START_DELAY


def layout_areas(s: Settings, ds: List[Display]) -> List[tuple]:
    """What each part of the screens is for, for pictures: (rect, kind, display), kind being "game", "workspace",
    "free" (desktop the layout leaves alone) or "other" (a display not in the layout)."""
    from .geometry import partial_rects, split_halves
    areas = []
    if not ds:
        return areas
    if s.layout == "regions":
        try:
            p = layouts.resolve(s.profiles.get(s.active_profile), ds)
        except PlanError:
            return []
        def screen(r):
            return Rect(p.frame.x + r.x, p.frame.bottom - r.y - r.height, r.width, r.height)
        return [(screen(p.game), "game", p.mainhand)] + [
            (screen(r), "workspace", d) for d, r in p.regions.values()]
    if splitting(s, ds):
        main = split_display(s, ds)
        for d in ds:
            if d.output != main:
                areas.append((d.frame, "other", d))
                continue
            if s.layout == "partial":
                width = max(1, min(int(s.partial_width), int(d.frame.width)))
                window, game, ws = partial_rects(d.frame, width, max(0, min(int(s.partial_workspace), width)),
                                                 s.partial_edge == "right", s.game_on_left)
                free = [Rect(d.frame.x, d.frame.y, window.x - d.frame.x, d.frame.height),
                        Rect(window.right, d.frame.y, d.frame.right - window.right, d.frame.height)]
                areas += [(f, "free", d) for f in free if f.width > 0]
            else:
                game, ws = split_halves(d.frame, s.game_on_left)
            areas += [(game, "game", d), (ws, "workspace", d)]
        return areas
    main, work = chosen(s, ds)
    for d in ds:
        kind = "game" if d.output == main else "workspace" if d.output == work else "other"
        areas.append((d.frame, kind, d))
    return areas


def default_pair(ds: List[Display]) -> (str, str):
    """Mainhand: the primary display, else the biggest; workspace: the biggest of the rest."""
    if len(ds) < 2:
        return "", ""
    main = next((d for d in ds if d.primary), None) or max(ds, key=lambda d: d.frame.area)
    work = max((d for d in ds if d is not main), key=lambda d: d.frame.area)
    return main.output, work.output


def chosen(s: Settings, ds: List[Display]) -> (str, str):
    if s.mainhand and s.workspace and s.mainhand != s.workspace:
        return s.mainhand, s.workspace
    if s.mainhand and not s.workspace:
        remaining = [d for d in ds if d.output != s.mainhand]
        work = max(remaining, key=lambda d: d.frame.area, default=None)
        return s.mainhand, work.output if work else ""
    return default_pair(ds)


def splitting(s: Settings, ds: List[Display]) -> bool:
    """One wide display (halved, or a custom part of it), not two displays."""
    return s.layout in ("split", "partial") or (s.layout == "auto" and not s.workspace and len(ds) == 1)


def split_display(s: Settings, ds: List[Display]) -> str:
    """The display to halve: the one chosen as Mainhand, else the primary, else the widest."""
    if s.mainhand:
        return s.mainhand
    d = next((d for d in ds if d.primary), None) or max(ds, key=lambda d: d.frame.width)
    return d.output


def missing_output(s: Settings, ds: List[Display]) -> str:
    """Return the first saved output needed by this layout that is currently disconnected."""
    if s.layout == "regions":
        selected = s.profiles.get(s.active_profile, {}).get("sizes", {})
    else:
        selected = (s.mainhand,) if splitting(s, ds) else (s.mainhand, s.workspace)
    connected = {d.output for d in ds}
    return next((name for name in selected if name and name not in connected), "")


def inside_wine_frame(s: Settings, window_rect: Rect) -> Rect:
    """What WoW draws in: the window less the title bar and border Wine draws inside it."""
    try:
        left, top, right, bottom = (max(0, int(v)) for v in s.wine_frame)
    except (TypeError, ValueError):
        return window_rect
    return Rect(window_rect.x + left, window_rect.y + top,
                window_rect.width - left - right, window_rect.height - top - bottom)


def outside_wine_frame(s: Settings, area: Rect) -> Rect:
    """The window that puts WoW's drawing area exactly on `area`: area plus Wine's frame around it."""
    try:
        left, top, right, bottom = (max(0, int(v)) for v in s.wine_frame)
    except (TypeError, ValueError):
        return area
    return Rect(area.x - left, area.y - top, area.width + left + right, area.height + top + bottom)


def frame_from_report(window_rect: Rect, wow_width: int, wow_height: int) -> List[int]:
    """The frame Wine draws, from the size WoW reports (/run print(GetPhysicalScreenSize())) and the window's.

    A Windows frame: the same border left, right and bottom, the rest of the height on top (title bar)."""
    dw = int(window_rect.width) - int(wow_width)
    dh = int(window_rect.height) - int(wow_height)
    if dw < 0 or dh < 0 or dw > 200 or dh > 200:
        raise Problem("WoW's size (%dx%d) doesn't fit inside its window (%s): span first, /reload, then read "
                      "WoW's size again." % (wow_width, wow_height, window_rect))
    side = dw // 2
    return [side, max(0, dh - side), dw - side, min(side, dh)]


def make_plan(s: Settings, ds: List[Display], frame: Optional[Rect] = None) -> SpanPlan:
    """The plan for the chosen layout; with frame, from where WoW's window really is."""
    if not ds:
        raise Problem("No display was read (is xrandr installed?).")
    if s.layout == "regions":
        return layouts.resolve(s.profiles.get(s.active_profile), ds, frame)
    missing = missing_output(s, ds)
    if missing:
        raise Problem("Saved display %s is disconnected. Reconnect it or choose the connected displays in Setup." % missing)
    if s.layout == "partial":
        return plan_partial(ds, split_display(s, ds), s.partial_width, s.partial_workspace,
                            s.partial_edge == "right", s.game_on_left, frame=frame)
    if splitting(s, ds):
        return plan_split(ds, split_display(s, ds), s.game_on_left, frame=frame)
    if len(ds) < 2:
        raise Problem("Only one display is connected. For one super-ultrawide, use the split layout"
                      " (offhand-companion layout split).")
    main, work = chosen(s, ds)
    if s.controller_aim and aim_supported(s):
        ordinary = plan(ds, main, work)
        bounds = aim_bounds(ordinary)
        if frame is not None and frame != bounds:
            raise Problem("Align Gamepad Aim needs an exact span. Use Test WoW Span or turn alignment off.")
        aligned = plan(ds, main, work, frame=bounds)
        aligned.controller_aim = True
        aligned.notes.append(aim_cost(ordinary, bounds))
        return aligned
    regular = plan(ds, main, work, frame=frame)
    if aim_supported(s) and regular.frame == Rect.union([regular.mainhand.frame, regular.workspace.frame]):
        # Forever only offers its mode-switch hint for an explicit boolean.
        # Leave unavailable and already centered configurations alone.
        try:
            if aim_bounds(regular) != regular.frame:
                regular.controller_aim = False
        except PlanError:
            pass
    return regular


def aim_supported(s):
    return (Path(s.wow_folder).name.lower() == "_forever_" and s.layout in ("auto", "dual")
            and not remote_session())


def aim_cost(ordinary, aligned):
    return "Align Gamepad Aim changes %d × %d to %d × %d (%+.1f%% pixels). This can reduce FPS." % (
        ordinary.frame.width, ordinary.frame.height, aligned.width, aligned.height,
        100 * (aligned.area / ordinary.frame.area - 1))


def preview(s: Settings, ds: Optional[List[Display]] = None) -> SpanPlan:
    ds = ds if ds is not None else displays.current()
    return make_plan(s, ds)


def swapped_settings(s: Settings, ds: List[Display]) -> Settings:
    """Reverse the two roles, keeping every other monitor and profile untouched."""
    if s.layout == "regions":
        raise Problem("Edit named workspaces in Advanced.")
    current = preview(s, ds)
    if current.split:
        swapped = replace(s, game_on_left=not s.game_on_left)
    else:
        swapped = replace(s, mainhand=current.workspace.output, workspace=current.mainhand.output)
    preview(swapped, ds)
    return swapped


def workspace_draft(s: Settings, ds: List[Display]) -> dict:
    """Start a new plan from the preview in monitor-local top-left pixels."""
    p = preview(s, ds)
    def local(d, r):
        return [d.output, int(p.content.x - d.frame.x + r.x),
                int(p.content.bottom - d.frame.y - r.y - r.height), r.width, r.height]
    return {"game": local(p.mainhand, p.game), "primary": "workspace",
            "workspaces": {"workspace": local(p.workspace, p.workspace_rect)}}


def _exclusive(action):
    @wraps(action)
    def run(s, say=print, **kwargs):
        try:
            os.makedirs(STATE_DIR, exist_ok=True)
            with open(os.path.join(STATE_DIR, "placement.lock"), "a") as lock:
                try:
                    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                except BlockingIOError:
                    say("Another placement or restore is running. Try again when it finishes.")
                    return False
                return action(s, say, **kwargs)
        except (OSError, ValueError, Problem, PlanError, window.MultipleWindows) as e:
            say(str(e))
            return False
    return run


def destination(s: Settings) -> str:
    install = addon.AddonInstall(wow_folder(s))
    st = install.status()
    if not st.installed:
        if os.path.isdir(os.path.join(install.addon_folder, "Offhand", "Core")):
            raise Problem("Offhand is nested twice. Move the inner Offhand folder directly under AddOns.")
        raise Problem("Offhand isn't installed in " + install.wow_folder + ".")
    if st.incompatibility:
        raise Problem(st.incompatibility)
    if s.layout == "regions":
        plan = layouts.resolve(s.profiles.get(s.active_profile), displays.current())
        if plan.schema not in st.schemas or len(plan.regions) > st.max_workspaces:
            raise Problem("Update Offhand for this workspace schema or reduce the number of regions.")
    elif not st.supports_dual_display:
        raise Problem("This Offhand (%s) doesn't take the Companion's layout. Update Offhand." % st.label)
    return install.topology_file


def write(s: Settings, p: SpanPlan) -> str:
    path = destination(s)
    return topology.update_owned(path, STATE_DIR, topology.lua(p, topology.timestamp()).encode("utf-8"))


@_exclusive
def span(s: Settings, say: Callable[[str], None] = print, *, automatic=False, expected=None, trial_poll=None) -> bool:
    """Stretch WoW over the two displays and write the layout from where its window really ended up."""
    before = None
    changed_shape = False
    recorded = False
    pending = None
    published = False
    try:
        s = without_frame_if_helper(s)
        bridge = destination(s)  # validate the install before moving its window
        pending_file = trial.pending_path(STATE_DIR, s.wow_folder)
        if pending_file.exists():
            raise Problem("An interrupted span test needs Restore Window before another span.")
        ds = displays.current()
        p = preview(s, ds)
        wid = find_client(s, strict=True)
        if wid is None:
            reason = window.missing_reason()
            raise Problem(reason + (" Start it, in Windowed mode, then span." if reason == window.NOT_RUNNING else ""))
        session_state.check_binding(s, wid)
        identity = window.client_identity(wid)
        if expected and identity != expected:
            raise Problem("WoW client changed during recovery.")
        if (p.regions or p.controller_aim) and not identity:
            raise Problem("This window has no verifiable process identity for custom clipping and restore.")
        previous = session_state.load(STATE_DIR, s.wow_folder) if identity else {}
        key = session_state.signature(p)
        arrangement = displays.signature(ds)
        held = trial.hold_path(STATE_DIR, s.wow_folder, p, ds)
        if expected and (previous.get("client") != expected or not previous.get("active")
                         or previous.get("confirmed") != key or previous.get("paused")):
            raise Problem("The confirmed client or layout changed before graphics recovery.")
        if automatic:
            if window.replaced_window(previous.get("client"), identity):
                raise Problem("WoW replaced its window. Click Span WoW Now to confirm placement.")
            if held.exists():
                raise Problem("This layout has an unconfirmed test. Keep a test or use Span WoW Now first.")
            if previous.get("client") == identity and previous.get("paused"):
                return False
            if (s.layout in ("regions", "partial") or p.controller_aim) and previous.get("confirmed") != key:
                raise Problem("Span this custom layout manually once on these displays.")
            if remote_session():
                raise Problem("Confirm the displays manually for this remote session.")
        sess = window.session()
        hide = s.hide_wine_frame and any(s.wine_frame)
        target = outside_wine_frame(s, p.frame) if hide else p.frame
        trial_options = {}
        if trial_poll is not None:
            before = window.geometry(wid)
            if not identity or before is None:
                raise Problem("The span test needs a readable window with a stable client identity.")
            initial_bridge = topology._read(Path(bridge))
            style = window.trial_style(wid)
            prefix = _helper_prefix_or_none(s)
            helper_file = Path(helper.place_file(prefix)) if prefix else None
            prior_helper = topology._read(helper_file) if helper_file else None
            if prior_helper:
                # A helper command can keep moving the window during rollback.
                if len(prior_helper.split()) != 4 or not all(v.lstrip(b"-").isdigit() for v in prior_helper.split()):
                    raise Problem("The Wine helper has an unrecognized placement request.")
            coverage.suspend_trial(s.wow_folder)
            topology.write_atomic(str(held), "Awaiting manual confirmation.\n")
            pending_file, pending = trial.prepare(STATE_DIR, s.wow_folder, identity, before, target, style)
            pending["helper_before"] = prior_helper.decode("ascii") if prior_helper else None
            pending["arrangement"] = arrangement
            origin = next((d.frame for d in ds if d.primary), ds[0].frame)
            pending["helper_target"] = "%d %d %d %d\n" % (target.x-origin.x, target.y-origin.y, target.width, target.height)
            trial.save(pending_file, pending)
            trial_options["trial"] = True
        result = window.place(wid, sess, p.displays, target, s.method, **trial_options)
        before = result.before
        if before is None:
            raise Problem("Cannot read the original window bounds. Check the window and try again.")
        if pending is not None and asdict(before) != pending["before"]:
            pending["before"] = asdict(before)
            pending["observed"] = asdict(result.content) if result.content else pending["observed"]
            trial.save(pending_file, pending)
            raise Problem("WoW moved before the test placement could start.")
        if hide and result.content != target:
            # The desktop kept the window on screen: place it as before, with Wine's title bar visible
            if "GNOME" in sess.desktop.upper():
                say("GNOME keeps ordinary windows below its top bar and beside the dock, so WoW's window can't reach "
                    "past them and Wine's title bar stays visible. Only full screen covers them, and full screen "
                    "covers whole displays (Two displays or the 32:9 split, not a custom part of a display).")
            else:
                say("The desktop wouldn't put WoW's window partly off screen, so Wine's title bar stays visible.")
            result = window.place(wid, sess, p.displays, p.frame, s.method, **trial_options)
        result = _through_helper(s, wid, ds, target, result)
        if pending is not None and result.content is not None:
            pending["observed"] = asdict(result.content)
            trial.save(pending_file, pending)
        if trial_poll is None and before not in (p.frame, target):
            remember_original(wid, before)
        if result.content is None:
            raise Problem("WoW's window couldn't be read back. " + result.message)
        if not result.ok or result.content != target:
            if pending is not None or p.controller_aim:
                raise Problem("The desktop did not accept the test window bounds.")
            helper_place(s, wid, ds, None)
            say("Requested %s; the desktop placed WoW at %s. Review the window, then open Advanced and choose Write Layout "
                "From Window (CLI: offhand-companion write) to accept it, or Restore Window." % (target, result.content))
            return False
        real = make_plan(s, ds, frame=inside_wine_frame(s, result.content))
        if real.regions or real.controller_aim or clipping.owned(wid) or (s.graphics_recovery and identity):
            rects = clipping.rectangles(real, result.content) if real.regions or real.controller_aim else None
            if not rects and s.graphics_recovery and identity:
                rects = [(0, 0, int(result.content.width), int(result.content.height))]
            previous_shape = clipping.snapshot(wid)
            if pending is not None:
                pending["previous_shape"] = previous_shape
                trial.save(pending_file, pending)
            clipping.apply(wid, rects)
            changed_shape = True
        if pending is not None:
            def current():
                now = displays.current(names=False)
                return (displays.signature(now) == arrangement
                        and find_client(s, strict=True) == wid
                        and window.client_identity(wid) == identity and window.geometry(wid) == result.content
                        and (not changed_shape or not rects or clipping.owned(wid)))
            geometry = window_pixels(real, inside_wine_frame(s, before))
            trial.confirm(trial_poll, current, geometry)
            session_state.check_binding(s, wid)
            if destination(s) != bridge or topology._read(Path(bridge)) != initial_bridge:
                raise Problem("The addon layout changed during the test. Its current file was preserved.")
            if before not in (p.frame, target):
                remember_original(wid, before)
            prepared = topology.lua(real, topology.timestamp()).encode("utf-8")
            pending.update(keep_digest=topology._digest(prepared), previous_session=previous)
            trial.save(pending_file, pending)
        if identity:
            original = previous.get("original") if previous.get("client") == identity and previous.get("active") else None
            record = {"client": identity, "active": True, "paused": False, "confirmed": key,
                      "outputs": [d.output for d in real.displays], "original": original or asdict(before),
                      "target": asdict(result.content), "arrangement": displays.signature(ds),
                      "remote": remote_session()}
            session_state.store(STATE_DIR, s.wow_folder, record)
            recorded = True
        path = (topology.update_owned(bridge, STATE_DIR, prepared, expected=initial_bridge)
                if pending is not None else write(s, real))
        published = True
        if pending is not None:
            pending = None
            try:
                pending_file.unlink()
            except OSError as exc:
                say("Layout kept. Restore Window can finish clearing the trial record: " + str(exc))
        if not automatic:
            try:
                held.unlink(missing_ok=True)
            except OSError as exc:
                say("Layout kept. Automatic placement still needs manual confirmation: " + str(exc))
        say("Spanned with %s: WoW %d x %d, game %s, workspace %s." % (
            result.method, real.physical_width, real.physical_height, _r(real.game), _r(real.workspace_rect)))
        for n in real.notes:
            say(n)
        say("Layout written to " + path + ". In WoW, /reload (or Offhand's own refresh) picks it up.")
        warn_display_mode(s, say)
        log("span ok %s %s" % (result.method, signature_text(real)))
        return result.ok
    except (Exception, KeyboardInterrupt) as e:
        if trial_poll is None and not isinstance(e, (Problem, PlanError, OSError, ValueError, window.MultipleWindows)):
            raise
        say(_problem_text(e) or "Span test interrupted.")
        if published:
            say("The layout was published before the status update ended.")
            return True
        if recorded:
            session_state.store(STATE_DIR, s.wow_folder, previous)
        if pending is not None:
            try:
                undo_trial(s, pending_file, pending, say)
            except Exception as recovery_error:
                say("Recovery is pending. Use Restore Window to retry: " + str(recovery_error))
        elif (trial_poll is None and before is not None and find_client(s) == wid
                and window.client_identity(wid) == identity):
            if changed_shape:
                clipping.apply(wid, previous_shape)
            got = restore_bounds(s, wid, before)
            say("Returned WoW to %s." % before if got == before else
                "Automatic rollback needs review: WoW is at %s, originally %s." % (got, before))
        log("span failed: %s" % e)
        return False


def remote_session():
    return bool(os.environ.get("SSH_CONNECTION") or os.environ.get("XRDP_SESSION")
                or os.environ.get("XDG_SESSION_REMOTE", "").lower() in ("1", "true", "yes"))


def _helper_prefix_or_none(s: Settings) -> Optional[str]:
    try:
        return helper.prefix_of(wow_folder(s))
    except Problem:
        return None


def helper_place(s: Settings, wid: int, ds: List[Display], target: Optional[Rect], wait: float = 8.0
                 ) -> Optional[Rect]:
    """Have the running frame helper put WoW's window on `target` from inside Wine (None: stop placing it).

    Wine counts from the primary display's top-left corner; X from the whole screen's. Returns where the window
    ended up, or None if there's no helper to ask."""
    prefix = _helper_prefix_or_none(s)
    if prefix is None or not os.path.isdir(os.path.dirname(helper.place_file(prefix))):
        return None
    if len(window.wow_windows()) > 1:
        return None
    if target is None:
        helper.clear_place(prefix)
        return None
    if not helper.running_in_prefix(prefix):
        return None
    origin = next((d.frame for d in ds if d.primary), ds[0].frame if ds else Rect(0, 0, 0, 0))
    helper.set_place(prefix, target.x - origin.x, target.y - origin.y, target.width, target.height)
    end, got = time.monotonic() + wait, None
    while time.monotonic() < end:          # the helper looks every 2 seconds
        got = window.geometry(wid)
        if got == target:
            break
        time.sleep(0.25)
    return got


def _through_helper(s: Settings, wid: int, ds: List[Display], target: Rect,
                    result: "window.PlaceResult") -> "window.PlaceResult":
    """The desktop didn't size WoW's window (Wine marks a frameless window fixed-size, and GNOME keeps to that):
    the frame helper does it from inside Wine. A placement that worked clears any earlier request."""
    if result.content == target:
        helper_place(s, wid, ds, None)
        return result
    got = helper_place(s, wid, ds, target)
    if got is None:
        return result
    if got == target:
        return window.PlaceResult(True, "the frame helper", got, "", result.before)
    return window.PlaceResult(False, "the frame helper", got, "the frame helper left the window at %s (wanted %s)"
                              % (got, target), result.before)


def _problem_text(e: Exception) -> str:
    """What to tell the player: our own problems as they are, a file error with what it was about."""
    if isinstance(e, OSError):
        where = (": " + e.filename) if getattr(e, "filename", None) else ""
        return "Couldn't write Offhand's layout file%s (%s)." % (where, e.strerror or e)
    return str(e)


def warn_display_mode(s: Settings, say: Callable[[str], None]) -> None:
    try:
        problem = addon.display_mode_problem(addon.wow_display_settings(wow_folder(s)))
    except Problem:
        return
    if problem:
        say("Warning: " + problem)


@_exclusive
def write_from_window(s: Settings, say: Callable[[str], None] = print) -> bool:
    """For desktops that won't let us move WoW: the layout from wherever the player put the window."""
    try:
        s = without_frame_if_helper(s)
        if trial.pending_path(STATE_DIR, wow_folder(s)).exists():
            raise Problem("Use Restore Window to finish the interrupted span test first.")
        ds = displays.current()
        wid = find_client(s, strict=True)
        if wid is None:
            raise Problem(window.missing_reason())
        session_state.check_binding(s, wid)
        g = window.geometry(wid)
        if g is None:
            raise Problem("WoW's window couldn't be read.")
        real = make_plan(s, ds, frame=inside_wine_frame(s, g))
        if real.regions or real.controller_aim:
            record = session_state.load(STATE_DIR, s.wow_folder)
            if (not record.get("active") or record.get("client") != window.client_identity(wid)
                    or record.get("confirmed") != session_state.signature(preview(s, ds)) or not clipping.owned(wid)):
                raise Problem("Use Span WoW Now to confirm the custom region before writing.")
        path = write(s, real)
        say("Layout written from WoW's window (%s) to %s." % (g, path))
        return True
    except (Problem, PlanError, OSError) as e:
        say(_problem_text(e))
        return False


def undo_trial(s, path, record, say):
    """Recover the window only while the original client still owns the last observed frame."""
    wid = record["client"]["window"]
    if window.client_identity(wid) != record["client"]:
        say("The tested client closed or changed. Its replacement was left in place.")
        path.unlink()
        return False
    before = Rect(**record["before"])
    got = window.geometry(wid)
    if got is None:
        say("Cannot read the tested window. Restore Window can retry the saved recovery.")
        return False
    moved = got not in (before, Rect(**record["observed"]))
    prefix = _helper_prefix_or_none(s)
    if prefix:
        command = Path(helper.place_file(prefix))
        current = topology._read(command)
        allowed = [None] + [record[k].encode("ascii") for k in ("helper_before", "helper_target") if record.get(k)]
        if current not in allowed:
            say("The Wine helper command changed independently. Kept its current placement.")
            path.unlink()
            return False
        if moved and current and current == (record.get("helper_target") or "").encode("ascii"):
            helper.clear_place(prefix)
        elif not moved and record.get("helper_before"):
            topology.write_atomic(str(command), record["helper_before"])
        elif not moved and current:
            helper.clear_place(prefix)
    if "previous_shape" in record:
        clipping.apply(wid, record["previous_shape"])
    if moved:
        say("The window moved independently. Kept its current position.")
        path.unlink()
        return False
    connected = displays.current()
    if not connected:
        say("Waiting for a connected display. Restore Window can retry the saved recovery.")
        return False
    arrangement_changed = "arrangement" in record and displays.signature(connected) != record["arrangement"]
    origin = session_state.visible_rect(before, connected) if arrangement_changed else before
    style = record["style"]
    if arrangement_changed:
        style = dict(style, monitors=None, states=[])
    got = window.restore_trial_style(wid, style, origin)
    if got != origin:
        say("Automatic recovery needs review. Restore Window can retry the saved position.")
        return False
    path.unlink()
    say("Span test ended. WoW returned to %s." % got)
    return True


def restore_bounds(s, wid, original):
    helper_place(s, wid, [], None)
    got = window.unspan(wid, original)
    if original is not None and got != original:
        try:
            got = helper_place(s, wid, displays.current(), original) or got
        finally:
            helper_place(s, wid, [], None)
    return got


@_exclusive
def restore(s: Settings, say: Callable[[str], None] = print, *, expected=None) -> bool:
    """Offhand's packaged (inert) layout file back, and WoW's window back to normal."""
    try:
        install = addon.AddonInstall(wow_folder(s))
        pending_file = trial.pending_path(STATE_DIR, install.wow_folder)
        if pending_file.exists():
            pending = json.loads(pending_file.read_text(encoding="utf-8"))
            digest = pending.get("keep_digest")
            if not digest or topology._digest(topology._read(Path(install.topology_file))) != digest:
                if "previous_session" in pending:
                    session_state.store(STATE_DIR, install.wow_folder, pending["previous_session"])
                return undo_trial(s, pending_file, pending, say)
            # A Keep completed publication before the interrupted process cleared the preview journal.
            pending_file.unlink()
        if not os.path.isdir(install.core_folder):
            raise Problem("Offhand isn't installed.")
        wid = find_client(s, strict=True)
        identity = window.client_identity(wid) if wid else {}
        record = session_state.load(STATE_DIR, install.wow_folder)
        if expected and (identity != expected or record.get("client") != expected or not record.get("active")):
            raise Problem("Client or ownership changed before recovery.")
        if wid:
            session_state.check_binding(s, wid)
        say(topology.update_owned(install.topology_file, STATE_DIR, None))
        if wid is not None:
            if clipping.owned(wid):
                clipping.apply(wid)
            saved = record.get("original") if identity and identity == record.get("client") else None
            original = Rect(**saved) if saved else (None if record else recalled_original(wid))
            connected = displays.current()
            lost = set(record.get("outputs", [])) - {d.output for d in connected}
            if connected and (lost or not original or not any(d.frame.intersection(original) for d in connected)):
                original = session_state.visible_rect(original, connected)
            if identity:
                record.update(client=identity, active=False, paused=True, restore_verified=False)
                session_state.store(STATE_DIR, install.wow_folder, record)
            got = restore_bounds(s, wid, original)
            if original is None:
                say("WoW's window is a normal window again; move it where you like.")
            elif got == original:
                say("WoW's window is back where it was (%s)." % original)
                forget_original()
                if identity:
                    record["restore_verified"] = True
                    session_state.store(STATE_DIR, install.wow_folder, record)
            else:
                say("WoW's window didn't go fully back: it is at %s, it was at %s. Move it with your desktop's "
                    "Move/Resize, or WoW's Windowed setting." % (got, original))
                return False
        log("restore")
        return True
    except (Problem, OSError) as e:
        say(_problem_text(e))
        return False


def remember_original(wid: int, before: Rect) -> None:
    """Preserve the first pre-span rectangle for this window."""
    if recalled_original(wid) is None:
        topology.write_atomic(ORIGINAL_FILE, json.dumps({"window": wid, "x": before.x, "y": before.y,
                                                         "width": before.width, "height": before.height}))


def recalled_original(wid: int) -> Optional[Rect]:
    try:
        with open(ORIGINAL_FILE, encoding="utf-8") as f:
            o = json.load(f)
        # A different window (WoW restarted) may be anywhere now; only the same window goes back
        return Rect(o["x"], o["y"], o["width"], o["height"]) if o.get("window") == wid else None
    except (OSError, ValueError, KeyError, TypeError):
        return None


def forget_original() -> None:
    try:
        os.unlink(ORIGINAL_FILE)
    except OSError:
        pass


@_exclusive
def repair(s, say=print, *, expected=None):
    install = addon.AddonInstall(wow_folder(s))
    record = session_state.load(STATE_DIR, install.wow_folder)
    if trial.pending_path(STATE_DIR, install.wow_folder).exists():
        return False
    wid = find_client(s, strict=True)
    identity = window.client_identity(wid) if wid else {}
    if not identity or not record.get("active") or record.get("client") != identity or (expected and identity != expected):
        return False
    session_state.check_binding(s, wid)
    ds = displays.current()
    plan = preview(without_frame_if_helper(s), ds)
    if (window.geometry(wid) != Rect(**record["target"]) or session_state.signature(plan) != record["confirmed"]
            or (plan.controller_aim and not clipping.owned(wid))
            or trial.hold_path(STATE_DIR, install.wow_folder, plan, ds).exists()):
        return False
    if topology.repair_owned(destination(s), STATE_DIR):
        say("Repaired the confirmed layout after an addon update. Type /reload in WoW.")
    elif expected is None:
        say("No repair needed or another writer owns the file. The current layout was preserved.")
    return True


@_exclusive
def snapshot(s, say=print):
    from . import forever
    say(forever.snapshot(wow_folder(s)))
    return True


def _r(p) -> str:
    return "%d,%d %dx%d" % (p.x, p.y, p.width, p.height)


def signature_text(p: SpanPlan) -> str:
    return "%s phys=%dx%d game=%s ws=%s" % (p.mode, p.physical_width, p.physical_height, _r(p.game),
                                            _r(p.workspace_rect))


def planned_pixels(plan):
    total = plan.physical_width * plan.physical_height
    summary = ("Planned WoW canvas: %d x %d = %s pixels (%.2fx Mainhand area)." %
               (plan.physical_width, plan.physical_height, format(total, ","), total / (plan.game.width * plan.game.height)))
    workspaces = [r for _, r in plan.regions.values()] if plan.regions else [plan.workspace_rect]
    assigned = plan.game.width * plan.game.height + sum(r.width * r.height for r in workspaces)
    unused = total - assigned
    if unused > 0:
        summary += " Canvas outside assigned regions: {:,} pixels ({:.1%}).".format(unused, unused / total)
    return summary


def window_pixels(plan, current=None):
    summary = planned_pixels(plan)
    total = plan.physical_width * plan.physical_height
    if current is None or current.width <= 0 or current.height <= 0:
        return summary + " Current window dimensions unavailable."
    delta = total - current.area
    return (summary + " Current WoW window: %d x %d. Change: %+d pixels (%+.1f%%)." %
            (current.width, current.height, delta, delta * 100 / current.area))


def review_pixels(s: Settings, plan: SpanPlan) -> str:
    wid = find_client(s)
    outer = window.geometry(wid) if wid else None
    current = inside_wine_frame(without_frame_if_helper(s), outer) if outer else None
    return window_pixels(plan, current)


def diagnostics(s: Settings) -> str:
    """Everything worth pasting when asking for help (no personal files, just the setup)."""
    lines = ["Offhand Linux Companion " + __version__]
    sess = window.session()
    lines.append("Session: " + sess.label)
    lines.append("Window manager offers: " + (", ".join(window.capabilities()) or "none of what's used"))
    from . import desktop
    lines += desktop.diagnostic_lines()
    lines.append("Remote session: " + ("yes" if remote_session() else "not indicated"))
    need = window.missing_tools()
    lines.append("Missing packages: " + (", ".join(need) if need else "none"))
    ds = displays.current()
    lines.append("Displays:")
    lines += ["  " + d.summary + "  at " + str(d.frame) for d in ds] or ["  (none read; is xrandr installed?)"]
    if ds and s.layout == "partial":
        lines.append("Layout: custom on %s: window %d wide at the %s edge, workspace %d, game %d on the %s"
                     % (split_display(s, ds), s.partial_width, s.partial_edge, s.partial_workspace,
                        s.partial_width - s.partial_workspace, "left" if s.game_on_left else "right"))
    elif ds and splitting(s, ds):
        side = "left" if s.game_on_left else "right"
        lines.append("Layout: split %s (game on the %s)" % (split_display(s, ds), side))
    else:
        main, work = chosen(s, ds)
        lines.append("Layout: two displays   Mainhand: %s   Workspace: %s" % (main or "-", work or "-"))
    try:
        folder = wow_folder(s)
        st = addon.AddonInstall(folder).status()
        lines.append("WoW folder: " + folder)
        lines.append("Offhand: %s (schemas %s, workspaces %s)" % (st.label, st.schemas or "-", st.max_workspaces))
        gx = addon.wow_display_settings(folder)
        problem = addon.display_mode_problem(gx)
        lines.append("WoW display mode: " + ("Windowed (Fullscreen)" if gx.get("gxmaximize") == "1" else
                                             "unknown (no Config.wtf yet)" if not gx else "Windowed")
                     + ((" - " + problem) if problem else ""))
        lines.append(helper.describe(helper.status(helper.prefix_of(folder))))
    except Problem as e:
        lines.append("WoW folder: " + str(e))
    if any(s.wine_frame):
        lines.append("Wine's frame inside WoW's window (left, top, right, bottom): %s" % s.wine_frame)
    current = wid = outer = None
    try:
        wid = find_client(s, strict=True)
        outer = window.geometry(wid) if wid else None
        if outer is not None:
            current = inside_wine_frame(without_frame_if_helper(s), outer)
        lines.append("WoW window: " + ("%d at %s" % (wid, outer) if wid else "not running"))
    except window.MultipleWindows as e:
        lines.append("WoW window: " + str(e))
    try:
        p = preview(s, ds)
        lines.append("Plan: " + signature_text(p))
        if p.controller_aim:
            lines.append(p.notes[-1])
        lines.append(window_pixels(p, current))
        if current is not None and current.width > 0 and current.height > 0:
            # Both rectangles are in X11 desktop pixels, after removing Wine's frame.
            intended = p.content
            edges = (max(0, current.x - intended.x), max(0, current.y - intended.y),
                     max(0, intended.right - current.right), max(0, intended.bottom - current.bottom))
            lines.append("Distance short of planned edges (left/top/right/bottom): %d/%d/%d/%d px." % edges)
    except (Problem, PlanError) as e:
        lines.append("Plan: " + str(e))
    if wid and outer and s.wow_folder:
        try:
            record = session_state.load(STATE_DIR, s.wow_folder)
            if record.get("client") and record["client"] == window.client_identity(wid):
                if record.get("active") and record.get("target"):
                    target = Rect(**record["target"])
                    if (outer.width, outer.height) != (target.width, target.height):
                        lines.append("Observed window size differs from the confirmed span (%s). "
                                     "Companion still records this span as active." % target)
                elif record.get("restore_verified"):
                    lines.append("Companion previously restored this client's window and verified its bounds.")
        except (OSError, ValueError, TypeError, KeyError, AttributeError):
            lines.append("The saved Companion span history could not be read.")
    return "\n".join(lines)


def helper_prefix(s: Settings) -> str:
    """WoW's Wine install (the folder holding drive_c), for the frame helper."""
    prefix = helper.prefix_of(wow_folder(s))
    if prefix is None:
        raise Problem("WoW's folder isn't inside a Wine install (no drive_c with a user.reg above it), so the "
                      "frame helper has nowhere to go.")
    return prefix


def helper_install(s: Settings, say: Callable[[str], None] = print) -> bool:
    """Install the helper and configure its Lutris launcher."""
    try:
        prefix = helper_prefix(s)
        say(helper.install(prefix))
        say(helper.lutris_setup(prefix))
        say("Start the game from Lutris as usual (Lutris starts the helper, the helper starts Battle.net), then "
            "Span WoW Now and /reload. Don't start the helper with Lutris's \"Run EXE inside Wine prefix\": that "
            "opens Wine without the game's graphics settings.")
        log("frame helper installed")
        return True
    except (Problem, helper.HelperProblem, OSError) as e:
        say(str(e))
        return False


def helper_remove(s: Settings, say: Callable[[str], None] = print) -> bool:
    """Remove the helper and restore the Lutris launcher."""
    try:
        prefix = helper_prefix(s)
        undone = helper.lutris_undo(prefix)
        if undone:
            say(undone)
        say(helper.remove(prefix))
        log("frame helper removed")
        return True
    except (Problem, helper.HelperProblem, OSError) as e:
        say(str(e))
        return False


# --- autostart and the watcher ---------------------------------------------------------------------------

def autostart_enabled() -> bool:
    return os.path.exists(AUTOSTART)


def autostart_command() -> str:
    """How to start the watcher at login: the launcher's full path (a login doesn't read your shell's PATH),
    run through distrobox-enter when the Companion lives in a Distrobox container."""
    import shutil
    launcher = shutil.which("offhand-companion") or "offhand-companion"
    if " " in launcher:
        launcher = '"%s"' % launcher
    command = launcher + " watch"
    container = os.environ.get("CONTAINER_ID")
    if container:          # inside a Distrobox: the login (outside the box) starts it through distrobox-enter
        command = "distrobox-enter -n %s -- %s" % (container, command)
    return command


def set_autostart(on: bool, command: Optional[str] = None) -> None:
    if on:
        os.makedirs(os.path.dirname(AUTOSTART), exist_ok=True)
        with open(AUTOSTART, "w", encoding="utf-8") as f:
            f.write("[Desktop Entry]\nType=Application\nName=Offhand Companion (watcher)\n"
                    "Comment=Spans WoW over two displays when it starts and when displays change\n"
                    "Exec=%s\nIcon=offhand-companion\nTerminal=false\nNoDisplay=true\n"
                    "X-GNOME-Autostart-enabled=true\n" % (command or autostart_command()))
    elif os.path.exists(AUTOSTART):
        os.unlink(AUTOSTART)


class Watcher:
    """Spans when WoW's window appears (after START_DELAY) and when the displays change while it runs.

    tick() is called every couple of seconds (by the app's timer or the watch command's loop)."""

    def __init__(self, settings_fn: Callable[[], Settings], say: Callable[[str], None] = log,
                 clock: Callable[[], float] = time.monotonic,
                 find=None, read_displays=None, do_span=None, bars=None):
        self.coverage = coverage.Publisher()
        self.settings_fn = settings_fn
        self.say = say
        self.clock = clock
        self.find = find
        # The arrangement is all a check needs: no monitor model names (they cost a slow xrandr --verbose)
        self.read_displays = read_displays or (lambda: displays.current(names=False))
        self.do_span = do_span or (lambda s: span(s, say, automatic=True))
        self.stable = None
        self.attempts = {}
        self.last_file = None
        self.saw_game = True  # also check a closed Forever installation at startup
        self.bars = bars or (lambda playing: gnome.while_playing(playing) if gnome.gnome_session() else None)
        self.playing = None                       # what the GNOME bars were last set for (None: not yet)
        self.wid = None
        self.selected = None
        self.signature = None
        self.due = None
        self.last_displays: List[Display] = []      # what the last check saw (the app reuses it)

    def tick(self) -> None:
        with window.shared_connection():
            self._tick()

    def _tick(self) -> None:
        s = self.settings_fn()
        if os.path.exists(os.path.join(STATE_DIR, "monitoring.paused")):
            self.due = self.signature = self.wid = self.stable = None
            self.stopped()
            return
        wid = self.find() if self.find else find_client(s)
        self.last_displays = self.read_displays()
        usable = wid is not None and bool(self.last_displays) and not missing_output(s, self.last_displays)
        self.bars_for(s, usable and needs_free_edges(s, self.last_displays))
        self.observe_coverage(s, wid)
        if self.maintain(s, wid):
            self.due = None
            return
        if not s.auto_span:
            self.due = None
            return
        now = self.clock()
        sig = displays.signature(self.last_displays)
        # XIDs may be reused across a quick restart.
        selected = s.selected_client or None
        if wid != self.wid or selected != self.selected:
            self.selected = selected
            self.wid = wid
            delay = start_delay(s)
            self.due = now + delay if wid is not None else None
            if wid is not None:
                self.say("WoW started; spanning in %d seconds." % delay)
        elif sig != self.signature and self.signature is not None and wid is not None:
            self.due = now + CHANGE_DELAY
            self.say("Displays changed; spanning again in %d seconds." % CHANGE_DELAY)
        self.signature = sig
        if self.due is not None and now >= self.due:
            self.due = None
            self.do_span(s)

    def observe_coverage(self, s, wid):
        # Never create the placeholder in older installations. Keep manual
        # placement observable even when the user has turned auto-span off.
        try:
            folder = (s.wow_folder or session_state.client_folder(wid)) if wid and not remote_session() else ""
            path = Path(folder) / "Interface/AddOns/Offhand/Core" / coverage.FILENAME
            if not folder or not path.is_file():
                self.coverage.withdraw()
                return
            os.makedirs(STATE_DIR, exist_ok=True)
            with open(os.path.join(STATE_DIR, "placement.lock"), "a") as lock:
                try:
                    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                except BlockingIOError:
                    return
                ids = window.wow_windows()
                folder = os.path.realpath(folder)
                if (wid not in ids or session_state.client_folder(wid) != folder
                        or any(session_state.client_folder(other) in ("", folder) for other in ids if other != wid)
                        or trial.pending_path(STATE_DIR, folder).exists()):
                    self.coverage.withdraw()
                    return
                outer = window.geometry(wid)
                effective = without_frame_if_helper(replace(s, wow_folder=folder))
                drawable = inside_wine_frame(effective, outer) if outer else None
                self.coverage.update(path, coverage.fields(drawable, self.last_displays))
        except OSError:
            # The addon may be upgraded, or the game folder may be read-only.
            # The addon's freshness check expires any previous measurement.
            return

    def maintain(self, s, wid):
        if not s.wow_folder:
            return False
        if trial.pending_path(STATE_DIR, s.wow_folder).exists():
            return True
        if wid is None:
            if s.forever_recovery and self.saw_game:
                from . import forever
                if not forever.game_running():
                    self.saw_game = False
                    try:
                        snapshot(s, self.say)
                    except (Problem, OSError, ValueError) as exc:
                        self.say("Forever snapshot skipped: " + str(exc))
            self.stable = None
            return False
        self.saw_game = True
        record = session_state.load(STATE_DIR, s.wow_folder)
        identity = record.get("client")
        if not identity or wid != identity.get("window") or window.client_identity(wid) != identity:
            self.stable = None
            return False
        if record.get("paused"):
            self.stable = None
            return True
        if not record.get("active"):
            return False
        ds = self.last_displays
        remote_changed = (record.get("remote") and record.get("arrangement") != displays.signature(ds))
        if ds and (remote_changed or set(record["outputs"]) - {d.output for d in ds}):
            restore(s, self.say, expected=identity)
            return True
        target = Rect(**record["target"])
        got = window.geometry(wid)
        if got == target:
            self.stable = record["confirmed"]
            path = addon.AddonInstall(s.wow_folder).topology_file
            try:
                st = os.stat(path)
                fingerprint = (path, st.st_mtime_ns, st.st_size)
            except FileNotFoundError:
                fingerprint = (path, None, None)
            if fingerprint != self.last_file:
                if repair(s, self.say, expected=identity):
                    self.last_file = fingerprint
        elif (s.graphics_recovery and os.path.basename(s.wow_folder) in ("_retail_", "_anniversary_")
              and self.stable == record["confirmed"] and got is not None and clipping.owned(wid)):
            original = Rect(**record["original"])
            if (got.width, got.height) == (original.width, original.height) != (target.width, target.height):
                now = self.clock()
                times = [t for t in self.attempts.get(wid, []) if now-t < 300]
                self.stable = None
                if len(times) < 3 and (not times or now-times[-1] >= 10):
                    self.attempts[wid] = times + [now]
                    span(s, self.say, automatic=True, expected=identity)
        return False

    def bars_for(self, s: Settings, playing: bool) -> None:
        """GNOME's dock and top bar: hidden while WoW runs with a layout that needs it, back when it closes (only
        if the player chose so)."""
        if not s.hide_bars_while_playing:
            if self.playing:                      # turned off while WoW runs: put them back now
                self.bars(False)
            self.playing = None
            return
        if playing != self.playing:
            self.playing = playing
            self.bars(playing)
            self.say("WoW is running with a layout over part of the display: GNOME's dock and top bar hide."
                     if playing else "GNOME's dock and top bar are back.")

    def stopped(self) -> None:
        """The watcher is ending: don't leave the desktop without its dock and top bar."""
        try:
            self.coverage.withdraw()
        except OSError:
            pass
        if self.playing:
            self.bars(False)
            self.playing = None


def set_monitoring(on):
    path = os.path.join(STATE_DIR, "monitoring.paused")
    if not on:
        topology.write_atomic(path, "paused")
    elif os.path.exists(path):
        os.unlink(path)


def _lock_path() -> str:
    return os.path.join(STATE_DIR, "watch.lock")


def single_watcher_lock():
    """Only one watcher at a time (the app and the autostarted watcher would otherwise both span).

    The lock file also holds the watcher's process id, so 'offhand-companion stop' can end exactly it."""
    try:
        os.makedirs(STATE_DIR, exist_ok=True)
        # Kept open (not a with-block) for as long as this process watches: the lock lasts as long as the file is
        # open. Opened without emptying it: a running watcher's id must survive another process checking the lock.
        f = open(_lock_path(), "a+")  # noqa: SIM115
    except OSError:
        return None                    # no writable state folder: work without watching rather than fail
    try:
        fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        f.close()
        return None
    f.seek(0)
    f.truncate()
    f.write(str(os.getpid()))
    f.flush()
    return f


def stop_watcher() -> bool:
    """Ends the running watcher (the background one, or the app's window if it is the one watching).
    False when none is running."""
    import signal
    try:
        f = open(_lock_path(), "r")  # noqa: SIM115 - closed below
    except OSError:
        return False
    with f:
        try:
            fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return False                       # we got the lock, so nothing holds it: no watcher
        except OSError:
            pass
        try:
            pid = int(f.read().strip() or "0")
        except ValueError:
            return False
    if pid <= 1 or pid == os.getpid():
        return False
    try:
        os.kill(pid, signal.SIGTERM)
    except OSError:
        return False
    log("stopped the watcher (process %d)" % pid)
    return True


def watch(interval: float = 2.0) -> int:
    lock = single_watcher_lock()
    if lock is None:
        print("Another Offhand Companion is already watching.")
        return 1
    import signal
    w = Watcher(Settings.load, say=lambda m: (print(m, flush=True), log(m)))
    print("Watching for WoW and display changes (Ctrl+C to stop).", flush=True)

    def ended(signum, frame):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, ended)       # 'offhand-companion stop' / Exit Companion: tidy up as for Ctrl+C
    try:
        while True:
            try:
                w.tick()
            except Exception as e:  # noqa: BLE001 - one failed check must not end the login-long watcher
                log("watcher: %s" % e)
            time.sleep(interval)
    except KeyboardInterrupt:
        return 0
    finally:
        w.stopped()


__all__ = ["Problem", "Settings", "Watcher", "diagnostics", "preview", "restore", "span", "watch", "write",
           "write_from_window"]
