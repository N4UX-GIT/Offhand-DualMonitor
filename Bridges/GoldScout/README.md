# Built-in GoldScout Bridge

Built-in Offhand bridge (`Bridges/GoldScout/Bridge.lua`) for **GoldScout**. Its hunt panel
opens on UIParent's top centre, which with Offhand is the seam between monitors. The bridge
moves it to the game monitor. It is inert (no frame, hook or timer) unless GoldScout (folder
`GoldScout`) is loaded on the Forever client.

## What it does

- `GoldScoutHuntPanel` (the tracker shown while a hunt is active, `TOP 0,-150` until the
  player drags it).
- It moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A dragged hunt panel, including one restored from `GoldScoutDB.settings.huntPanelPos`
  (saved only by the drag).
- The main window, the mob drops window and the export window: they open at `CENTER 0,0` and
  are in `UISpecialFrames`, so core re-centres them. The main window opened beside the auction
  house is anchored to `AuctionHouseFrame` and follows it.
- Nameplate markers, the world map overlay, the minimap button and the settings page.

## Diagnostics

`/offhand diag` shows `GoldScoutAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against GoldScout v0.12.130 and later unreleased changes (toc version is
  the packager placeholder; github.com/Alkhara/GoldScout-WoW commit 0c66ac2, 2027-01-01).
  Not run in a live client.
- Automated tests pass (tests/bridge-goldscout.lua). Live Forever QA is pending.
