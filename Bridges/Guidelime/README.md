# Built-in Guidelime Bridge

Built-in Offhand bridge (`Bridges/Guidelime/Bridge.lua`) for **Guidelime**. Its guide window
opens on the right edge of UIParent, which with Offhand is the right edge of the rightmost
monitor, and its waypoint arrow and movable ongoing steps window open on UIParent's top and
centre, the seam between monitors. The bridge moves them to the game monitor. It is inert (no
frame, hook or timer) unless Guidelime (folder `Guidelime`, `Guidelime-Camelot.toc`) is loaded
on the Forever client.

## What it does

- `GuidelimeWindow` (guide window, `RIGHT 0,0`), `GuidelimeArrow` (waypoint arrow, `TOP 0,-20`)
  and `GuidelimeOngoingWindow` (ongoing steps in "movable" mode, `CENTER 0,0`). Guidelime makes
  them without names and publishes these globals itself.
- Automatic popup recovery leaves the current `GuidelimeWindow` and `GuidelimeArrow`
  to the bridge. This preserves their right and top anchors on a shorter Mainhand.
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.
- Guidelime re-anchors the ongoing steps window from its saved values on every window update,
  so the bridge fits it again at once after each of those.
- Guidelime stores a window's current anchor on every left mouse-up, a plain click on a step
  included, and the arrow's on every mouse-up, in `GuidelimeDataChar`. While the bridge still
  holds the frame and the stored values are exactly the ones its offsets give (the windows
  store `math.floor` of the offsets, the arrow the offsets themselves), it writes the default
  back, so the moved spot is not kept as the player's.
- The guide window holds secure buttons: it is never moved in combat, and the next refresh out
  of combat moves it.

## What it leaves alone

- A window or arrow the player dragged, and the offsets Guidelime saved for it.
- The ongoing steps window while pinned above or below the guide window (anchored to it).
- The guides list, the editor and the message popups: unnamed, held only in the addon's
  private tables, so they still open on UIParent's centre.
- The target and item buttons (secure children of the guide window), menus
  (`Bridges/LibUIDropDownMenu`), map pins, options pages and the minimap button.
- When a click on the movable ongoing steps window is followed by a window update before the
  next refresh, the window is re-anchored at the floored offsets; when those are more than half
  a unit from the bridge's, the window is no longer the bridge's and keeps that spot, which is
  on the game monitor.

## Diagnostics

`/offhand diag` shows `GuidelimeAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/max-ri/Guidelime commit 8aeb4e59 (version 6.027,
  `Guidelime-Camelot.toc`, Interface 16001). Not run in a live client.
- Automated tests pass (tests/bridge-guidelime.lua). Live Forever QA is pending.
