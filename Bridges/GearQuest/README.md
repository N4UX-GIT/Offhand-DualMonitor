# Built-in GearQuest Forever Bridge

Built-in Offhand bridge (`Bridges/GearQuest/Bridge.lua`) that keeps GearQuest Forever's
windows, toast and hunt tracker on Offhand's game monitor. With Offhand, UIParent spans every
monitor, so its default spots are the seam or the far monitor. The bridge is inert (no frame,
hook, timer or global) unless GearQuest Forever is loaded on the Forever client.

## What it does

- **Centred windows:** `GearQuestLogFrame` (`Log.lua`, `CENTER 0,0`), `GearQuestCopyName`
  (`Log.lua`, `CENTER 0,48`), `GearQuestOrderNotice` (`Orders.lua`, `CENTER 0,0`) and
  `GearQuestSimulateDialog` (`Preview.lua`, `CENTER 0,0` when opened without an anchor).
- **Obtain toast:** `GearQuestObtainToast` (`Toast.lua`), `BOTTOM 0,y` with `y` a fifth of
  UIParent's height, which the bridge recomputes the same way.
- **Hunt tracker:** `GearQuestTracker` (`Tracker.lua`), `TOPRIGHT -40,-120` with no saved
  position. GearQuest re-anchors it as `TOPLEFT x,y` from its corner on its next refresh, so
  the bridge also hooks `GearQuest.Tracker:RestorePosition()` and fits it at once.
- Each moves to the same spot of the game rectangle while at its default; unspanned, back.

## What it leaves alone

- A frame the player dragged, and a tracker position GearQuest saved after a drag.
- The full-screen click catchers (`GearQuestPopupOutside` and others): they catch clicks.
- The extra item tips, whose side is picked from UIParent's right edge (`Log.lua`).

## Diagnostics

`/offhand diag` shows `GearQuestAnchors=<moved>/<total>` and `GearQuestTrackerFits=<n>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against GearQuest Forever 1.4.4 (`## Interface: 16001`, folder `GearQuestForever`),
  github.com/Henrik8210/gear-quest-forever commit 814e9ca.
- Automated tests pass (tests/bridge-gearquest.lua). Live Forever QA is pending.
