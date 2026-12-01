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
- Each moves to the same spot of the game rectangle while at its default; unspanned, back.

## What it leaves alone

- A window the player dragged, and the positions the addon saves after a drag.
- The side panels' docking side and the item tooltip side, both picked against UIParent's
  full width (`UI.lua`), the quest tooltip side picked from the cursor against half of
  UIParent's width (`QuestPanel.lua`), and the wish list's saved corner (`WishList.lua`).
- Unnamed frames in the addon's private tables: confirm boxes and the leaf animation layer.

## Diagnostics

`/offhand diag` shows `ForeverLevelingBiSAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Forever Leveling BiS v1.8.0 (`## Interface: 16001`), the release zip
  `ForeverLevelingBiS-v1.8.0-forever.zip` from github.com/thunder426/ForeverLevelingBiS-releases.
- Automated tests pass (tests/bridge-foreverlevelingbis.lua). Live Forever QA is pending.
