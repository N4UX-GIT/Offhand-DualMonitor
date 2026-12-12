# Built-in OpenXP Bridge

Built-in Offhand bridge (`Bridges/OpenXP/Bridge.lua`) for **OpenXP**. Its guide card opens on
UIParent's right edge, which with Offhand is the right edge of the rightmost monitor, and its
arrow, flight bar and windows open on UIParent's centre or top, the seam between monitors. The
bridge moves them to the game monitor. It is inert (no frame, hook or timer) unless OpenXP
(folder `OpenXP`) is loaded on the Forever client. The other folders of the package
(`OpenXP_Nav` and the language folders) create no frames and need nothing.

## What it does

- `OpenXPCard` (guide card, `RIGHT -40,120`), `OpenXPArrow` (`CENTER 0,220`), `OpenXPFlightBar`
  (`TOP 0,-120` while docked and the card is hidden), `OpenXPItemButton` and `OpenXPTargets`
  (`CENTER -200,0` and `CENTER -200,-60` when the card has no rectangle), the windows
  `OpenXPSettings`, `OpenXPGuides`, `OpenXPWelcome`, `OpenXPFeedback` and `OpenXPImportNote`
  (`CENTER 0,40`), the dialog `OpenXPConfirm` (`CENTER 0,120`) and `OpenXPMenu` (`CENTER 0,0` when
  it opens with no anchor yet).
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.
- OpenXP places the flight bar again on every flight, so the bridge fits it again at once.
- OpenXP puts the item button and the target list beside the card in screen coordinates, not
  anchored to it, and only on its own events. After the bridge moves the card (or puts it back
  at its default), it puts the two of them beside the card again, with OpenXP's own arithmetic
  (`BesideCard` in `UI/ActionButtons.lua`). Both hold secure buttons: this waits until combat
  ends, and the item button and target list are never moved in combat.
- Nothing is written to OpenXP's saved positions: OpenXP saves them only after a drag.

## What it leaves alone

- A frame the player dragged, and any spot restored from OpenXP's settings (`cardPos`,
  `arrowPos`, `itemButtonPos`, `targetsPos`, `flightTimerPos`). A grip resize saves the card
  where it is then, on the game monitor; from then on it is the player's.
- The item button and target list beside a card the player dragged.
- The flight bar docked under the card, the step list (anchored to the card), the dropdown
  list, the menu at the cursor or above its button, window shadows, the hidden junk key button,
  the minimap button, map pins, Blizzard's quest tracker and world map.
- Two side choices made against the whole spanned width: the step list's side and the cursor
  menu's flip. Next to a monitor edge they may open onto the next monitor.

## Diagnostics

`/offhand diag` shows `OpenXPAnchors=<moved>/<total> OpenXPBesideCard=<frames put beside the card>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/mjared123/OpenXP commit e3d15366 (version 2.0.15,
  `OpenXP/OpenXP.toc`, Interface 11509, 16001). Not run in a live client.
- Automated tests pass (tests/bridge-openxp.lua). Live Forever QA is pending.
