# Built-in DarkMode Bridge

Built-in Offhand bridge (`Bridges/DarkMode/Bridge.lua`) for **DarkMode**. Its settings window and
"What's New" window open on UIParent's centre, which with Offhand is the seam between monitors. The
bridge moves them to the game monitor. It is inert (no frame, hook or timer) unless DarkMode
(folder `DarkMode`) is loaded on the Forever client.

## What it does

- D4Lib windows (the author's library, embedded privately in `libs/D4Lib`, CENTER of UIParent
  from `libs/D4Lib/UI/D4UIWindow.lua`): `DMSettings` (`settings.lua` `BuildDMSettings`, `/dm`,
  built at login) and `DMWhatsNew` (`settings.lua`, opens by itself after login when there are
  unseen notes).
- Each moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A dragged or resized window. `DMSettings` saves its point only from a drag or a resize
  (`onMove`) and restores it when it is built; that restored point is not the default.
- The D4Lib profiler windows `DarkModeProfiler` and `DarkModeProfilerReport` (`/dmprofile`,
  `libs/D4Lib/D4Profiler.lua`): they save their position on hide and while shown, so a moved spot
  would be kept as the player's. They are a diagnostic tool and still open on the seam.
- D4Lib's drop-downs, menus and help tips (beside their control), the colour picker (Blizzard's),
  the target aura container and the minimap button.

## Diagnostics

`/offhand diag` shows `DarkModeAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/d4kir92/DarkMode commit a37b29b (version 0.9.20), Forever
  code path (`DarkMode_Camelot.toc`, Interface 16001). Not run in a live client.
- Automated tests pass (tests/bridge-darkmode.lua). Live Forever QA is pending.
