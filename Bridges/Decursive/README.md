# Built-in Decursive Bridge

Built-in Offhand bridge (`Bridges/Decursive/Bridge.lua`) that keeps Decursive's live-list bar,
micro-unit frames and list windows on Offhand's game monitor. With Offhand, UIParent spans every
monitor: Decursive's first-run spots, worked out from the whole UIParent and saved in its profile, land
on the far monitor, and its centred windows open on the seam. The bridge is inert (no frame, hook,
timer or global) unless Decursive is loaded on the Forever client.

## What it does

- **First-run spots:** `D:PlaceLL` saves the bar `DecursiveMainBar` with its left edge at half the
  screen width; `MicroUnitF:Place` saves `DcrMUFsContainer` at three quarters of it. While a saved spot
  is exactly that first-run spot of the spanned screen, the bridge saves the default within a single Mainhand display. Only the live
  anchor includes the offset to Mainhand. Restore and reload can reuse the saved position.
  Both first-run frames wait for combat to end before moving.
- **List windows:** `DecursivePriorityListFrame` `CENTER -85,0`, `DecursiveSkipListFrame` `CENTER 85,0`,
  `DecursivePopulateListFrame` `CENTER 0,305` (`Dcr_lists.xml`), memorial window `CENTER` (`Dcr_opt.lua`).
- **`/dcrreset` spots:** the bar, the micro-unit frames (out of combat only) and the list windows at
  `CENTER 0,0` (`Decursive.lua` ResetWindow). Moved frames follow the game rectangle; unspanned, back.

## What it leaves alone

- Dragged frames and saved spots other than the first-run spot (also a repaired one after a move).
- The on-screen checks in `PlaceLL` and `MicroUnitF:Place`, which use the whole spanned screen.
- `DecursiveAnchor` (hangs off `UIErrorsFrame`), the help tooltip (LibQTip, at UIParent's
  bottom-right), the options (AceConfigDialog), LibDBIcon and StaticPopups.

## Diagnostics

`/offhand diag` shows `DecursiveAnchors=<moved>/<total> DecursiveResets=<moved>/<total> DecursiveRepairs=<n>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Decursive 2.9.0-RC5, github.com/2072/Decursive commit 4a5201e.
- Automated tests pass (tests/bridge-decursive.lua). Live Forever QA is pending.
