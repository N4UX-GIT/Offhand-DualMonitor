# Built-in Gargul Bridge

Built-in Offhand bridge (`Bridges/Gargul/Bridge.lua`) that opens Gargul's own windows on Offhand's
game monitor. Gargul puts every window without a saved spot at `CENTER -> UIParent CENTER 0,0`; with
Offhand, UIParent spans every monitor, so that is the seam between monitors. The bridge is inert (no
frame, hook, timer or global) unless Gargul is loaded on the Forever client.

## What it does

- **Frames placed by `UI:restorePosition()`:** every `UI.Window()` window at creation, every
  `UI.Dialog()` as it opens, and the reopen buttons `GargulUI_MasterLooterUI_Reopen` and
  `GargulUI_GDKPAuctioneer_Reopen`. A post-hook moves a frame that was just given the `CENTER 0,0`
  default to the centre of the game rectangle at once, before the window's first layout pins it to
  absolute `TOPLEFT` coordinates. A post-hook on the window's `setFrameScale` places it again after
  its saved scale is applied. Later refreshes follow the game rectangle while the frame keeps that
  anchor (the reopen buttons keep it). Unspanned, they go back to `CENTER 0,0`.
- **Master loot warning `GargulUI_GargulMasterLootViolation_Window`:** put at `TOP -> UIParent TOP
  0,-135` (the theme's `MasterLoot.warningTop`) as it opens while no spot is saved. Its `SetPoint` is
  post-hooked and it is moved to the top of the game rectangle at once.
- **Item data progress bar `GargulItemDataProgressBar`:** at `TOP -> UIParent TOP 0,-20` while no item
  picker is open. Gargul re-anchors it on every progress update, so its `SetPoint` is post-hooked and
  it is moved to the top of the game rectangle at once. Placed above an open picker
  (`BOTTOMLEFT` on UIParent), it is left alone.
- **Roll accepted toast (`RollerUI.Toast`):** at `CENTER -> UIParent CENTER 0,120` when shown without an
  anchor frame, refitted the same way. Shown above a window, it is left alone.

## What it leaves alone

- Dragged frames, windows restored from a saved spot, and a window once its first layout pinned it
  (it keeps its spot but no longer follows a monitor change).
- The full-screen GDKP ledger (sized from `UIParent:GetWidth()`), menus, select popups and other
  frames that follow their owner or the cursor, and the minimap button (LibDBIcon).

## Diagnostics

`/offhand diag` shows `GargulAnchors=<moved>/<total> GargulWindows=<held>/<moves>` (`-` before the hook).

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Gargul 9.0.2 (github.com/papa-smurf/Gargul commit f23a286, toc includes 16001):
  `UI/UI.lua`, `UI/Widgets/Window.lua`, `UI/Widgets/Dialog.lua`, `UI/Widgets/Toast.lua`,
  `Classes/RollerUI.lua`, `Classes/MasterLooterUI.lua`, `Interface/GDKP/Auctioneer.lua`,
  `Interface/GargulMasterLoot/ViolationPopup.lua`, `Interface/ItemPicker.lua`.
- Automated tests pass (tests/bridge-gargul.lua). Live Forever QA is pending.
