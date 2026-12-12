# Built-in Total RP 3 Bridge

Built-in Offhand bridge (`Bridges/TotalRP3/Bridge.lua`) for **Total RP 3**. Its toolbar, target
frame, dashboard windows, copy dialogs, chat link tooltip and its own static popup dialogs open
with one anchor on UIParent's top, bottom or centre, which with Offhand is the seam between
monitors. The bridge moves them to the game monitor. It is inert (no frame, hook, timer or global)
unless Total RP 3 (folder `totalRP3`) is loaded on the Forever client.

## What it does

- `TRP3_ToolbarFrame`, `TOP 0,-30` (`Modules/Toolbar/Toolbar.lua` config defaults,
  `ToolbarFrame.lua` `LoadPosition`).
- `TRP3_TargetFrame` with two defaults: `BOTTOM 0,200` (config defaults, `reposition`,
  `/trp3 reset targetframe`) and `CENTER 0,0` (the reset button of its options), both in
  `Modules/TargetFrame/TargetFrame.lua`. Each default is a spot of its own fitter (as the Decursive
  bridge does for its reset spots), so each remembers its own moved spot for the same frame. Both
  are refitted at once when Total RP 3 re-anchors the frame (its button update re-sets the anchor
  with the offsets it reads back, which keeps a moved frame where it is). The glance bar hangs off
  it and follows.
- `TRP3_CurrentlyFrame` and `TRP3_NPCTalkFrame`, `CENTER` (`Modules/Dashboard/Currently.xml`,
  `Dashboard.xml`); `TRP3_LinkCopyDialog` and `TRP3_StaticPopUpCopyDropdown`, `CENTER 0,30`
  (`UI/HTML/LinkCopyDialog.xml`; `UI/Popup.lua`, created on first use, template in
  `UI/Widgets.xml`); the chat link tooltip `TRP3_RefTooltip`, `BOTTOM 0,80`
  (`Modules/ChatLinks/ChatLinks.xml`, shown with `ANCHOR_PRESERVE`).
- `StaticPopup1` to `StaticPopup4` while they are shown with one of Total RP 3's own dialogs
  (`which` starting with `TRP3_`): its `show*Popup` functions (`UI/Popup.lua`) re-anchor the popup
  `CENTER` of UIParent right after `StaticPopup_Show`. Offhand's own popup handling
  (`Core/HUDTransientFrames.lua`) translates only a popup anchored `TOP` of UIParent's top at
  x = 0 and leaves a `CENTER` anchor alone; this bridge only takes the `CENTER` anchor, so a popup
  is moved by one of them, never both. When the popup hides it is put back at Total RP 3's
  `CENTER 0,0` (on hide, and by the next refresh), so the next dialog Blizzard shows in that
  popup starts from the same anchors as without Offhand.
- Each frame moves to the same spot of the game rectangle while it is at Total RP 3's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned. The
  toolbar and target frame save their spot only on drag stop, so a moved default is never saved.

## What it leaves alone

- A window the player dragged, including a toolbar or target frame restored from a saved drag.
- The main window `TRP3_MainFrame` (`UI/Main.lua`): placed through LibWindow (`Bridges/LibWindow`
  covers it inside its `RestorePosition` hook), then rewritten as `TOPLEFT` with absolute offsets
  by `ResetWindowPoint`, and saved through `LibWindow.SavePosition` on every size change. A
  computed spot for the case the LibWindow bridge misses could not be shown inert when LibWindow
  already placed it, and its moved spot could be saved on a resize, so it is left out.
- Other dialogs in the static popups: a `TOP`-anchored popup (Blizzard's own spot, also Total RP
  3's Automation dialogs shown with a plain `StaticPopup_Show`) is Offhand core's, and another
  addon's popup at `CENTER 0,0` is not touched.
- The glance bar's own offsets; browsers, editors and popups inside `TRP3_PopupsFrame` and the main
  window; tooltips, the cursor frame, the toast, the tutorial tooltip and the resize shadow (placed
  on an owner or the cursor before each show); the map button and scan loader (world map); the
  LibDBIcon minimap button.

## Diagnostics

`/offhand diag` shows `TotalRP3Anchors=<moved>/<total> TotalRP3Resets=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/Total-RP/Total-RP-3 commit 2e69e92, tag 3.5.7 (`totalRP3.toc`,
  interface 120107 and 16001), from source; not run in a live client.
- Not verified in a client: that the Forever static popups are `StaticPopup1` to `StaticPopup4`
  with a `which` field (as Offhand core and Blizzard's other clients use them).
- Automated tests pass (tests/bridge-totalrp3.lua). Live Forever QA is pending.
