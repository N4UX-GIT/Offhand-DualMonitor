# Built-in Leatrix Bridge

Built-in Offhand bridge for **Leatrix Maps**, **Leatrix Plus** and **Leatrix
Sounds**. `Settings.lua` holds the Leatrix parts of `Core/CanvasAddonEscape.lua`,
and `Maps.lua` the Leatrix Maps world map facts and the coordinate label
refresh of `Core/CanvasMapPresentation.lua`. The configuration windows keep
their own geometry and visibility.

## What it does

- The addons' configuration panels are anonymous roots with random names: an
  `F` and sixteen letters or digits, on the `FULLSCREEN_DIALOG` strata, created
  by the addon's own main file (`Leatrix_Maps.lua`, `Leatrix_Plus.lua`,
  `Leatrix_Sounds.lua`). A panel of the vendor's own shape is a settings window
  that Escape leaves open while it is on the workspace; any other such root,
  and the help and report panels, keep closing with Escape.
- Close buttons: the Sounds panel's `cb`; a Maps or Plus panel's `c`, else its
  helper-made X buttons (30 by 30, at its top-right corner, created by the same
  main file), from its direct children only.
- Leatrix Maps normally positions and scales the World Map. On Forever build
  71139 with Leatrix Maps 1.60.38, players can give Offhand control of the
  windowed map. Select **Use Offhand map controls** in Offhand, turn off
  **Unlock map frame** and **Scale the map** in `/ltm`, then reload. Offhand
  uses the same placement and scaling controls as the compact Blizzard map.
  The choice takes effect at UI load and leaves Leatrix's saved position and
  scale available for players who return to its controls.
- After a live span, the Blizzard coordinate labels Leatrix Maps configured
  (and the anonymous coordinate frames of older Leatrix branches) get their own
  font re-applied, so they match the final UI scale without a `/reload`.
- The compatibility report keeps `LeatrixMaps=loaded`/`absent` and
  `CoordinateFontRefresh=<count>`; off Forever the World Map card describes
  Leatrix Maps (`COMPAT_LEATRIX`) while it is loaded.

## How core reaches it

- `data.windows`: the panel name pattern, owners `Leatrix_Maps`,
  `Leatrix_Plus` and `Leatrix_Sounds`.
- `IdentifyWindow(frame, name, source)`, `GetWindowCloseButtons(frame, owner)`.
- `data.catalogs`: the three catalogs (slash openers named after the folders,
  and the Leatrix Maps world map entry).
- `Maps.lua` data: `map.owner`, `map.configurationOwner`, `map.coordinateFonts`, `map.fade` and
  `map.integration` entries and the `compact` and `compat.map` diagnostics
  segments; its `mapProvider` (owner `LeatrixMaps`, `RefreshCoordinateFonts`)
  and settings contributions for `mapDescription` and `map` join the bridge object.

It registers on every client (id `Leatrix`) and reads the addons when asked.

## Evidence

The settings-window and provider regression suites include
`tests/forever-addon-settings-escape.lua`, `tests/forever-addon-window-timing.lua`,
`tests/escape-and-bags.lua`, `tests/canvas-compatibility.lua` and
`tests/bridges-contract.lua`. See the [Forever map QA record](../../docs/FOREVER-MAP-QA-20261130.md)
for the client, addon versions and interactions covered in-game.
