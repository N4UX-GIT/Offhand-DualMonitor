# Built-in Pawn Bridge

Built-in Offhand bridge (`Bridges/Pawn/Bridge.lua`) that keeps Pawn's main window and its
import and export dialogs on Offhand's game monitor. With Offhand, UIParent spans every
monitor, so Pawn's default spot (UIParent's centre) is the seam between monitors. The bridge
is inert (no frame, hook, timer or global) unless Pawn is loaded on the Forever client.

## What it does

- **Main window:** `PawnUIFrame`, default `CENTER -> UIParent CENTER 0,0` (`PawnUI.xml`),
  opened by `/pawn`, the character sheet button and the incompatible addon warning.
- **String dialogs:** `PawnUIStringDialogSingleLine` and `PawnUIStringDialogMultiLine`,
  default `CENTER -> UIParent CENTER 0,0` (`PawnUIDialogTemplate` in `PawnUI.xml`).
- While a window sits at that default (or where the bridge last put it), the bridge moves it
  to the centre of the game rectangle. Unspanned, it goes back to Pawn's own default.

## What it leaves alone

- A window the player dragged somewhere else.
- Buttons and hints on Blizzard frames: the character sheet, inspect and socketing buttons,
  the group loot upgrade advisors and the tooltip icon.
- The options page in Blizzard's Settings panel (Offhand core handles it).
- `/pawn tooltip`, which reuses `ItemRefTooltip` where it already is.

## Diagnostics

`/offhand diag` shows `PawnAnchors=<moved>/<total>`: how many of the bridged frames are
currently moved, out of how many the bridge knows.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Pawn 2.14.10 (`## Interface: 16001`), the copy installed in the WoW Forever
  client (`PawnUI.xml`, `PawnUI.lua`, `Pawn.lua`).
- Automated tests pass (tests/bridge-pawn.lua). Live Forever QA is pending.
