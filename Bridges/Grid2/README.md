# Built-in Grid2 Bridge

Built-in Offhand bridge (`Bridges/Grid2/Bridge.lua`) for **Grid2**. On a fresh install Grid2 puts
its raid frame container `Grid2LayoutFrame` with its top-left corner 500 root units right of and
200 below the top-left corner of UIParent. With Offhand, UIParent spans every monitor, so with a
monitor left of Mainhand the raid frames open on that monitor. The bridge moves the container to
the same spot of the game monitor. It is inert (no frame, hook, timer or global) unless Grid2
(folder `Grid2`) is loaded on the Forever client.

## What it does

- `Grid2LayoutFrame`, while it is at Grid2's fresh-install spot: `TOPLEFT` of UIParent at
  `PosX / s`, `PosY / s` with the defaults `PosX = 500`, `PosY = -200` and `s` the frame's
  effective scale (`GridLayout.lua` `defaultDB`, `GetFramePosition`, `RestorePosition`). It moves to
  the same spot of the game rectangle, and goes back when Offhand is not spanned.
- Grid2 re-anchors the container on every layout load (`PlaceHeaders` calls `RestorePosition`, for
  example when the group type changes). The container holds secure group headers, so the shared
  fitter gets no `OnShow` or `SetPoint` hook on it; a post-hook on `Grid2Layout:RestorePosition`
  fits it right after Grid2's own re-anchor instead.
- Grid2 saves the position without a drag too: the position sliders and the Layout Anchor choice
  (`Options/modules/themes/GridGeneral.lua`) and Reset Position (`GridLayout.lua` `ResetPosition`)
  call `SavePosition`, which measures the frame where it stands. A post-hook on
  `Grid2Layout:SavePosition` (the helper's `saved` option, `fitter:KeepSaved`) checks that the
  container still has the anchor the bridge gave it and that the values Grid2 just stored are
  `SavePosition`'s own formula applied to the container as it stands (for whichever anchor Grid2
  saved under, and also when the screen clamp pushed a wide container off its anchor). Then it
  writes the fresh-install spot in that anchor's units: what Grid2 would have stored without
  Offhand. A moved spot is never kept as the player's own.
- Nothing is moved in combat: in combat the spot's `get` hands the fitter no container (as the
  VuhDo and Decursive bridges do for frames with secure buttons), and Grid2's own
  `RestorePosition` returns in combat. The one exception is the save post-hook: it only rewrites
  `PosX` and `PosY` and touches no frame, so it also runs in combat (the position sliders and the
  Layout Anchor choice work in combat, and a save there would otherwise keep the moved spot).

## What it leaves alone

- A container the player dragged, placed with the sliders, re-anchored to another point or reset:
  its saved spot is no longer the fresh-install one. Reset Position (`GridLayout.lua`
  `ResetPosition`) saves the middle of the whole span, which is the seam; the bridge does not hook
  it, because a fix would have to write Grid2's saved position on its own.
- A layout with detached headers (`headerPosKey` on the container): its spot is kept per layout in
  `profile.Positions`, and the detached headers are first placed beside the container and then
  saved there (`SaveHeaderPositionForFirstTime`). The bridge does not fit the container then, so
  no header position is saved off a moved container.
- The detached headers and their snapping, the header backgrounds (children of the container).
- The options window and the first-run profile dialog (AceGUI `Frame`, `Bridges/Ace3`), Grid2's
  StaticPopups, the Grid2LDB layouts menu, the hidden scan tooltip.
- The position sliders show `PosX`/`PosY` in physical pixels of the whole window with a soft range
  of -2048 to 2048: not a position, not changed.

## Diagnostics

`/offhand diag` shows `Grid2Anchors=<moved>/<total> Grid2Saves=<count>`: whether the container is
held moved, and how many times a save of the moved spot was put back.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/michaelnpsp/Grid2 commit 6d57b60, tag 4.1.17 (`Grid2.toc` with
  `## Interface-Forever: 16001`), from source; not run in a live client.
- Not verified in a client: that `GetPoint(1)` reports `TOPLEFT`, `UIParent`, `TOPLEFT` after
  Grid2's three-argument `SetPoint(a, x, y)`.
- Automated tests pass (tests/bridge-grid2.lua). Live Forever QA is pending.
