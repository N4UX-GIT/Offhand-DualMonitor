# Built-in Northern Sky Raid Tools Bridge

Built-in Offhand bridge (`Bridges/NorthernSkyRaidTools/Bridge.lua`) that keeps a few of Northern Sky
Raid Tools' own frames on Offhand's game monitor. With Offhand, UIParent spans every monitor, so their
spots on UIParent's centre are on the seam between monitors. The bridge is inert (no frame, hook,
timer or global) unless Northern Sky Raid Tools is loaded on the Forever client.

## What it does

- **Pace comparison display:** `NSRTPaceComparisonFrame`, factory spot `CENTER -400,400`.
- **Timeline popups:** `NSRTReminderDialogPopup`, `NSRTRenameNotePopup` and `NSRTDeleteNotePopup` at
  `CENTER 0,0`, re-anchored by the addon on every open and moved again as they show.
- Each moves to the same spot of the game rectangle while at that default; back when unspanned.

## What it leaves alone

- Dragged frames, the main window `NSUI`, the timeline and other DetailsFramework panels.
- `NSI.NSRTFrame`, an invisible `SetAllPoints(UIParent)` frame that the break timer, interrupt
  display and encounter alerts anchor to: NSRT saves those from `GetPoint()` after a drag, so moving
  the parent would shift them on the next load.
- The reminder texts, icons, bars and their movers (placed from profile settings and stacked at run
  time), the `UI/Components.lua` dialogs (names built from setting keys), the click-away overlays and
  the minimap button.

## Diagnostics

`/offhand diag` shows `NorthernSkyRaidToolsAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/Reloe/NorthernSkyRaidTools commit 8f16aca (both tocs include 16001):
  `PaceComparison.lua`, `Profiles.lua`, `Reminders.lua`, `NorthernSkyRaidTools.lua`,
  `NorthernSkyRaidTools_UI/Timeline.lua`, `NorthernSkyRaidTools_UI/UI/Core.lua`.
- Automated tests pass (tests/bridge-northernskyraidtools.lua). Live Forever QA is pending.
