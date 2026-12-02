# Built-in Auctionator Bridge

Built-in Offhand bridge (`Bridges/Auctionator/Bridge.lua`) that keeps
Auctionator's own dialogs on Offhand's game monitor. With Offhand, UIParent
spans every monitor, so the dialogs' default spot (UIParent's top-centre) is on
the seam between monitors. The bridge is inert (no frame, hook, timer or
global) unless Auctionator is loaded on the Forever client.

## What it does

- **Dialogs:** `AuctionatorDialog1` to `AuctionatorDialog4` (edit box, confirm,
  confirm with a third button, money), named in the order they are first used,
  all at `TOP -> UIParent TOP 0,-135`. Each one still at that spot is moved to
  the top-centre of the game rectangle, on the next refresh and as it shows.
- When Offhand is not spanned, moved dialogs go back to Auctionator's default.

## What it leaves alone

- Dialogs the player dragged, or anchored anywhere else.
- Everything parented to Blizzard frames: the tabs, buy, scan and status frames
  on `AuctionFrame`, the crafting buttons on `TradeSkillFrame` and `CraftFrame`,
  the options pages on the Settings panel.
- Auctionator's StaticPopups, which Offhand core already handles.

## Diagnostics

`/offhand diag` shows `AuctionatorAnchors=<moved>/<total>`: the dialogs
currently moved out of the four the bridge knows.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Auctionator 357-1-g96e525a (classic package from the
  curseforge-mirror/auctionator release, `## Interface` includes 16001;
  `Source/Components/Dialogs.lua`, `Source_LegacyAH`, `Source_Classic`).
- Automated tests pass (tests/bridge-auctionator.lua). Live Forever QA is pending.
