# Built-in Gargul Bridge

Built-in Offhand bridge (`Bridges/Gargul/Bridge.lua`) that opens Gargul's own windows on Offhand's
game monitor. Gargul puts every window without a saved spot at `CENTER -> UIParent CENTER 0,0`; with
Offhand, UIParent spans every monitor, so that is the seam between monitors. The bridge is inert (no
frame, hook, timer or global) unless Gargul is loaded on the Forever client.

## What it does

- **Named frames at `CENTER` 0,0:** the roll window `GargulUI_RollerUI_Window`, the GDKP bidder
  `GARGUL_GDKP_BIDDER_WINDOW`, `ReopenMasterLooterButton` and `GARGUL_GEAR_PANEL`. Moved to the centre
  of the game rectangle while they sit at that default.
- **Item data progress bar `GargulItemDataProgressBar`:** at `TOP -> UIParent TOP 0,-20` while no item
  picker is open. Gargul re-anchors it on every progress update, so its `SetPoint` is post-hooked and
  it is moved to the top of the game rectangle at once. Placed above an open picker
  (`BOTTOMLEFT` on UIParent), it is left alone.
- **Windows placed by `Interface:restorePosition()`:** every `Interface:createWindow()` window and the
  GDKP auctioneer shortcut. A post-hook moves a plain frame that was just given the `CENTER 0,0`
  default at once, before its `Show()` re-anchors it with `StartMoving`/`StopMovingOrSizing`; a
  post-hook on `Interface:restoreDimensions()` refits it after a saved scale. Later refreshes follow
  the game rectangle while the window keeps that anchor. Unspanned, they go back to `CENTER 0,0`.

## What it leaves alone

- Dragged frames, windows restored from a saved spot, and a `createWindow()` window once its `Show()`
  re-anchored it (it keeps its spot but no longer follows a monitor change).
- Gargul's AceGUI windows and dialogs, the full-screen GDKP ledger (sized from `UIParent:GetWidth()`),
  the multi-auction progress bar and the minimap button (LibDBIcon).

## Diagnostics

`/offhand diag` shows `GargulAnchors=<moved>/<total> GargulWindows=<held>/<moves>` (`-` before the hook).

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Gargul 8.1.5 (github.com/papa-smurf/Gargul commit b56170b, toc includes 16001):
  `Interface/Interface.lua`, `Classes/RollerUI.lua`, `Interface/GDKP/Bidder.lua`, `Classes/MasterLooterUI.lua`,
  `Interface/ItemPicker.lua`.
- Automated tests pass (tests/bridge-gargul.lua). Live Forever QA is pending.
