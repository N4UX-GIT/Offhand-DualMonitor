"""The frame helper (offhand-frame.exe): put into WoW's Wine install, and seen running.

The helper is a small Windows program that takes the Windows title bar and border off WoW's window from inside
Wine (see helper/offhand-frame.c). Lutris starts it as the game, with Battle.net's launcher as its argument
(offhand-frame.exe --launch "...Battle.net Launcher.exe"), so it runs in the very same Wine session, with the
same settings, as Battle.net and WoW. (Started any other way, such as Lutris's "Run EXE inside Wine prefix" on
its own, it can open a Wine session without the game's graphics settings that WoW then starts in.)

Here: copying it into the Wine install (the folder that holds drive_c), taking it out again, and telling
whether it's running. 0.6.0 also put it in Wine's startup list (user.reg), which Lutris never runs; remove
takes that line out again, only while no Windows program runs (Wine writes its registry back when it stops),
after a backup.
"""
from __future__ import annotations

import os
import re
import shutil
import time
from typing import List, Optional

EXE = "offhand-frame.exe"
FOLDER = "OffhandCompanion"                       # C:\OffhandCompanion (no spaces: a plain startup command)
VALUE = "OffhandCompanionFrameHelper"
RUN_KEY = r"[Software\\Microsoft\\Windows\\CurrentVersion\\Run]"   # as user.reg writes it
COMMAND = "C:\\\\%s\\\\%s" % (FOLDER, EXE)           # as written in user.reg (backslashes doubled)


class HelperProblem(Exception):
    """Something the player can act on, as a sentence."""


def bundled() -> Optional[str]:
    """The helper shipped with the Companion: next to the app's code (packages) or in build/ (the repository)."""
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    for path in (os.path.join(here, EXE), os.path.join(here, "build", EXE)):
        if os.path.isfile(path):
            return path
    return None


def prefix_of(wow_folder: str) -> Optional[str]:
    """The Wine install holding WoW's folder: the folder that holds drive_c."""
    if not wow_folder:
        return None
    parts = os.path.abspath(wow_folder).split(os.sep)
    for i in range(len(parts) - 1, 0, -1):
        if parts[i] == "drive_c":
            prefix = os.sep.join(parts[:i]) or os.sep
            return prefix if os.path.isfile(os.path.join(prefix, "user.reg")) else None
    return None


def _registry(prefix: str) -> str:
    return os.path.join(prefix, "user.reg")


def installed_exe(prefix: str) -> str:
    return os.path.join(prefix, "drive_c", FOLDER, EXE)


def in_startup(text: str) -> bool:
    """Whether user.reg's text has the helper in the startup list."""
    return _run_section(text) is not None and _value_line(text) is not None


def _run_section(text: str) -> Optional[int]:
    """Where the startup list's section starts in user.reg's text (its header line), or None."""
    m = re.search(r"^" + re.escape(RUN_KEY) + r"[^\n]*$", text, re.M)
    return m.start() if m else None


def _line_end(text: str, start: int) -> int:
    nl = text.find("\n", start)
    return len(text) if nl < 0 else nl + 1


def _section_end(text: str, start: int) -> int:
    m = re.compile(r"^\[", re.M).search(text, _line_end(text, start))
    return m.start() if m else len(text)


def _value_line(text: str) -> Optional[re.Match]:
    start = _run_section(text)
    if start is None:
        return None
    end = _section_end(text, start)
    return re.compile(r'^"' + re.escape(VALUE) + r'"=[^\n]*\n?', re.M).search(text, start, end)


def with_startup(text: str, now: Optional[int] = None) -> str:
    """user.reg's text with the helper in the startup list (the section added if missing)."""
    if in_startup(text):
        return text
    line = '"%s"="%s"\n' % (VALUE, COMMAND)
    start = _run_section(text)
    if start is None:
        if not text.endswith("\n"):
            text += "\n"
        return text + "\n%s %d\n%s" % (RUN_KEY, int(now if now is not None else time.time()), line)
    header_end = _line_end(text, start)
    # after the header and its #time line, if there is one
    m = re.compile(r"#time=[^\n]*\n").match(text, header_end)
    at = m.end() if m else header_end
    if at == len(text) and not text.endswith("\n"):
        text += "\n"
        at = len(text)
    return text[:at] + line + text[at:]


def without_startup(text: str) -> str:
    """user.reg's text with the helper's startup line taken out (the section itself stays: Wine made it)."""
    m = _value_line(text)
    return text if m is None else text[:m.start()] + text[m.end():]


def _cmdlines() -> List[str]:
    out = []
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            with open("/proc/%s/cmdline" % pid, "rb") as f:
                out.append(f.read().replace(b"\0", b" ").decode("utf-8", "replace"))
        except OSError:
            continue
    return out


def running(cmdlines: Optional[List[str]] = None) -> bool:
    """Whether the helper is running (any Wine install: Wine shows the Windows command line)."""
    return any(_program(c).lower() == EXE for c in (cmdlines if cmdlines is not None else _cmdlines()))


def running_in_prefix(prefix):
    """Wine helpers share a name across installations. Match the selected wine prefix."""
    if not prefix:
        return False
    selected = os.path.realpath(prefix)
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            with open("/proc/%s/cmdline" % pid, "rb") as stream:
                argv = stream.read().split(b"\0")
            if not any(_program(os.fsdecode(token)).lower() == EXE for token in argv[:2]):
                continue
            with open("/proc/%s/environ" % pid, "rb") as stream:
                values = dict(pair.split(b"=", 1) for pair in stream.read().split(b"\0") if b"=" in pair)
            path = values.get(b"WINEPREFIX") or os.path.join(values[b"HOME"], b".wine")
            if os.path.realpath(os.fsdecode(path)) == selected:
                return True
        except (OSError, KeyError):
            continue
    return False


def _program(cmdline: str) -> str:
    """The program's file name from a command line (Wine shows Windows paths: C:\\...\\name.exe)."""
    first = cmdline.strip().split(" ")[0]
    return re.split(r"[\\/]", first)[-1]


def windows_programs(cmdlines: Optional[List[str]] = None) -> List[str]:
    """Windows programs and Wine's own server, running now: while any runs, user.reg isn't touched."""
    found = []
    for c in (cmdlines if cmdlines is not None else _cmdlines()):
        low = c.lower()
        if "wineserver" in low or re.search(r"\.exe\b", low):
            found.append(_program(c) or c.strip()[:40])
    return found


def _require_stopped(cmdlines: Optional[List[str]] = None) -> None:
    progs = windows_programs(cmdlines)
    if progs:
        raise HelperProblem("Close WoW, Battle.net and anything else running in Wine first (still running: %s). "
                            "Wine writes its settings back when it stops and would undo the change."
                            % ", ".join(sorted(set(progs))[:5]))


def _backup(path: str) -> str:
    copy = "%s.offhand-backup-%s" % (path, time.strftime("%Y%m%d-%H%M%S"))
    shutil.copy2(path, copy)
    return copy


def _write(path: str, text: str) -> None:
    tmp = path + ".offhand-tmp"
    with open(tmp, "w", encoding="utf-8", newline="") as f:
        f.write(text)
    shutil.copymode(path, tmp)
    os.replace(tmp, path)


def _read(path: str) -> str:
    with open(path, encoding="utf-8", newline="") as f:
        return f.read()


def install(prefix: str) -> str:
    """Copy the helper into the Wine install (C:\\OffhandCompanion). Returns where it went."""
    source = bundled()
    if source is None:
        raise HelperProblem("This build of the Companion doesn't include the frame helper.")
    exe = installed_exe(prefix)
    os.makedirs(os.path.dirname(exe), exist_ok=True)
    tmp = exe + ".offhand-tmp"
    shutil.copyfile(source, tmp)
    os.replace(tmp, exe)          # a running copy keeps its old file; the next start uses the new one
    return "Frame helper copied to %s." % exe


def remove(prefix: str, cmdlines: Optional[List[str]] = None) -> str:
    """Take the helper out of the Wine install (and out of the startup list, where 0.6.0 put it)."""
    reg = _registry(prefix)
    text = _read(reg)
    done = []
    if in_startup(text):
        _require_stopped(cmdlines)
        backup = _backup(reg)
        _write(reg, without_startup(text))
        done.append("taken out of Wine's startup list (settings backed up to %s)" % backup)
    exe = installed_exe(prefix)
    if os.path.exists(exe):
        os.remove(exe)
        try:
            os.rmdir(os.path.dirname(exe))
        except OSError:
            pass
        done.append("its file removed")
    return "Frame helper " + (" and ".join(done) if done else "wasn't installed") + "."


def place_file(prefix: str) -> str:
    """Where the Companion tells the running helper where WoW's window goes ("x y width height", Windows
    coordinates): the helper moves and sizes it from inside Wine, since the desktop may not (see offhand-frame.c)."""
    return os.path.join(prefix, "drive_c", FOLDER, "place.txt")


def set_place(prefix: str, x: int, y: int, width: int, height: int) -> None:
    path = place_file(prefix)
    tmp = path + ".offhand-tmp"
    with open(tmp, "w", encoding="ascii") as f:
        f.write("%d %d %d %d\n" % (x, y, width, height))
    os.replace(tmp, path)


def clear_place(prefix: str) -> None:
    """The helper stops placing WoW's window (it never moves it without place.txt)."""
    try:
        os.remove(place_file(prefix))
    except FileNotFoundError:
        pass


def windows_path(prefix: str, path: str) -> Optional[str]:
    """A file inside the Wine install as Windows sees it (C:\\...), or None if it's outside drive_c."""
    drive = os.path.join(os.path.abspath(prefix), "drive_c")
    full = os.path.abspath(path if os.path.isabs(path) else os.path.join(prefix, path))
    if not full.startswith(drive + os.sep):
        return None
    return "C:\\" + full[len(drive) + 1:].replace("/", "\\")


def _yml_value(raw: str) -> str:
    v = raw.strip()
    if len(v) >= 2 and v[0] == v[-1] and v[0] in "'\"":
        v = v[1:-1].replace("''", "'") if v[0] == "'" else v[1:-1]
    return v


def lutris_game(prefix: str, home: Optional[str] = None) -> Optional[dict]:
    """The Lutris game using this Wine install: its file, and the program and arguments Lutris starts it with."""
    from .addon import _LUTRIS_GAMES     # the same files the WoW folder search reads
    import glob
    home = home or os.path.expanduser("~")
    want = os.path.realpath(prefix)
    for pattern in _LUTRIS_GAMES:
        for path in sorted(glob.glob(pattern.replace("~", home, 1))):
            try:
                with open(path, encoding="utf-8", errors="replace") as f:
                    lines = f.read().splitlines()
            except OSError:
                continue
            found = {}
            for line in lines:
                key, sep, value = line.strip().partition(":")
                if sep and key in ("prefix", "exe", "args") and key not in found:
                    found[key] = _yml_value(value)
            if found.get("prefix") and os.path.realpath(os.path.expanduser(found["prefix"])) == want:
                return {"file": path, "exe": found.get("exe", ""), "args": found.get("args", "")}
    return None


DEFAULT_LAUNCHER = "drive_c/Program Files (x86)/Battle.net/Battle.net Launcher.exe"


def lutris_steps(prefix: str, home: Optional[str] = None) -> List[str]:
    """What to type into Lutris so it starts the helper with the game (the helper then starts the game)."""
    game = lutris_game(prefix, home)
    exe = game["exe"] if game and game["exe"] else DEFAULT_LAUNCHER
    if os.path.basename(exe).lower() == EXE:            # already set up
        return ["Lutris already starts the frame helper with the game (%s)." % (game or {}).get("file", "")]
    win = windows_path(prefix, exe)
    if win is None:
        return ["Lutris starts the game from outside the Wine install (%s), so the helper can't start it." % exe]
    args = "--launch '%s'" % win
    if game and game["args"]:
        args += " " + game["args"]
    return [
        "In Lutris, with Battle.net closed: right-click the game > Configure > Game options:",
        "  Executable: " + installed_exe(prefix),
        "  Arguments:  " + args,
        "(Lutris now starts the helper, and the helper starts Battle.net, in the same Wine session.)",
        "To undo: Executable back to " + (exe if os.path.isabs(exe) else os.path.join(prefix, exe))
        + ((" and Arguments back to " + game["args"]) if game and game["args"] else ", Arguments empty") + ".",
    ]


# --- Lutris: the game started through the helper (and back) -------------------------------------------------

def _yml_quote(v: str) -> str:
    """A YAML single-quoted value: backslashes stay as they are, a quote is doubled."""
    return "'" + v.replace("'", "''") + "'"


def lutris_running(cmdlines: Optional[List[str]] = None) -> bool:
    for c in (cmdlines if cmdlines is not None else _cmdlines()):
        if any(os.path.basename(tok) == "lutris" for tok in c.split()[:4]):
            return True
    return False


def _set_game_keys(text: str, values: dict) -> str:
    """Lutris's game file with keys under its top-level "game:" section set (added if missing), all else kept."""
    lines = text.splitlines(keepends=True)
    start = next((i for i, l in enumerate(lines) if l.rstrip("\r\n") == "game:"), None)
    if start is None:
        lines.append("game:\n")
        start = len(lines) - 1
    end = start + 1
    while end < len(lines) and (lines[end].startswith((" ", "\t")) or not lines[end].strip()):
        end += 1
    body = [i for i in range(start + 1, end) if lines[i].strip()]
    indent = (lines[body[0]][:len(lines[body[0]]) - len(lines[body[0]].lstrip())]) if body else "  "
    todo = dict(values)
    for i in body:
        key = lines[i].strip().split(":", 1)[0]
        if lines[i].startswith(indent) and not lines[i][len(indent)].isspace() and key in todo:
            value = todo.pop(key)
            lines[i] = "" if value is None else "%s%s: %s\n" % (indent, key, _yml_quote(value))
    insert = ["%s%s: %s\n" % (indent, k, _yml_quote(v)) for k, v in todo.items() if v is not None]
    lines[start + 1:start + 1] = insert
    return "".join(lines)


def _launch_args(win_path: str, rest: str) -> str:
    return ("--launch '%s'" % win_path) + ((" " + rest) if rest else "")


def _original_from_launch(prefix: str, args: str) -> Optional[tuple]:
    """Lutris's own program and arguments back from the helper's (--launch 'C:\\...' rest)."""
    m = re.match(r"\s*--launch\s+'([^']*)'\s*(.*)$", args or "", re.S)
    if not m:
        return None
    win, rest = m.group(1), m.group(2).strip()
    if not re.match(r"^[A-Za-z]:\\", win):
        return None
    unix = os.path.join(prefix, "drive_c", *[p for p in win[3:].split("\\") if p])
    return unix, rest


def lutris_setup(prefix: str, home: Optional[str] = None, cmdlines: Optional[List[str]] = None) -> str:
    """Lutris starts the game through the helper (Executable and Arguments changed, the file backed up first)."""
    game = lutris_game(prefix, home)
    if game is None:
        return "No Lutris game uses this Wine install: set Lutris up by hand (offhand-companion helper status)."
    exe = game["exe"] or DEFAULT_LAUNCHER
    if os.path.basename(exe).lower() == EXE:
        return "Lutris already starts the game through the frame helper."
    win = windows_path(prefix, exe)
    if win is None:
        return "Lutris starts the game from outside the Wine install (%s), so the helper can't start it." % exe
    if lutris_running(cmdlines):
        raise HelperProblem("Quit Lutris first (it keeps its own copy of the game's settings), then try again.")
    with open(game["file"], encoding="utf-8") as f:
        text = f.read()
    backup = _backup(game["file"])
    _write(game["file"], _set_game_keys(text, {"exe": installed_exe(prefix),
                                               "args": _launch_args(win, game["args"])}))
    return ("Lutris now starts the game through the frame helper (its settings backed up to %s)." % backup)


def lutris_undo(prefix: str, home: Optional[str] = None, cmdlines: Optional[List[str]] = None) -> str:
    """Lutris starts the game the way it did before lutris_setup (read back from the helper's arguments)."""
    game = lutris_game(prefix, home)
    if game is None or os.path.basename(game["exe"]).lower() != EXE:
        return ""
    back = _original_from_launch(prefix, game["args"])
    if back is None:
        return ("Lutris's game settings don't name what the helper starts: set Executable back by hand in Lutris "
                "(Configure > Game options).")
    if lutris_running(cmdlines):
        raise HelperProblem("Quit Lutris first (it keeps its own copy of the game's settings), then try again.")
    with open(game["file"], encoding="utf-8") as f:
        text = f.read()
    _backup(game["file"])
    _write(game["file"], _set_game_keys(text, {"exe": back[0], "args": back[1] or None}))
    return "Lutris starts the game directly again (%s)." % back[0]


def status(prefix: Optional[str], cmdlines: Optional[List[str]] = None) -> dict:
    """installed (file), startup (in Wine's startup list), running, and where."""
    out = {"prefix": prefix, "bundled": bundled() is not None, "installed": False, "startup": False,
           "running": running(cmdlines)}
    if prefix:
        out["installed"] = os.path.isfile(installed_exe(prefix))
        try:
            out["startup"] = in_startup(_read(_registry(prefix)))
        except OSError:
            pass
    return out


def describe(st: dict) -> str:
    if not st["prefix"]:
        return "Frame helper: WoW's Wine install not found (choose WoW's folder first)"
    if st["running"]:
        return "Frame helper: running (WoW's title bar and border are taken off)"
    if st["installed"]:
        return "Frame helper: installed, not running now (Lutris starts it with Battle.net; see the guide)"
    return "Frame helper: not installed"
