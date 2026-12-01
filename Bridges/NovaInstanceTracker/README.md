# Built-in Nova Instance Tracker Bridge

Built-in Offhand bridge (`Bridges/NovaInstanceTracker/Bridge.lua`) that keeps Nova Instance Tracker's
windows and loot reminder text on Offhand's game monitor. With Offhand, UIParent spans every monitor,
so the addon's spots, measured from UIParent's centre, are on the seam between monitors. The bridge is
inert (no frame, hook, timer or global) unless Nova Instance Tracker is loaded on the Forever client.

## What it does

- **Windows at `CENTER`:** `NITInstanceFrame`, `NITAltsFrame`, `NITLevelLogFrame`,
  `NITLootReminderListFrame` and `NITRemantsFrame` (0,100), `NITTradeLogFrame` (20,120),
  `NITTradeCopyFrame` (-70,150), `NITCopyFrame` (-100,100), `NITInstanceFrameDC` and
  `NITCharsFrameDC` (0,200). **At `TOP -> CENTER`:** `NRCLockoutsFrame` (0,270) and the version notes
  `NovaInstanceTrackerUpdateNotesFrame` (30,200). Moved to the same spot of the game rectangle while
  they sit at that default, also as they show.
- **Loot reminder text:** `NITLootReminderFrame` is re-anchored by the addon on every frame of its
  bounce animation and from its X/Y settings. A post-hook on the frame's `SetPoint` shifts each centre
  anchor the addon writes by the game rectangle's offset. Unspanned, both go back to the addon's spots.

## What it leaves alone

- Windows the player dragged (the game's layout cache keeps their spot), the cursor-anchored line
  tooltips and post-stats menu, the minimap button and its broker tooltip (LibDBIcon), the
  AceConfigDialog options in the Blizzard settings panel and the trade data reset StaticPopup.

## Diagnostics

`/offhand diag` shows `NovaInstanceTrackerAnchors=<moved>/<total> NovaInstanceTrackerReminder=<n|->`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Nova Instance Tracker 2.35 (CurseForge mirror classic zip, toc includes 16001):
  `NovaInstanceTracker.lua`, `Modules/LevelLog.lua`, `Modules/LootReminder.lua`, `Modules/Options.lua`.
- Automated tests pass (tests/bridge-novainstancetracker.lua). Live Forever QA is pending.
