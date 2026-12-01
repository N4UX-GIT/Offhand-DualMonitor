# Built-in WIM Bridge

Built-in Offhand bridge (`Bridges/WIM/Bridge.lua`) that opens WIM's history
viewer and filter editor on the game monitor instead of the seam at UIParent's
centre, and keeps WIM's combat "expose" border around the game monitor. It is
inert (no frame, hook, timer or global) unless WIM is loaded on Forever.

## What it does

- **History viewer, filter editor:** `WIM3_HistoryFrame` (`Modules/History.lua`)
  and `WIM3_FilterFrame` (`Modules/Filters.lua`), default
  `CENTER -> UIParent CENTER 0,0` while no position is saved. At that default
  (or where the bridge last put them) they move to the game rectangle's centre;
  built on first open, picked up by the next refresh.
- **Expose border:** `WIM_UIParent_Expose` (`Modules/Expose.lua`) fills UIParent.
  While spanned it is anchored to the game rectangle (`Shared.NewRectFitter`);
  unspanned it gets WIM's own `SetAllPoints()` back. Once something else re-anchors it, it is left alone.

## What it leaves alone

- Dragged windows (WIM saves them as absolute spots).
- The message windows, placed from an absolute spot on WIM's full-screen
  container `WIM_UIParent` (`Sources/WindowHandler.lua` `winLoc`, default
  217,664 from the left edge): the leftmost monitor, not the game monitor.
- Menus growing toward the screen centre (`Sources/ContextMenu.lua`), tooltips.

## Diagnostics

`WIMAnchors=<moved>/<total>`, `WIMExpose=<game|screen|other|->/<writes>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against WIM `ce81f71` (toc lists 16001), Legacy-of-Sylvanaar/wow-instant-messenger.
- Automated tests pass (tests/bridge-wim.lua). Live Forever QA is pending.
