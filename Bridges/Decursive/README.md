# Built-in Decursive Bridge

Built-in Offhand bridge (`Bridges/Decursive/Bridge.lua`) that keeps Decursive's live-list bar,
micro-unit frames and list windows on Offhand's game monitor. With Offhand, UIParent spans every
monitor: Decursive's first-run spots, worked out from the whole UIParent and saved in its profile, land
on the far monitor, and its centred windows open on the seam. The bridge is inert (no frame, hook,
timer or global) unless Decursive is loaded on the Forever client.

## What it does

- **First-run spots:** `D:PlaceLL` saves the bar `DecursiveMainBar` with its left edge at half the
  screen width; `MicroUnitF:Place` saves `DcrMUFsContainer` at three quarters of it. Decursive anchors
  both frames from these saved values and saves them again from the frame (`D:SaveLLPos` on every
  mouse-up on the bar and on a scale change, `MicroUnitF:SavePos` after a drag and on two layout
  options), so the bridge rewrites the saved values rather than moving the frames. While a saved spot
  is exactly that first-run spot of the spanned screen, the bridge rewrites it as the same spot of the
  game rectangle and records the write in Offhand's profile (setting `decursiveFirstRunWrites`, so it
  survives a reload). While the saved spot still equals that write, every refresh keeps it the
  first-run spot of the current geometry: the game rectangle's while spanned (a moved game is
  followed), the whole screen's while not (Decursive's own spot, so ending the span, also with a
  smaller UIParent, leaves the frame on screen). After a write Decursive places the frame again,
  unless `/dcrreset` has centred it. Never in combat.
- **List windows:** `DecursivePriorityListFrame` `CENTER -85,0`, `DecursiveSkipListFrame` `CENTER 85,0`,
  `DecursivePopulateListFrame` `CENTER 0,305` (`Dcr_lists.xml`), memorial window `CENTER` (`Dcr_opt.lua`).
- **`/dcrreset` spots:** the bar, the micro-unit frames (out of combat only) and the list windows at
  `CENTER 0,0` (`Decursive.lua` ResetWindow). Moved frames follow the game rectangle; unspanned, back.

## What it leaves alone

- Dragged frames, and saved spots that are neither the spanned screen's first-run spot nor the
  bridge's last write (a drag after spanning is kept through the end of the span and a respan).
- The on-screen checks in `PlaceLL` and `MicroUnitF:Place`, which use the whole spanned screen.
- `DecursiveAnchor` (hangs off `UIErrorsFrame`), the help tooltip (LibQTip, at UIParent's
  bottom-right), the options (AceConfigDialog), LibDBIcon and StaticPopups.

## Diagnostics

`/offhand diag` shows `DecursiveAnchors=<moved>/<total> DecursiveResets=<moved>/<total> DecursiveRepairs=<n>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Decursive 2.9.0-RC5, github.com/2072/Decursive commit 4a5201e.
- Automated tests pass (tests/bridge-decursive.lua). Live Forever QA is pending.
