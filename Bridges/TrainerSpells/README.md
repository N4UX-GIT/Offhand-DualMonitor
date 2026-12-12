# Built-in TrainerSpells Bridge

Built-in Offhand bridge (`Bridges/TrainerSpells/Bridge.lua`) for **TrainerSpells**. Its settings,
"What's New", export, price scan and hunter beast windows, and D4Lib's atlas viewer, open on
UIParent's centre, which with Offhand is the seam between monitors. The bridge moves them to the
game monitor. It is inert (no frame, hook or timer) unless TrainerSpells (folder `TrainerSpells`)
is loaded on the Forever client.

## What it does

- D4Lib windows (the author's library, embedded privately in `libs/D4Lib`, CENTER of UIParent
  from `libs/D4Lib/UI/D4UIWindow.lua`): `TrainerSpellsSettings` (`core/Settings.lua`),
  `TrainerSpellsWhatsNew` (`core/Settings.lua`, opens by itself after an update),
  `TrainerSpellsBeastDetailFrame` and `TrainerSpellsBeastAbilityFrame` (`ui/HunterBeasts.lua`).
- Plain frames: `TrainerSpellsExportFrame` (`core/Export.lua`, `CENTER 0,0`),
  `TrainerSpellsPriceScanFrame` (`CENTER 0,0`) and `TrainerSpellsPetPriceScanFrame`
  (`CENTER 40,-40`) (`core/PriceScan.lua`), `D4AtlasViewerFrame` (`/atlasviewer`,
  `libs/D4Lib/D4AtlasViewer.lua`, `CENTER 0,0`).
- Each moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned. None of them
  saves a position. Windows built on first use are picked up by the next refresh.

## What it leaves alone

- A dragged window, and a D4 window the player resized (the resize grip re-anchors it by its
  top-left corner).
- The class list and profession panels, which sit inside the spell book and the profession window
  (`ui/Spellbook.lua`, `ui/Profession.lua`), and the helper frames around them.
- The D4Lib profiler window `TrainerSpellsProfiler` (`libs/D4Lib/D4Profiler.lua`): it saves its
  position on hide and while shown, so a moved spot would be kept as the player's.
- The fallback waypoint arrow `D4WaypointArrow` (`libs/D4Lib/D4Waypoints.lua`): re-anchored every
  0.02 s at UIParent's centre with an offset from the camera, which a default spot cannot describe.
- Menus and tooltips. D4Lib flips its submenus by `UIParent:GetWidth()` (`libs/D4Lib/D4Menus.lua`)
  and the DaylightUI side panel by `UIParent:GetRight()` (`ui/DaylightUI.lua`), so near the game
  monitor's right edge they open onto the next monitor.
- `D4AtlasViewerFrame` is a D4Lib name: other addons that embed D4Lib create the same frame. The
  bridge only moves it while TrainerSpells is loaded.

## Diagnostics

`/offhand diag` shows `TrainerSpellsAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/d4kir92/TrainerSpells commit d8cac09 (version 1.2.7),
  Forever code path (`TrainerSpells_Camelot.toc`, Interface 16001). Not run in a live client.
- Automated tests pass (tests/bridge-trainerspells.lua). Live Forever QA is pending.
