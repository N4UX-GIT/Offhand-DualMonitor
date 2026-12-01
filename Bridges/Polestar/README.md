# Built-in Polestar Bridge

Built-in Offhand bridge (`Bridges/Polestar/Bridge.lua`) for **Polestar**, whose windows sit on
UIParent's centre, top or corners: with Offhand the seam or the far monitor. It moves them to the
same spots of the game monitor, and is inert unless Polestar is loaded on the Forever client.

## What it does

- **Guide window, arrow, launcher:** `PolestarGuideFrame` (`TOPRIGHT -64,-240`), `PolestarNavArrow`
  (`TOP 0,-140`; the travel button under it follows by itself), `PolestarLauncher` (`CENTER` on
  `TOPRIGHT -440,-256`).
- **Trackers:** `PolestarFlightTimer` (`TOP 0,-140`), `PolestarInstanceTracker` and
  `PolestarDungeonTracker` (`TOPRIGHT -220,-220`, `-220,-290`), `PolestarPartyPanel` (`TOPLEFT
  280,-220`), `PolestarToastLine` (`TOP 0,-72`).
- **Dialogs:** `PolestarOptions`, `PolestarPicker`, `PolestarAdjust`, `PolestarScales` (`CENTER
  0,20`), `PolestarAuctionBuys`, `PolestarCommandBox`, `PolestarCopy`, `PolestarQuestRoom` (`CENTER
  0,120`), `PolestarRouteChoice` (`CENTER 0,40`), `PolestarQuickSettings`, `PolestarWelcome`,
  `PolestarWhatsNew` (`CENTER`), `PolestarMark` (`TOP 0,-120`), `PolestarLootNeeds` (`TOP 0,-160`),
  `PolestarRecorderPanel` (`CENTER 300,80`) and the modal box `PolestarModal.Box` (`CENTER 0,40`).

## What it leaves alone

- Dragged or Move-frames-placed frames, the guide window's `ui.growUp` spot, and frames animated
  from `Anim.Anchor` (guide end card, toasts, transport banner, "While you're here" card).
- Spots worked out from UIParent's size (report window, Move frames overlay, tooltip sides), the
  secure quest buttons, and full-screen frames (layer, modal scrim, drowning glow, gamepad input).

## Diagnostics

`/offhand diag` shows `PolestarAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek). Read against Polestar 0.4.4.1 (fitzforge/polestar 84a29df4).
- Automated tests pass (tests/bridge-polestar.lua). Live Forever QA is pending.
