# Built-in HandyNotes Bridge

Built-in Offhand bridge (`Bridges/HandyNotes/Bridge.lua`) for **HandyNotes**.
HandyNotes opens its note window at the bottom middle of UIParent, which with
Offhand is the seam between monitors. The bridge moves it to the bottom middle
of the game rectangle. It is inert (no frame, hook or timer) unless HandyNotes
is loaded on the Forever client.

## What it does

- **Note window:** `HNEditFrame` ("Add Handy Note" / "Edit Handy Note"),
  default `BOTTOM -> UIParent BOTTOM 0,90`, moves to the same spot of the game
  rectangle while it is still at that default (or where the bridge last put
  it). HandyNotes puts the window under the world map while the map is open;
  the offset follows the map's scale. When not spanned it goes back.

## What it leaves alone

- The note window once the player dragged it by its title.
- World map pins (a data provider on the map canvas) and minimap pins
  (children of the Minimap), and a pin the player ctrl-shift-drags (held on
  UIParent at the cursor only during the drag).
- The options: AceConfigDialog (`/handynotes`, Blizzard options category).

## Diagnostics

`/offhand diag` shows `HandyNotesAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against HandyNotes commit 438a547 (github.com/Nevcairiel/HandyNotes,
  interfaces include 16001): `HandyNotes_EditFrame.lua`, `HandyNotes.lua`,
  `HandyNotes_HandyNotes.lua`.
- Automated tests pass (tests/bridge-handynotes.lua). Live Forever QA is pending.
