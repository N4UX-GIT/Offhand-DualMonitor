# Built-in Forever Leveling BiS Bridge

Built-in Offhand bridge (`Bridges/ForeverLevelingBiS/Bridge.lua`) that keeps Forever Leveling
BiS's windows on Offhand's game monitor. With Offhand, UIParent spans every monitor, so the
addon's default spots are the seam or the far monitor. The bridge is inert (no frame, hook,
timer or global) unless Forever Leveling BiS is loaded on the Forever client.

## What it does

- **Main window:** `ForeverLevelingBiSFrame`, default `TOP -> UIParent TOP 0,-120` divided
  by its Scale setting (`UI.lua`, also after `UI.ResetPosition`).
- **Wish list:** `ForeverLevelingBiSWishList`, default `TOPRIGHT -> UIParent TOPRIGHT
  -90,-330` divided by its own scale, while no position is saved (`WishList.lua`).
- **What's new:** `ForeverLevelingBiSWhatsNew`, default `CENTER -> UIParent CENTER 0,80`
  (`WhatsNew.lua`).
- **Tooltip editor:** `ForeverLevelingBiSTooltipEditor`, default `TOP -> UIParent TOP 0,-110`
  (`TooltipEditor.lua`).
- **Wish toast:** `ForeverLevelingBiSWishToast`, `TOP -> UIParent TOP 0,-150`, set again by the
  addon on every frame with the offset divided by the toast's scale as it pops in and raised as
  it fades (`WishToast.lua`). The bridge works the same offset out from the toast's own age,
  fade start and scale, post-hooks its `SetPoint` and moves it again at once.
- Each moves to the same spot of the game rectangle while at its default; unspanned, back.
- **Tooltip editor dim layer:** the unnamed `ForeverLevelingBiSTooltipEditor.dim` fills UIParent
  and would shade every monitor. While spanned the bridge anchors it to the game rectangle;
  unspanned it gets `SetAllPoints(UIParent)` back.

## What it leaves alone

- A window the player dragged, and the positions the addon saves after a drag.
- The side panels' docking side and the item tooltip side, both picked against UIParent's
  full width (`UI.lua`, `SideDock.lua`), the quest tooltip side picked from the cursor against
  half of UIParent's width (`QuestPanel.lua`), and the wish list's saved corner (`WishList.lua`).
- Unnamed frames in the addon's private tables: confirm boxes and the leaf animation layer.
- The inspect panel's stand-alone anchor (`InspectPanel.lua`, `TOPLEFT 16,-116` of the whole
  screen), used only when the game's Inspect window is parked by a UI addon whose own window is
  not found: it is a file-local the bridge cannot reach.
- `ForeverLevelingBiS_Auction`: its view is re-parented into the Auction House window.

## Diagnostics

`/offhand diag` shows `ForeverLevelingBiSAnchors=<moved>/<total>
ForeverLevelingBiSTooltipDim=<state> ForeverLevelingBiSFills=<fits>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Forever Leveling BiS v1.23.1 (`## Interface: 16001`), the release zip
  `ForeverLevelingBiS-v1.23.1-forever.zip` from github.com/thunder426/ForeverLevelingBiS-releases.
- The toast's per-frame refit (about five seconds per toast) has not been looked at in a live client.
- Automated tests pass (tests/bridge-foreverlevelingbis.lua). Live Forever QA is pending.
