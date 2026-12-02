# Built-in AtlasLoot Bridge

Built-in Offhand bridge for **AtlasLoot Classic Forever** (folder `AtlasLootClassic`) and
**AtlasLootClassic Continued (All Forever Loot)** (folder `AtlasLootContinued`). Both open
their windows on UIParent's centre, the seam between monitors with Offhand; the bridge moves
them to the game monitor. It is inert unless one of the two is loaded on the Forever client.

## What it does

- `AtlasLoot_GUI-Frame` (loot browser, also after AtlasLoot's frame reset) and
  `AtlasLoot_GUI-FavouritesFrame`, both `CENTER 0,0`.
- Continued only: `AtlasLootChangelogFrame` and `AtlasLootChangelogNavFrame` (`CENTER 0,40`),
  `AtlasLoot_ThemeChoice-Frame` (`CENTER 0,30`), `AtlasLoot_Settings-Frame` and
  `AtlasLoot_GUI-FavouritesForeverFrame` (`CENTER 0,0`).
- Each moves to the same spot of the game rectangle while still at AtlasLoot's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.
- The loot browser saves `GetPoint()` into `AtlasLoot.db.GUI.point` on every mouse up, so a
  click on the moved browser saves the moved spot. While the bridge still holds the browser,
  its next refresh puts AtlasLoot's default offsets back into that saved spot, so the next
  login starts from the default and follows the current game monitor. A click right before
  logout, with no refresh in between, still saves the moved spot.

## What it leaves alone

- A dragged window, and the spot a dragged browser saves.
- Options AceConfigDialog/AceGUI windows, the LibDBIcon button, StaticPopups, the item preview
  side from `GetScreenWidth()` and Continued's invisible full-screen dropdown click catcher.

## Diagnostics

`/offhand diag` shows `AtlasLootAnchors=<moved>/<total>`, `AtlasLootFork=Classic|Continued|Both` and
`AtlasLootSaves=<saved spots kept at the default>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against AtlasLoot Classic Forever v1.5.6 (CurseForge file 1.5.6-011226-16001) and
  AtlasLootClassic Continued 13027 (CurseForge file AtlasLootContinued-Forever-13027).
- Automated tests pass (tests/bridge-atlasloot.lua). Live Forever QA is pending.
