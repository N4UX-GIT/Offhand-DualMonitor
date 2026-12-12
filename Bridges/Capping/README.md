# Built-in Capping Bridge

Built-in Offhand bridge (`Bridges/Capping/Bridge.lua`) for **Capping** (battleground timers).
Its timer bars stack on one anchor frame on UIParent's centre, which with Offhand is the seam
between monitors. The bridge moves that frame to the game monitor. It is inert (no frame, hook
or timer) unless Capping (folder `Capping`; options in `Capping_Options`) is loaded on the
Forever client.

## What it does

- `CappingFrame` (the bar anchor with the "Capping" mover header, `CENTER 0,0` until the
  player drags the header or types a position).
- It moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned. The bars,
  the header and the click proxies are anchored to it and follow.
- Capping puts the frame back on its stored anchor on every profile update and after every
  position change in the options (`RefixPosition`), so the bridge fits it again at once after
  each of those. The position is saved only by the header's drag or the options, never on hide
  or logout, so the fitted spot is never stored as the player's.

## What it leaves alone

- A frame the player dragged or typed a position for, and one anchored to another frame by
  name in the options.
- `CappingDebugPopup` (never shown on Forever), `CappingTooltip` and the options window
  (`Bridges/Ace3`).
- The bar tooltip picks its side against half of the whole spanned width: near the game
  monitor's right edge it still opens to the right.
- The options' Position X / Y keep showing the addon's own offsets (0, 0 while fitted); a typed
  value is measured from the centre of the whole span.

## Diagnostics

`/offhand diag` shows `CappingAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/BigWigsMods/Capping commit 15c417c (tag v12.1.22,
  Interface 16001 in `Capping.toc`). Not run in a live client.
- Automated tests pass (tests/bridge-capping.lua). Live Forever QA is pending.
