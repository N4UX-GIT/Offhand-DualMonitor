# Built-in Atlas Bridge

Built-in Offhand bridge (`Bridges/Atlas/Bridge.lua`) for **Atlas**. Atlas opens its map
windows at UIParent's top-left corner, so with Offhand they land on the leftmost monitor
even when the game monitor is another one, and its map pack guide opens on UIParent's
centre, the seam between monitors. The bridge moves them to the game monitor. It is inert
(no frame, hook or timer) unless Atlas is loaded on the Forever client.

## What it does

- **Map windows:** `AtlasFrame`, `AtlasFrameLarge` and `AtlasFrameSmall`
  (`TOPLEFT 0,-104`) move to the top-left corner of the game rectangle. When the game
  monitor is the leftmost one they already sit on it and nothing moves.
- **Map pack guide:** `AtlasMapPackGuideFrame` (`CENTER 0,0`) moves to the centre of the game
  rectangle.
- Each moves only while it is still at Atlas's default (or where the bridge last put it), is
  fitted again as it shows, and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A map window the player dragged (Atlas keeps no spot of its own).
- Frames that hang off the map windows, such as `AtlasEJLootFrame`.
- The AceConfigDialog options window (library window), the LibDBIcon minimap button and
  Atlas's StaticPopup dialogs (Offhand core handles those).

## Diagnostics

`/offhand diag` shows `AtlasAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Atlas v1.54.07 (classic build, `## Interface` includes 16001), from the
  curseforge-mirror/atlas release zip `Atlas-v1.54.07-classic.zip`.
- Automated tests pass (tests/bridge-atlas.lua). Live Forever QA is pending.
