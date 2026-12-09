# Built-in PallyPower Bridge

Built-in Offhand bridge (`Bridges/PallyPower/Bridge.lua`) for **PallyPower Forever**. Its buff
buttons and its blessing assignment window open on UIParent's centre, which with Offhand is the
seam between monitors. The bridge moves them to the game monitor. It is inert (no frame, hook
or timer) unless PallyPower (folder `PallyPower`, `PallyPower_Camelot.toc`) is loaded on the
Forever client.

## What it does

- `PallyPowerFrame` (the header every buff button hangs off, `CENTER 0,0` until the player
  drags it) and `PallyPowerBlessingsFrame` (the assignment window, `CENTER 0,0` on every open).
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.
- PallyPower re-anchors the assignment window on every open and on a right-click of its resize
  grip, so the bridge fits it again at once after each of those.
- Locking the buttons (left-click on the anchor button) makes PallyPower store the header's
  current offsets as its saved position. While the bridge still holds the header and the stored
  offsets are exactly the ones it gave, it writes the default `0,0` back, so the moved spot is
  not kept as the player's.
- The header holds secure buttons: it is never moved in combat, and the next refresh out of
  combat moves it.

## What it leaves alone

- A header the player dragged, and the offsets a lock stores for it.
- The assignment window after a drag or a resize with the grip.
- The class, player, aura, seal and auto buttons, aura containers and timers (children of the
  header); the options window (`Bridges/Ace3`) and drop-downs (`Bridges/LibUIDropDownMenu`).

## Diagnostics

`/offhand diag` shows `PallyPowerAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/AznamirWoW/PallyPower commit 7a79a5c (toc version
  `@project-version@`, FOREVER_PORT.md v10.10.26-forever; `PallyPower_Camelot.toc` loads
  `PallyPower_Vanilla.xml`). Not run in a live client.
- Automated tests pass (tests/bridge-pallypower.lua). Live Forever QA is pending.
