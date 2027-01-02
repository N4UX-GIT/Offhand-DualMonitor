"""Displays, rectangles and the span plan.

Linux (X11, and XWayland, where Wine draws WoW) places windows from the top-left of the whole screen, y down.
Offhand's layout file wants rectangles in WoW's pixels from the bottom-left of what WoW draws, y up, exactly as
the Windows and Mac Companions write them. The rules follow the Mac Companion's tested core.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field
from typing import ClassVar, Dict, List, Optional


def js_round(v: float) -> int:
    """Half up, as JavaScript's Math.round and the Mac core, so every Companion agrees to the pixel."""
    return math.floor(v + 0.5)


@dataclass(frozen=True)
class Rect:
    """Top-left origin, y down (X11 screen coordinates, in pixels)."""
    x: float
    y: float
    width: float
    height: float

    @property
    def right(self) -> float:
        return self.x + self.width

    @property
    def bottom(self) -> float:
        return self.y + self.height

    @property
    def area(self) -> float:
        return self.width * self.height

    def intersection(self, other: "Rect") -> Optional["Rect"]:
        x0, y0 = max(self.x, other.x), max(self.y, other.y)
        x1, y1 = min(self.right, other.right), min(self.bottom, other.bottom)
        if x1 <= x0 or y1 <= y0:
            return None
        return Rect(x0, y0, x1 - x0, y1 - y0)

    @staticmethod
    def union(rects: List["Rect"]) -> "Rect":
        if not rects:
            return Rect(0, 0, 0, 0)
        x0 = min(r.x for r in rects)
        y0 = min(r.y for r in rects)
        x1 = max(r.right for r in rects)
        y1 = max(r.bottom for r in rects)
        return Rect(x0, y0, x1 - x0, y1 - y0)

    def __str__(self) -> str:
        def f(v: float) -> str:
            return str(int(v)) if v == int(v) else "%.2f" % v
        return "%s,%s %sx%s" % (f(self.x), f(self.y), f(self.width), f(self.height))


@dataclass(frozen=True)
class PixelRect:
    """WoW's pixels from the bottom-left of what it draws, y up (the layout file's rectangles)."""
    x: int
    y: int
    width: int
    height: int

    def lua(self) -> str:
        return "{ x = %d, y = %d, width = %d, height = %d }" % (self.x, self.y, self.width, self.height)


@dataclass(frozen=True)
class Display:
    """One monitor as X11 (RandR) reports it."""
    number: int              # 1-based, in RandR's order
    output: str              # "DP-1", "HDMI-A-1"...
    frame: Rect              # pixels, screen coordinates
    name: str = ""           # the monitor's model, when known
    primary: bool = False

    @property
    def is_portrait(self) -> bool:
        return self.frame.height > self.frame.width

    @property
    def device(self) -> str:
        """The name the layout file gives this display (the Windows Companion uses \\\\.\\DISPLAYn)."""
        return "LinuxDisplay-" + self.output

    @property
    def summary(self) -> str:
        s = "%d: %s  %d x %d pixels" % (self.number, self.name or self.output, self.frame.width, self.frame.height)
        if self.name:
            s += " (%s)" % self.output
        if self.is_portrait:
            s += ", portrait"
        if self.primary:
            s += ", primary"
        return s


class PlanError(Exception):
    MESSAGES: ClassVar[Dict[str, str]] = {
        "noMainhand": "Pick the display WoW plays on (Mainhand).",
        "noWorkspace": "Pick the display for the workspace (Offhand).",
        "sameDisplay": "Mainhand and the workspace must be two different displays.",
        "underTitleBar": "A display is entirely under the window's title bar.",
        "offWindow": "WoW's window doesn't reach both displays.",
    }

    def __init__(self, code: str):
        self.code = code
        super().__init__(self.MESSAGES.get(code, code))


@dataclass
class SpanPlan:
    mainhand: Display
    workspace: Display
    frame: Rect                  # WoW's whole window (screen coordinates)
    content: Rect                # what WoW draws in: the window less any title bar
    title_bar: float
    physical_width: int
    physical_height: int
    game: PixelRect
    workspace_rect: PixelRect
    notes: List[str] = field(default_factory=list)
    mode: str = "DUAL_DISPLAY"          # or SPLIT_ULTRAWIDE: one wide display, halved
    game_on_left: bool = False          # (split only)

    schema: int = 1
    regions: dict = field(default_factory=dict)
    primary_region: str = ""
    profile_id: str = ""
    profile_name: str = ""
    controller_aim: Optional[bool] = None  # absent when the addon should not offer alignment

    @property
    def split(self) -> bool:
        return self.mode == "SPLIT_ULTRAWIDE"

    @property
    def displays(self) -> List[Display]:
        if self.regions:
            return list(dict.fromkeys([self.mainhand] + [d for d, _ in self.regions.values()]))
        return [self.mainhand] if self.split else [self.mainhand, self.workspace]


def pixel_rect(r: Rect, content: Rect, scale: float = 1.0) -> PixelRect:
    """A rectangle of the content in WoW's pixels from its bottom-left; edges rounded so neighbours meet."""
    x0 = js_round((r.x - content.x) * scale)
    x1 = js_round((r.right - content.x) * scale)
    y0 = js_round((content.bottom - r.bottom) * scale)
    y1 = js_round((content.bottom - r.y) * scale)
    return PixelRect(x0, y0, x1 - x0, y1 - y0)


def plan(displays: List[Display], mainhand: str, workspace: str, title_bar: float = 0,
         frame: Optional[Rect] = None, scale: float = 1.0) -> SpanPlan:
    """The span over two displays (by output name).

    title_bar: pixels a title bar takes off the top of the window (0 when borderless).
    frame: where WoW's window really is, if the window manager put it somewhere else than asked;
    else both displays together.
    """
    main = next((d for d in displays if d.output == mainhand), None)
    if main is None:
        raise PlanError("noMainhand")
    work = next((d for d in displays if d.output == workspace), None)
    if work is None:
        raise PlanError("noWorkspace")
    if main.output == work.output:
        raise PlanError("sameDisplay")
    if main.frame.intersection(work.frame):
        raise PlanError("Mainhand and workspace overlap on the desktop. Select separate extended displays or use a single-display split.")
    window = frame or Rect.union([main.frame, work.frame])
    bar = max(0.0, float(title_bar))
    content = Rect(window.x, window.y + bar, window.width, window.height - bar)
    game = main.frame.intersection(content) if content.height > 0 else None
    ws = work.frame.intersection(content) if content.height > 0 else None
    if game is None or ws is None:
        raise PlanError("offWindow" if frame is not None else "underTitleBar")
    p = SpanPlan(
        mainhand=main, workspace=work, frame=window, content=content, title_bar=bar,
        physical_width=js_round(content.width * scale), physical_height=js_round(content.height * scale),
        game=pixel_rect(game, content, scale), workspace_rect=pixel_rect(ws, content, scale))
    covered = Rect.union([main.frame, work.frame])
    if covered.area > main.frame.area + work.frame.area:
        p.notes.append("The two displays don't line up edge to edge: parts of WoW's window fall between them.")
    return p


def aim_bounds(p: SpanPlan) -> Rect:
    """Match ForeverControllerAim.TryBounds in the Windows Companion."""
    if p.split or p.regions:
        raise PlanError("Align Gamepad Aim needs two full displays.")
    game, workspace = p.mainhand.frame, p.workspace.frame
    visible = Rect.union([game, workspace])
    side = max(game.x - visible.x, visible.right - game.right)
    # Forever targets halfway across and two fifths down the drawable area.
    delta = 5 * (visible.y - game.y) + 2 * (visible.height - game.height)
    above = (delta + 1) // 3 if delta > 0 else 0
    below = (-delta + 1) // 2 if delta < 0 else 0
    result = Rect(game.x - side, visible.y - above, game.width + 2 * side, visible.height + above + below)
    if max(result.width, result.height) > 16384 or result.area > 4 * (game.area + workspace.area):
        raise PlanError("Gamepad alignment exceeds the window size limit. Adjust the displays or turn alignment off.")
    return result


def split_halves(frame: Rect, game_on_left: bool = False) -> (Rect, Rect):
    """One wide display halved as the Windows Companion does: the workspace gets width // 2, the game the rest,
    the game on the right unless asked for the left. Returns (game, workspace)."""
    ws_w = int(frame.width) // 2
    game_w = int(frame.width) - ws_w
    if game_on_left:
        game = Rect(frame.x, frame.y, game_w, frame.height)
        return game, Rect(game.right, frame.y, ws_w, frame.height)
    ws = Rect(frame.x, frame.y, ws_w, frame.height)
    return Rect(ws.right, frame.y, game_w, frame.height), ws


def partial_rects(frame: Rect, width: int, workspace: int, edge_right: bool, game_on_left: bool):
    """The Windows Companion's custom one-display layout: WoW's window covers `width` of the display, at its left or
    right edge; inside it Offhand's workspace takes `workspace` and the game the rest. Returns (window, game, ws)."""
    window = Rect(frame.x + (frame.width - width if edge_right else 0), frame.y, width, frame.height)
    game = Rect(window.x + (0 if game_on_left else workspace), window.y, width - workspace, window.height)
    ws = Rect(window.x + (width - workspace if game_on_left else 0), window.y, workspace, window.height)
    return window, game, ws


def partial_problem(display: Rect, width: int, workspace: int) -> Optional[str]:
    """The Windows Companion's limits for this layout, or None when it fits."""
    if display.height < 600 or width < 1440 or width > display.width or workspace < 480 or workspace >= width \
            or width - workspace < 960:
        return ("A custom layout needs a window at least 1440 pixels wide (and no wider than the display, %d), a "
                "workspace of at least 480 and a game of at least 960, on a display at least 600 high."
                % display.width)
    return None


def plan_partial(displays: List[Display], output: str, width: int, workspace: int, edge_right: bool = False,
                 game_on_left: bool = False, frame: Optional[Rect] = None, scale: float = 1.0) -> SpanPlan:
    """WoW over part of one wide display: a game and a workspace of the sizes chosen (SPLIT_ULTRAWIDE, as the
    Windows Companion writes its custom one-display layout)."""
    d = next((x for x in displays if x.output == output), None)
    if d is None:
        raise PlanError("noMainhand")
    problem = partial_problem(d.frame, int(width), int(workspace))
    if problem:
        raise PlanError(problem)
    target, game_rect, ws_rect = partial_rects(d.frame, int(width), int(workspace), edge_right, game_on_left)
    window = frame or target
    content = window
    game = game_rect.intersection(content)
    ws = ws_rect.intersection(content)
    if game is None or ws is None:
        raise PlanError("offWindow")
    return SpanPlan(
        mainhand=d, workspace=d, frame=window, content=content, title_bar=0,
        physical_width=js_round(content.width * scale), physical_height=js_round(content.height * scale),
        game=pixel_rect(game, content, scale), workspace_rect=pixel_rect(ws, content, scale),
        mode="SPLIT_ULTRAWIDE", game_on_left=game_on_left)


def plan_split(displays: List[Display], output: str, game_on_left: bool = False, title_bar: float = 0,
               frame: Optional[Rect] = None, scale: float = 1.0) -> SpanPlan:
    """WoW over one super-ultrawide, half for the game and half for Offhand's workspace (SPLIT_ULTRAWIDE)."""
    d = next((x for x in displays if x.output == output), None)
    if d is None:
        raise PlanError("noMainhand")
    window = frame or d.frame
    bar = max(0.0, float(title_bar))
    content = Rect(window.x, window.y + bar, window.width, window.height - bar)
    game_half, ws_half = split_halves(d.frame, game_on_left)
    game = game_half.intersection(content) if content.height > 0 else None
    ws = ws_half.intersection(content) if content.height > 0 else None
    if game is None or ws is None:
        raise PlanError("offWindow" if frame is not None else "underTitleBar")
    p = SpanPlan(
        mainhand=d, workspace=d, frame=window, content=content, title_bar=bar,
        physical_width=js_round(content.width * scale), physical_height=js_round(content.height * scale),
        game=pixel_rect(game, content, scale), workspace_rect=pixel_rect(ws, content, scale),
        mode="SPLIT_ULTRAWIDE", game_on_left=game_on_left)
    if d.frame.width < 2 * d.frame.height:
        p.notes.append("This display isn't very wide (%d x %d): each half will be narrow."
                       % (d.frame.width, d.frame.height))
    return p
