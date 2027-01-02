# Built-in GearScore Forever Bridge

Built-in Offhand bridge (`Bridges/GearscoreForever/Bridge.lua`) for **GearScore Forever**. Its
options window, inspected talents window and bug report card open on UIParent's top centre or
centre, which with Offhand is the seam between monitors. The bridge moves them to the game
monitor. It is inert (no frame, hook or timer) unless GearScore Forever (folder
`Gearscore_Forever`) is loaded on the Forever client.

## What it does

- `GearscoreForeverOptions` (the options window, `TOP 0,-130` at scale 1, kept in the
  window's `home`; the addon rescales it with the window, `0,-162.5` at its 0.8),
  `GearscoreForeverTalents` (the inspected talents, `TOP 0,-104`) and `GearscoreForeverBug`
  (the bug report card of the default theme, `CENTER 0,120`).
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.
- The addon puts the options window back on its `home` after each open and close animation,
  on hide and when a drag starts, and the talents window back on its default when it leaves
  the inspect window, so the bridge fits them again at once after each of those.

## What it leaves alone

- A dragged options window (the drag replaces `home` with `TOPLEFT` on `BOTTOMLEFT`) or
  talents window. No position is saved across sessions.
- The talents window docked beside the inspect window: it is anchored to `InspectFrame`.
- The dropdown click catcher (fills UIParent on purpose) and the dropdown menus, the confirm
  card (a child of the options window), the StaticPopups of the "forever" theme, the minimap
  button and the talents tab on the inspect window.

## Known limits

- The options window's open (0.18 s) and close (0.12 s) animations re-anchor it on every
  frame from `home`, which the bridge does not change: it fades in on the seam and moves to the
  game monitor when the animation ends, and moves back to the seam to fade out.
- The first time the options window is opened in a session it is created then, and stays on
  the seam until the next refresh (up to half a second).
- `S.FitScreen` sizes the options window from `UIParent:GetHeight()`; on a vertical span it may
  be taller than the game monitor.

## Diagnostics

`/offhand diag` shows `GearscoreForeverAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against GearScore Forever 1.6.6 (toc `## Version: 1.6.6`,
  github.com/EfkaBz/GearScore-Forever commit c60a358, 2026-12-31). Not run in a live client.
- Automated tests pass (tests/bridge-gearscoreforever.lua). Live Forever QA is pending.
