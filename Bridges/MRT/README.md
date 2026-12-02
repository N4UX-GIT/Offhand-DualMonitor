# Built-in MRT Bridge

Built-in Offhand bridge (`Bridges/MRT/Bridge.lua`) that keeps Method Raid Tools' windows and raid
displays on Offhand's game monitor. With Offhand, UIParent spans every monitor, so MRT's default
spots (UIParent's centre and top) are on the seam between monitors. The bridge is inert (no frame,
hook, timer or global) unless MRT is loaded on the Forever client.

## What it does

- **Named frames:** `MRTOptionsFrame`, `GMRTBWInterfaceFrame`, `MRTToChatWindow`, `MRTMarksBar` and
  `MRTCombatTimer` at `CENTER` 0,0; `MRTBattleRes` at `TOP` 0,-200; the note windows `MRTNote` and
  `MRTNotePersonal` at `TOPLEFT -> CENTER` -150,250.
- **Frames in MRT's module tables (`GMRT.A`):** the ready check window (`RaidCheck.frame`) and raid
  cooldowns (`ExCD2.frame`) at `CENTER` 0,0; the reminder text and bar anchors (`Reminder2.frame`,
  `Reminder2.frameBars`) at `CENTER -> TOP` 0,-100 and 0,-250; the share popups (`Reminder2.popup`,
  `VisNote.popup`) at `RIGHT -> CENTER` -200,0.
- Each moves to the same spot of the game rectangle while it sits at that default (also after MRT's
  own "reset position" buttons), and goes back when Offhand is not spanned.

## What it leaves alone

- Dragged frames (restored as `TOPLEFT -> BOTTOMLEFT` from `GetLeft()`/`GetTop()`), MRT's ExLib
  popups (`ELib:Popup`) in the options window, custom note windows, the options easter egg overlay,
  the minimap button and the StaticPopups. ExLib tooltips and dropdowns use `GetScreenWidth()`.

## Diagnostics

`/offhand diag` shows `MRTAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against MRT 5335 (CurseForge mirror classic zip, toc includes 16001), the module files named
  above plus `Options.lua`, `BossWatcher.lua`, `Functions.lua`, `Note.lua` and `ExLib.lua`.
- Automated tests pass (tests/bridge-mrt.lua). Live Forever QA is pending.
