# Built-in Attune Bridge

Built-in Offhand bridge (`Bridges/Attune/Bridge.lua`) for **Attune**. Attune puts its
next-steps window in UIParent's top right corner and its sync progress box at UIParent's
bottom centre, which with Offhand are the far monitor and the seam between monitors. The
bridge moves them to the same spots of the game monitor. It is inert (no frame, hook or
timer) unless Attune is loaded on the Forever client.

## What it does

- **Next-steps window:** `Attune_NextFrame` (`TOPRIGHT -40,-220`) moves to the game
  rectangle's top right corner while it still sits at Attune's default. Attune saves its
  anchor at logout, after a drag and after a resize (`Attune_NextFrameSave`); while the
  bridge holds the window, Attune's default offsets are saved, so the next login follows
  the current game monitor.
- **Sync progress box:** `Attune_SyncProgress_Frame` (`BOTTOM 0,150`) moves to the game
  rectangle's bottom centre.
- **Next-steps tooltips:** Attune picks their side from half of `UIParent:GetWidth()`
  (`Attune_NextFrameTip`); on the game monitor its own middle decides instead.

## What it leaves alone

- Windows the player dragged; library windows (AceGUI `Frame` main window and raid
  planner, AceConfigDialog options, LibDBIcon, StaticPopups); the quest reward panel's
  slide and the main window's size cap, both checked against `UIParent:GetWidth()`.

## Diagnostics

`AttuneAnchors=<moved>/<total>`, `AttuneSaves=<saves kept>`, `AttuneTooltips=<corrected>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek). Read against Attune 16001-47
  (`Attune-Forever-v16001-47.zip` from CurseForge, interface 16001): `Attune.lua`.
- Automated tests pass (tests/bridge-attune.lua). Live Forever QA is pending.
