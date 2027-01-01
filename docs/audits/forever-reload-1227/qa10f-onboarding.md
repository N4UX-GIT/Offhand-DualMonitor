# QA10f onboarding, map sizing and workspace recovery

30 December 2026 · Windows · Forever 1.60.1.71619 · Offhand 2.1.5-beta.56 forever-qa10f · Companion 2.1.9-beta.10

The consolidated branch includes the visual onboarding changes through `6cf5a6cf`. The QA10f addon ZIP has SHA-256 `9a28364e8bdf63bfc50cd299059499dcfa0e8114d920c006791db81a7a0bcc7e`. Its 305 entries match the previous loop2 payload after normalizing line endings and the candidate label. The private Companion binary is identical to loop2. The earlier receipts are archived for [backpack](forever-backpack-release-visual-qa10e-loop2.json) and [workspace](forever-workspace-restart-visual-qa10e-loop2.json).

## Live on Forever

Used two 2560 × 1440 displays, keyboard Modern, Align Gamepad Aim off and a stationary character. A third portrait display stayed outside the span. A temporary addon recorded frame bounds and invoked the live handlers. The [measurements](qa10f-workspace.csv) include selected events, with rectangles in client pixels from the lower left. The observer checked all 230 samples in 13 sessions for current-session BugGrabber errors, blocked or forbidden actions, resilience issues and Baganator or Chattynator bridge errors. All counters were clear. A session ends at reload or exit. Measurements during shutdown can differ from visible positions.

| Sessions | Observation |
| --- | --- |
| 1–4 | Isolated Offhand setup with no map provider. Acknowledged the backup step, chose Companion and spanned. The provisional guide was on the right. After reload it was on left Mainhand. Checked clarity and the confirmation square, confirmed the display, deferred HUD creation and opened the map on the right. The dismissed reminder stayed dismissed through reload. |
| 2–4 | Diagnostics reported Blizzard Auto-Fit 204%, canvas zoom 0.70 and a 2531 × 1306 window. The map-specific setter at 100% produced 1242 × 641. Closing, reopening and reloading preserved it. Switching to Auto-Fit and back reproduced both sizes. The title-bar drags did not transfer the window. |
| 5–7 | Returned to the normal 22 selections plus the observer, right Mainhand. OpenMap 0.8.19.2 showed the current zone on login. Closed Baganator 879 and disabled it. Opened the Blizzard combined bag with B, then enabled Baganator while it was open. The replacement returned on the workspace before bag input. |
| 7–8 | Enabled keep-open. B left the bag visible. The close button closed it and both bags stayed closed across reload. B reopened the original rectangle. Restored keep-open and temporarily placed Character above the map. |
| 8–11 | An ordinary reload preserved all five panes. At 23:14:28 a second reload interrupted pending restoration while the map, bag and Character were still closed. Positions matched again at 23:14:38 and 23:14:48. |
| 12–13 | Exited Forever, relaunched via Battle.net and applied the span at selection. The five rectangles matched before panel input at 23:16:22 and 23:16:32. Character was above the map. Diagnostics showed OpenMap Auto-Fit 145%, zone placement and zoom 0.68. Closed Character with C. It remained closed after reload. Finder and Collections stayed closed. |

| Window | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| Map | 15.75 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 1328.72 | 43.74 | 627.03 | 1331.97 |
| Baganator | 1963.71 | 687.94 | 572.25 | 735.00 |
| Chattynator 251 | 1963.71 | 40.69 | 579.23 | 581.91 |
| Character | 118.13 | 651.00 | 828.19 | 635.25 |

Closed the client, removed the observer and restored all 413 backed-up files including the original addon selections, display preferences, generated state, profiles and layouts. All 302 static installed files matched the new ZIP. Reopened the original Store Companion and verified both preference files. The private executable was used only for the test. An initial launch resolved to a different local Companion, which was closed before spanning.

## Windowed Blizzard map report

The Beta 55 report identifies Offhand as map owner, a remembered manual span and a general workspace multiplier of 1. The map preference is missing from that report. In both Beta 55 and QA10f, an unset workspace map size fits the destination. A multiplier of 1 leaves that fit unchanged. A numeric map preference persists separately, subject to the available area. The [Lua regression](../../../tests/forever-map-escape.lua) supplies the reported 4486 × 1182 UI canvas with two equal halves and checks both destination choices. It exercises sizing after destination selection. The physical title-bar gesture, the reporter's saved preferences and the OpenMap CPU and memory report remain unverified.

Open the windowed map on the workspace, then choose **Map & windows → Map size & navigation → 100%** or a smaller percentage. Reopen and reload. If it grows again, capture the map-specific setting and the in-game diagnostic output while the map is visible. Avoid resetting the manual layout.

## Linux portrait and stacked displays

Replayed the standard dual-display planner from Linux Companion 0.8.10 checkout `ad12a2f`. The reporter's installed version is unknown. In `offhand_companion/geometry.py`, layout coordinates count up from the client bottom while X11 window coordinates count down from the desktop top. The 4880 × 2560 span contains a 1440 × 2560 workspace and a 3440 × 1440 game at (1440,1120). The game reaches the top of this rectangle. The remaining 3440 × 1120 lies below it. The later write at (0,1328) records a desktop window origin, without the three output rectangles or an updated game rectangle. It cannot establish overlap with the upper display.

These synthetic cases use the same outer window and different output positions. The first matches the reported game rectangle. The other two give examples of actual upper-display overlap and **different** game rectangles. No Linux desktop was used. Nine isolated geometry and topology tests passed on Windows. The full Linux core suite imports POSIX `fcntl` and requires a suitable host.

Run from the Linux Companion checkout.

```python
from offhand_companion.geometry import Display, PixelRect, Rect, plan

def compare(game_top, upper_height, actual=None):
    tv = Display(1, "portrait", Rect(0, 1328, 1440, 2560))
    game = Display(2, "lower", Rect(1440, game_top, 3440, 1440))
    upper = Display(3, "upper", Rect(1440, game_top-upper_height, 3440, upper_height))
    p = plan([tv, game, upper], "lower", "portrait", frame=actual)
    assert p.frame == Rect(0, 1328, 4880, 2560)
    assert p.workspace_rect == PixelRect(0, 0, 1440, 2560)
    return p.game, p.frame.intersection(upper.frame)

assert compare(1328, 1328) == (PixelRect(1440,1120,3440,1440), None)
assert compare(2448, 1440) == (PixelRect(1440,0,3440,1440), Rect(1440,1328,3440,1120))
assert compare(1440, 1440, Rect(0,1328,4880,2560)) == (
    PixelRect(1440,1008,3440,1440), Rect(1440,1328,3440,112))
```

For the failing span, collect **Copy Display Diagnostics** and the in-game `/offhand diag` after `/reload` before moving or rewriting the window. Compare selected outputs, desktop coordinates, actual window, scaling and the loaded game rectangle. If the positions are absent, include `xrandr --listmonitors`. Trim personal paths before sharing.

## Boundaries

The standalone archive matched all 305 expected files at `6cf5a6cf`. The paired archive checks passed for all four hashes, the addon and Companion copies, documentation and inventories. The installed check passed with both fresh live receipts, 145 provider sources and no pending provider reviews. The Lua suites (315), Python tests (112, including 18 compatibility checks), bridge audit and ten reviewed OpenMap replays passed.

This run covered primary Chattynator, not detached Prat panes. The [earlier run](visual-qa10e-loop2.md) documents separate Prat, automatic span and pre-reload side-switch checks. Physical controller input, combat, merchant, bank and item interactions, reporter acceptance and public promotion remain open.
