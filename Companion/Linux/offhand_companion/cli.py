"""offhand-companion: the app with no arguments, else a command."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import os
import subprocess
import sys

from . import __version__, addon, core, displays, helper, window
from .geometry import PlanError, partial_problem
from . import desktop, layouts, session_state

LAYOUT_MESSAGES = {
    "auto": "Layout: automatic (split when only one display is connected).",
    "dual": "Layout: two displays.",
    "split": "Layout: one super-ultrawide split in half.",
    "partial": "Layout: custom (offhand-companion custom sets its sizes).",
}


def parser() -> argparse.ArgumentParser:
    ap = argparse.ArgumentParser(prog="offhand-companion",
                                 description="Spans World of Warcraft over two displays for the Offhand addon.")
    ap.add_argument("--version", action="version", version="Offhand Linux Companion " + __version__)
    sub = ap.add_subparsers(dest="cmd")
    sub.add_parser("app", help="open the window (the default)")
    sub.add_parser("status", help="displays, WoW, Offhand and the planned span (for help requests)")
    sub.add_parser("displays", help="list the displays")
    sub.add_parser("span", help="stretch WoW over the two displays and write the layout")
    sub.add_parser("test", help="try the window placement for 20 seconds; Keep publishes the layout")
    sub.add_parser("write", help="write the layout only, from where WoW's window is now")
    sub.add_parser("restore", help="restore the layout that preceded this Companion's first write")
    sub.add_parser("watch", help="span when WoW starts and when displays change")
    sub.add_parser("stop", help="stop the running watcher")
    c = sub.add_parser("choose", help="pick the displays (names from 'displays'); for split, just --mainhand")
    c.add_argument("--mainhand", required=True)
    c.add_argument("--workspace")
    lay = sub.add_parser("layout", help="two displays, one super-ultrawide split in half, or automatic")
    lay.add_argument("name", choices=["auto", "dual", "split", "partial"])
    part = sub.add_parser("custom", help="custom one-display layout (as the Windows Companion's): WoW's window "
                                         "width, Offhand's workspace width inside it, and the display edge it sits at")
    size = part.add_mutually_exclusive_group(required=True)
    size.add_argument("--width", type=int, help="WoW's window: the workspace plus the game")
    size.add_argument("--game", type=int, help="the game's width (the window is then workspace + game)")
    part.add_argument("--workspace", type=int, required=True)
    part.add_argument("--edge", choices=["left", "right"], default="left")
    side = sub.add_parser("side", help="split layout: which half the game takes")
    side.add_argument("half", choices=["left", "right"])
    sub.add_parser("swap", help="exchange the game and workspace in a standard layout")
    aim = sub.add_parser("aim", help="align gamepad aim on two local Forever displays")
    aim.add_argument("state", choices=["on", "off"])
    f = sub.add_parser("folder", help="show the WoW Forever folders found, or set one")
    f.add_argument("path", nargs="?")
    a = sub.add_parser("auto", help="turn auto-span on or off")
    a.add_argument("state", choices=["on", "off"])
    s = sub.add_parser("autostart", help="start the watcher when you log in")
    s.add_argument("state", choices=["on", "off"])
    fr = sub.add_parser("frame", help="allow for the title bar Wine draws inside WoW's window: give the size WoW "
                                      "reports after a span (/run print(GetPhysicalScreenSize())), e.g. 5112x1406; "
                                      "or 'none'")
    fr.add_argument("size")
    dl = sub.add_parser("delay", help="seconds after WoW starts before the automatic span (0-60)")
    dl.add_argument("seconds", type=int)
    bd = sub.add_parser("border", help="hide Wine's title bar and border just off the screen, or show them")
    bd.add_argument("state", choices=["hide", "show"])
    hp = sub.add_parser("helper", help="the frame helper, which takes the title bar off WoW's window from inside "
                                       "Wine: install, remove or status (close WoW and Battle.net first)")
    hp.add_argument("action", choices=["install", "remove", "status"])
    br = sub.add_parser("bars", help="GNOME: hide the dock and top bar while WoW runs (back when it closes), or not")
    br.add_argument("state", choices=["on", "off"])
    m = sub.add_parser("method", help="how WoW's window is placed")
    m.add_argument("name", choices=["auto", "kwin", "fullscreen", "borderless"])
    sub.add_parser("clients", help="list WoW windows and their installations")
    target = sub.add_parser("client", help="bind a running window to its installation or use auto")
    target.add_argument("window")
    target.add_argument("folder", nargs="?")
    profile = sub.add_parser("profile", help="manage named workspace plans")
    profile.add_argument("action", choices=["list", "save", "load", "rename", "delete", "show"])
    profile.add_argument("name", nargs="?")
    profile.add_argument("value", nargs="?", help="JSON file for save, or new name for rename")
    recovery = sub.add_parser("recovery", help="opt in to automatic recovery or take a closed-game snapshot")
    recovery.add_argument("kind", choices=["forever", "graphics"])
    recovery.add_argument("action", choices=["on", "off", "now"])
    up = sub.add_parser("updates", help="check for a newer release (--install: download, verify and install it)")
    up.add_argument("--install", action="store_true")
    for command in ("tray", "pause", "resume", "repair"):
        sub.add_parser(command)
    return ap


# --- one function per command: (settings, args) -> exit code ------------------------------------------------

def cmd_app(settings, args) -> int:
    if not (os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY")):
        print("No desktop to open a window on; try 'offhand-companion status'.")
        return 1
    from .gui import run          # GTK loads only for the window, so the commands work without it
    return run()


def cmd_status(settings, args) -> int:
    print(core.diagnostics(settings))
    return 0


def cmd_displays(settings, args) -> int:
    for d in displays.current():
        print(d.summary + "  at " + str(d.frame) + "   [name: " + d.output + "]")
    return 0


def cmd_choose(settings, args) -> int:
    names = {d.output for d in displays.current()}
    for n in (args.mainhand, args.workspace):
        if n is not None and n not in names:
            print("No display named %s. Names: %s" % (n, ", ".join(sorted(names))))
            return 1
    settings.mainhand = args.mainhand
    if args.workspace:
        settings.workspace = args.workspace
    settings.save()
    print("Mainhand %s%s." % (args.mainhand, (", workspace " + args.workspace) if args.workspace else ""))
    return 0


def cmd_layout(settings, args) -> int:
    settings.layout = args.name
    settings.save()
    print(LAYOUT_MESSAGES[args.name])
    return 0


def cmd_custom(settings, args) -> int:
    ds = displays.current()
    if not ds:
        print("No display was read.")
        return 1
    output = core.split_display(settings, ds)
    d = next((x for x in ds if x.output == output), None)
    if d is None:
        print("Saved display %s is disconnected. Use choose --mainhand to select a connected display." % output)
        return 1
    if args.width is None:
        args.width = args.workspace + args.game
    problem = partial_problem(d.frame, args.width, args.workspace)
    if problem:
        print(problem)
        return 1
    settings.layout = "partial"
    settings.partial_width, settings.partial_workspace, settings.partial_edge = args.width, args.workspace, args.edge
    settings.save()
    print("Custom layout on %s: WoW's window %d wide at the %s edge; workspace %d, game %d (on the %s)."
          % (d.output, args.width, args.edge, args.workspace, args.width - args.workspace,
             "left" if settings.game_on_left else "right"))
    return 0


def cmd_side(settings, args) -> int:
    settings.game_on_left = args.half == "left"
    settings.save()
    print("Split: the game takes the %s half." % args.half)
    return 0


def cmd_folder(settings, args) -> int:
    if args.path:
        path = os.path.abspath(os.path.expanduser(args.path))
        if not os.path.isdir(os.path.join(path, "Interface")):
            print("That isn't a WoW folder (no Interface folder inside). Choose the _forever_ folder.")
            return 1
        session_state.require_restored(settings)
        settings.selected_client = {}
        settings.wow_folder = path
        settings.save()
        print("WoW folder: " + path)
        return 0
    found = addon.candidate_folders()
    print("Using: " + (settings.wow_folder or "(none chosen)"))
    for p in found:
        print("Found: " + p + "   Offhand " + addon.AddonInstall(p).status().label)
    if not found:
        print("No WoW Forever folder found in the usual Wine, Lutris, Steam or Bottles places.")
    return 0


def cmd_auto(settings, args) -> int:
    settings.auto_span = args.state == "on"
    settings.save()
    print("Auto-span " + args.state + ".")
    return 0


def cmd_autostart(settings, args) -> int:
    core.set_autostart(args.state == "on")
    print("The watcher %s start when you log in." % ("will" if args.state == "on" else "won't"))
    return 0


def cmd_frame(settings, args) -> int:
    if args.size.lower() in ("none", "off", "0"):
        settings.wine_frame = [0, 0, 0, 0]
        settings.save()
        print("No frame allowed for.")
        return 0
    try:
        w, h = (int(v) for v in args.size.lower().replace(" ", "").split("x"))
    except ValueError:
        print("Give WoW's size as WIDTHxHEIGHT, e.g. 5112x1406.")
        return 1
    try:
        wid = core.find_client(settings, strict=True)
    except window.MultipleWindows as exc:
        print(str(exc))
        return 1
    g = window.geometry(wid) if wid else None
    if g is None:
        print("WoW isn't running (no window found). Start it, span, /reload, then run this.")
        return 1
    try:
        settings.wine_frame = core.frame_from_report(g, w, h)
    except core.Problem as e:
        print(e)
        return 1
    settings.save()
    print("Wine's frame: left %d, top %d, right %d, bottom %d. Writing the layout again:"
          % tuple(settings.wine_frame))
    return 0 if core.write_from_window(settings) else 1


def cmd_delay(settings, args) -> int:
    settings.start_delay = max(0, min(60, args.seconds))
    settings.save()
    print("Automatic span %d seconds after WoW starts." % settings.start_delay)
    return 0


def cmd_border(settings, args) -> int:
    settings.hide_wine_frame = args.state == "hide"
    settings.save()
    if not any(settings.wine_frame):
        print("Saved. It takes effect once the Companion knows Wine's frame (offhand-companion frame WIDTHxHEIGHT).")
    else:
        print("Wine's title bar and border will be %s on the next span (offhand-companion span)."
              % ("hidden off the screen" if settings.hide_wine_frame else "shown"))
    return 0


def cmd_updates(settings, args) -> int:
    from . import updater
    try:
        if not getattr(args, "install", False):
            print(updater.check_message())
            return 0
        restart_with = updater.install_update(print)
    except updater.UpdateError as exc:
        print(exc)
        return 1
    try:
        folder = core.wow_folder(settings)
        updater.install_addon(addon.AddonInstall(folder).status(), folder,
                              os.path.join(core.STATE_DIR, "addon-backups"), print)
    except (updater.UpdateError, core.Problem) as exc:
        print(exc)
    if restart_with is not None:
        if core.stop_watcher():
            subprocess.Popen([restart_with, "watch"], start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            print("Restarted the background watcher on the new version.")
        print("Open the Companion again to use the new version.")
    return 0


def cmd_stop(settings, args) -> int:
    if core.stop_watcher():
        print("Stopped the watcher.")
        return 0
    print("No watcher was running.")
    return 0


def cmd_helper(settings, args) -> int:
    if args.action == "install":
        return 0 if core.helper_install(settings) else 1
    if args.action == "remove":
        return 0 if core.helper_remove(settings) else 1
    try:
        prefix = core.helper_prefix(settings)
    except core.Problem as e:
        print(e)
        return 1
    st = helper.status(prefix)
    print(helper.describe(st))
    print("Wine install: " + prefix)
    if not st["bundled"]:
        print("This build of the Companion doesn't include the helper.")
    elif st["installed"] and not st["running"]:
        for line in helper.lutris_steps(prefix):
            print(line)
    return 0


def cmd_bars(settings, args) -> int:
    settings.hide_bars_while_playing = args.state == "on"
    settings.save()
    if settings.hide_bars_while_playing:
        print("GNOME's dock and top bar will hide while WoW runs and come back when it closes (the watcher does it: "
              "keep auto-span or start-at-login on).")
    else:
        print("GNOME's dock and top bar stay in place (the watcher puts them back within a few seconds).")
    return 0


def cmd_method(settings, args) -> int:
    settings.method = args.name
    settings.save()
    print("Placement: " + args.name + ".")
    return 0


def cmd_client(s, args):
    if args.window == "auto":
        session_state.require_restored(s)
        s.selected_client = {}
        s.save()
        return 0
    wid = int(args.window, 0)
    folder = args.folder or session_state.client_folder(wid) or s.wow_folder
    session_state.select(s, wid, folder)
    print("Selected WoW window %s in %s" % (hex(wid), folder))
    return 0


def cmd_clients(s, args):
    for wid in window.wow_windows():
        identity = window.client_identity(wid)
        print("%s  PID %s  %s" % (hex(wid), identity.get("pid", "?"), session_state.client_folder(wid) or "choose folder"))
    return 0


def cmd_profile(s, args):
    action, name = args.action, args.name
    if action == "list":
        for item in sorted(s.profiles):
            print(item)
        return 0
    name = layouts.title(name)
    if action == "save":
        if not args.value:
            raise ValueError("Supply the workspace JSON file.")
        path = Path(args.value)
        if path.stat().st_size > 16384:
            raise ValueError("Workspace document exceeds 16 KiB.")
        layouts.save(s, name, json.loads(path.read_text(encoding="utf-8")), displays.current())
        return 0
    if name not in s.profiles:
        raise ValueError("Unknown workspace plan: " + name)
    if action == "show":
        print(json.dumps(s.profiles[name], indent=2))
        return 0
    if action == "load":
        layouts.resolve(s.profiles[name], displays.current())
        s.active_profile, s.layout, s.auto_span = name, "regions", False
    elif action == "rename":
        new = layouts.title(args.value)
        if new in s.profiles:
            raise ValueError("A workspace plan already uses that name.")
        doc = s.profiles.pop(name)
        doc["name"] = new
        s.profiles[new] = doc
        if s.active_profile == name:
            s.active_profile = new
    elif action == "delete":
        if s.layout == "regions" and s.active_profile == name:
            raise ValueError("Choose another layout before deleting the active plan.")
        del s.profiles[name]
    s.save()
    return 0


def cmd_recovery(s, args):
    if args.action == "now":
        if args.kind == "forever":
            return 0 if core.snapshot(s) else 1
        raise ValueError("For immediate graphics recovery use Span WoW Now.")
    setattr(s, args.kind + "_recovery", args.action == "on")
    s.save()
    return 0


def cmd_test(s, args):
    import select
    if not sys.stdin.isatty():
        print("Open an interactive terminal to test a span.")
        return 1
    plan = core.preview(s)
    print(core.signature_text(plan))
    print(core.review_pixels(s, plan))
    print("Type start and press Enter to move WoW, or press Enter to cancel: ", end="", flush=True)
    if sys.stdin.readline().strip().lower() != "start":
        return 0
    shown = False
    def poll(seconds, geometry):
        nonlocal shown
        if not shown:
            print(geometry + " Type keep and press Enter within %d seconds, or press Enter to undo." % seconds, flush=True)
            shown = True
        if select.select([sys.stdin], [], [], 0)[0]:
            return sys.stdin.readline().strip().lower() == "keep"
        return None
    return 0 if core.span(s, trial_poll=poll) else 1


def cmd_swap(s, args):
    new = core.swapped_settings(s, core.displays.current())
    new.save()
    print("Swapped. Use Test WoW Span to try the preview.")
    return 0


def cmd_aim(s, args):
    s.controller_aim = args.state == "on"
    if s.controller_aim:
        p = core.preview(s)
        if not p.controller_aim:
            raise core.Problem("Select a local Forever folder and two full displays first.")
        print(p.notes[-1])
    s.save()
    print("Alignment %s. Use offhand-companion test to try the layout." % args.state)
    return 0


def cmd_monitor(s, args):
    core.set_monitoring(args.cmd == "resume")
    return 0


COMMANDS = {
    "swap": cmd_swap, "aim": cmd_aim,
    "clients": cmd_clients, "client": cmd_client, "profile": cmd_profile, "recovery": cmd_recovery,
    "pause": cmd_monitor, "resume": cmd_monitor,
    "repair": lambda s, args: 0 if core.repair(s) else 1,
    "updates": cmd_updates,
    "tray": lambda s, args: desktop.tray(),
    "app": cmd_app,
    "status": cmd_status,
    "displays": cmd_displays,
    "span": lambda settings, args: 0 if core.span(settings) else 1,
    "test": cmd_test,
    "write": lambda settings, args: 0 if core.write_from_window(settings) else 1,
    "restore": lambda settings, args: 0 if core.restore(settings) else 1,
    "watch": lambda settings, args: core.watch(),
    "stop": cmd_stop,
    "border": cmd_border,
    "delay": cmd_delay,
    "choose": cmd_choose,
    "layout": cmd_layout,
    "custom": cmd_custom,
    "side": cmd_side,
    "folder": cmd_folder,
    "auto": cmd_auto,
    "autostart": cmd_autostart,
    "frame": cmd_frame,
    "helper": cmd_helper,
    "bars": cmd_bars,
    "method": cmd_method,
}


def main(argv=None) -> int:
    args = parser().parse_args(argv)
    try:
        return COMMANDS[args.cmd or "app"](core.Settings.load(), args)
    except (OSError, ValueError, PlanError, core.Problem) as exc:
        print(str(exc), file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
