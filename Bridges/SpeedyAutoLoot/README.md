# Built-in Speedy AutoLoot Bridge

Built-in Offhand bridge (`Bridges/SpeedyAutoLoot/Bridge.lua`) that keeps
Speedy AutoLoot's loot display (the feed of looted items and money) on
Offhand's game monitor. With Offhand, UIParent spans every monitor, so the
feed's default spot, measured from UIParent's centre, lands near the seam. It
is inert (no frame, hook, timer or global) unless Speedy AutoLoot is loaded on
the Forever client.

## What it does

- **Loot display anchor:** `SpeedyAutoLoot_LootDisplayAnchor`, factory default
  `CENTER -> UIParent CENTER 400,260` (`LootDisplay.lua`, applied from the saved
  `uiPoint` at load). At that default (or where the bridge last put it) it moves
  to the same spot of the game rectangle and the feed below it follows; when
  not spanned it goes back to Speedy AutoLoot's default.
- **Loot window:** Speedy AutoLoot re-anchors the Blizzard `LootFrame` on every
  loot (`SpeedyAutoLoot.lua` `AutoLoot:AnchorLootFrame`). Without loot under the
  mouse and without an Edit Mode loot window it uses
  `TOPLEFT -> UIParent TOPLEFT 20,-125`, the top left corner of the whole span.
  A loot window at that spot moves to the top left corner of the game rectangle,
  and again at once each time Speedy AutoLoot sets it there (its `SetPoint` is
  post-hooked). Offhand core does not position `LootFrame`.

## What it leaves alone

- An anchor the player dragged in move mode (the only time it is saved).
- A loot window anywhere else: under the mouse, at its Edit Mode position, or
  where the player put it.

## Diagnostics

`/offhand diag` shows `SpeedyAutoLootAnchors=<moved>/<total>` (the loot display
anchor and the loot window).

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Speedy AutoLoot 126 (`SpeedyAutoLoot-126-classic.zip`, toc lists
  16001) from the releases of github.com/curseforge-mirror/speedyautoloot.
- Automated tests pass (tests/bridge-speedyautoloot.lua). Live Forever QA is pending.
