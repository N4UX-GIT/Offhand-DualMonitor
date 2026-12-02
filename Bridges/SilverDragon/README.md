# Built-in SilverDragon Bridge

Built-in Offhand bridge (`Bridges/SilverDragon/Bridge.lua`) for
**SilverDragon**. SilverDragon shows its rare-found popups from an anchor in
UIParent's bottom right corner, which with Offhand is the far monitor, and
opens its browser on the seam. The bridge is inert (no frame, hook or timer)
unless SilverDragon is loaded on the Forever client.

## What it does

- **Popup anchor:** module `ClickTarget`'s unnamed `.anchor` (default
  `BOTTOMRIGHT -> UIParent BOTTOMRIGHT -260,270`) moves to the game rectangle's
  corner; the secure popups stack on it (moved out of combat only).
- **Windows:** `SilverDragonBrowserFrame` (`CENTER 0,0`) and
  `SilverDragonHistoryFrame` (`LEFT 50,0`) move likewise.
- **Saves:** SilverDragon calls `LibWindow.SavePosition` on every popup click
  or close. A save of one of these frames on the bridge's spot gets the
  factory default put back in the profile, so it keeps following the game.

## What it leaves alone

- Frames the player dragged (alt-drag a popup), and a history window whose
  collapse button changed its height. Tooltip and loot window sides picked
  from UIParent's width or centre; the full-screen rare flash.
- LibQTip (broker tooltip), LibDBIcon and AceConfigDialog windows.

## Diagnostics

`/offhand diag` shows `SilverDragonAnchors=<moved>/<total> SilverDragonRepairs=<n>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against SilverDragon v2026.42, commit e99f681 (github.com/kemayo/wow-silverdragon).
- Automated tests pass (tests/bridge-silverdragon.lua). Live Forever QA is pending.
