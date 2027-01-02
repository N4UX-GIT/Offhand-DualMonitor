# Built-in DoesItDiePlus Bridge

Built-in Offhand bridge (`Bridges/DoesItDiePlus/Bridge.lua`) for **DoesItDiePlus** (addon folder
`UsefulPlatesAndTooltips`). Its settings window, confirmation box, colour dialog, learned tick
viewer and preset picker open on UIParent's centre, which with Offhand is the seam between monitors. The bridge moves
them to the game monitor. It is inert (no frame, hook or timer) unless the folder
`UsefulPlatesAndTooltips` is loaded on the Forever client.

## What it does

- `UsefulPlatesAndTooltipsSettings` (`Core/Settings.lua`, `/upt`, `CENTER 0,0` until the player
  drags it), `UsefulPlatesAndTooltipsConfirm` (`Core/UI.lua` `UI.Confirm`, `CENTER 0,30`),
  `UsefulPlatesAndTooltipsColorPicker` (`Core/Looks.lua`, `CENTER 0,30`, used in Gamepad Mode or
  when `ColorPickerFrame` is missing) and `UsefulPlatesAndTooltipsTickViewer`
  (`Modules/DoTInfo/TickViewer.lua`, `CENTER 0,0`, anchored again before every open).
- `UsefulPlatesAndTooltipsPresetPicker` (`Core/Presets.lua` `createPicker`, `CENTER 0,0` once at
  creation; draggable, the drag is not saved). It opens by itself once after login for a player who
  has not seen it yet, and again from `/upt preset` and the Presets buttons in the settings.
- Each moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned. All five are
  built on first use and picked up by the next refresh or as they show.

## What it leaves alone

- A dragged window, including a settings window restored from the spot it saved after a drag.
- The dim click catchers behind the confirmation box and the colour dialog (`Core/UI.lua`,
  `Core/Looks.lua`): unnamed full-screen buttons that dismiss the box on a click anywhere, like
  the click catchers other bridges leave full-screen. They still dim every monitor.
- The kill icons and execute icon on the target frame (`Modules/DoTInfo`,
  `Modules/CastPrediction`).
- The Hunter range HUD in screen mode (`Modules/HunterRangeFinder/HunterRangeFinder.lua`) and the
  frame picker's hint label (`Core/Frames.lua`): unnamed local frames that nothing reaches.
- The drop-down list and the nameplate, unit frame and action bar widgets.

## Diagnostics

`/offhand diag` shows `DoesItDiePlusAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/Ironship/UsefulPlatesAndTooltips commit aa6ba9a (version
  0.9.175), Forever code path (`UsefulPlatesAndTooltips.toc`, Interface 16001). Not run in a live
  client.
- Automated tests pass (tests/bridge-doesitdieplus.lua). Live Forever QA is pending.
