# Built-in FojjiCore Bridge

Built-in Offhand bridge (`Bridges/FojjiCore/Bridge.lua`) that keeps FojjiCore's
windows, notices and bars on the game monitor instead of the seam or another
monitor of the spanned UIParent. It is inert (no frame, hook, timer or global)
unless FojjiCore is loaded on the Forever client.

## What it does

Each frame below moves to the same spot of the game rectangle while at its default.

- **FojjiCore:** `FojjiCoreOptionsFrame` (`CENTER`), `FojjiCoreLookPicker` (`CENTER 0,40`),
  `FojjiCoreLootNotice` (`TOP 0,-150`), `FojjiCoreFishingLog` (`RIGHT -260,60`),
  `FojjiCorePartyHelper` (`CENTER 0,-180`), `FojjiCoreVersionCheck` (`CENTER 0,40`),
  `FojjiCoreCopyBox` (`CENTER 0,60`), `FojjiCoreNewsBox` (`CENTER 0,120`, fitted as soon as FojjiCore
  writes that anchor, before its pixel snap), `FojjiCoreMoversBar` (`TOP 0,-90`), the buff bars
  `FojjiCoreOnyxiaBar` and `FojjiCoreMightBar` (`CENTER 384,84` in their own scale, or one bar height
  higher for the bar stacked on the other; `Forever/Timers.lua`).
- **Modules, when loaded:** `FojjiCoreBattlegroundLog` (`CENTER 0,40`), `FojjiCoreAssignments` (`CENTER`),
  `FojjiCoreAssignImport` (`CENTER 0,80`), `FojjiCoreAssignToast` (`TOP 0,-120`), `FojjiCoreGroupRename`
  (`CENTER 0,120`), `FojjiCoreLayoutBar` (`TOPLEFT 24,-24`), `FojjiCoreReadyCheck` (`TOP 0,-140`),
  `FojjiCoreNeckAsk` (`TOP 0,-150`), `FojjiCoreLootPost` (`TOP 0,-210`; not when it sits above the loot
  window), `FojjiCoreRaidNote` (`LEFT 24,90`), `FojjiCoreRaidNotePersonal` (`LEFT 24,-80`),
  `FojjiCoreChessChallenge` (`TOP 0,-150`),
  `FojjiCoreProfessionsWindow` (`CENTER`), `FojjiCoreProfTracker` (`RIGHT -260,80`).

## What it leaves alone

- Dragged frames and saved spots; `/fc position reset` (centres every window on UIParent and saves it).
- Mover grid, guides, the raid-pack layout editor's alignment grid (unnamed,
  `FojjiCore_RaidTools/RaidPacksLayout.lua`) and click catchers (fill UIParent); mover spots saved from
  UIParent's centre; the cursor colour picker; unlisted module windows (not audited).
- `FojjiCoreRaidButton` (`TOP 0,-14`, `FojjiCore_RaidTools/RaidButton.lua`) and the marker strip
  FojjiCore places beside it (`RaidMarkers.lua`): the strip follows the button only when FojjiCore
  syncs it, so the button is not moved on its own.
- The Games module's spectator notice (unnamed, `FojjiCore_Games/GamesUI.lua`, `RIGHT -24,0`) and the
  new click catchers (`FojjiCore_RaidTools/AssignmentsUI.lua`, `FojjiCore_DungeonJournal/SkyPage.lua`).

## Diagnostics

`/offhand diag` shows `FojjiCoreAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against FojjiCore 4.1.43 (CurseForge release archive, `FojjiCore_Camelot.toc` and the modules' `_Camelot.toc`).
- Automated tests pass (tests/bridge-fojjicore.lua). Live Forever QA is pending.
