"""The displays, as X11 (RandR) reports them.

Wine and Proton draw WoW as an X11 window, on X11 desktops and (through XWayland) on Wayland ones, so the
X11 view of the displays is the one WoW's window lives in. xrandr gives it on both.
"""
from __future__ import annotations

import re
import subprocess
from typing import List

from .geometry import Display, Rect

# "DP-1 connected primary 2560x1440+1080+0 (normal left inverted right x axis y axis) 597mm x 336mm"
_OUTPUT = re.compile(r"^(?P<name>\S+) connected(?P<primary> primary)?\s+"
                     r"(?P<w>\d+)x(?P<h>\d+)\+(?P<x>-?\d+)\+(?P<y>-?\d+)")
# xrandr --listmonitors: " 0: +*DP-1 2560/597x1440/336+1080+0  DP-1"
_MONITOR = re.compile(r"^\s*\d+:\s+\+?(?P<primary>\*)?(?P<name>\S+)\s+"
                      r"(?P<w>\d+)/\d+x(?P<h>\d+)/\d+\+(?P<x>-?\d+)\+(?P<y>-?\d+)")


def parse_query(text: str) -> List[Display]:
    """`xrandr --query`: each connected, active output."""
    out = []
    for line in text.splitlines():
        m = _OUTPUT.match(line)
        if not m:
            continue
        out.append(Display(
            number=len(out) + 1, output=m.group("name"),
            frame=Rect(int(m.group("x")), int(m.group("y")), int(m.group("w")), int(m.group("h"))),
            primary=bool(m.group("primary"))))
    return out


def parse_monitors(text: str) -> List[Display]:
    """`xrandr --listmonitors`: also covers monitors defined with --setmonitor (and XWayland's outputs)."""
    out = []
    for line in text.splitlines():
        m = _MONITOR.match(line)
        if not m:
            continue
        out.append(Display(
            number=len(out) + 1, output=m.group("name"),
            frame=Rect(int(m.group("x")), int(m.group("y")), int(m.group("w")), int(m.group("h"))),
            primary=bool(m.group("primary"))))
    return out


def _run(args: List[str]) -> str:
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def model_names() -> dict:
    """Each output's monitor model, from its EDID (xrandr --verbose), when it gives one."""
    names = {}
    current = None
    hexdump = []
    collecting = False
    for line in _run(["xrandr", "--verbose"]).splitlines():
        if line and not line[0].isspace():
            if current and hexdump:
                names[current] = _edid_name("".join(hexdump))
            current = line.split()[0] if " connected" in line else None
            hexdump, collecting = [], False
        elif "EDID:" in line:
            collecting = True
        elif collecting:
            chunk = line.strip()
            if re.fullmatch(r"[0-9a-fA-F]{32}", chunk):
                hexdump.append(chunk)
            else:
                collecting = False
    if current and hexdump:
        names[current] = _edid_name("".join(hexdump))
    return {k: v for k, v in names.items() if v}


def _edid_name(hexstr: str) -> str:
    """The monitor name descriptor (0xFC) of an EDID block."""
    try:
        data = bytes.fromhex(hexstr)
    except ValueError:
        return ""
    for start in (54, 72, 90, 108):
        block = data[start:start + 18]
        if len(block) == 18 and block[0:3] == b"\x00\x00\x00" and block[3] == 0xFC:
            return block[5:18].split(b"\n")[0].decode("ascii", "replace").strip()
    return ""


def current(names: bool = True) -> List[Display]:
    """The displays now: --listmonitors first (it includes virtual monitors), else --query.

    names: also read each monitor's model from its EDID (xrandr --verbose, the slow part). The watcher's frequent
    checks only need the arrangement, so they leave it out."""
    displays = parse_monitors(_run(["xrandr", "--listmonitors"])) or parse_query(_run(["xrandr", "--query"]))
    names = model_names() if names else {}
    if names:
        displays = [Display(d.number, d.output, d.frame, names.get(d.output, ""), d.primary) for d in displays]
    return displays


def signature(displays: List[Display]) -> str:
    """A short text that changes when displays are added, removed or rearranged."""
    return ";".join("%s=%s" % (d.output, d.frame) for d in displays)
