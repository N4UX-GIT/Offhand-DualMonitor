# Built-in ALL THE THINGS Bridge

Built-in Offhand bridge (`Bridges/AllTheThings/Bridge.lua`) for **ALL THE THINGS**. ATT
opens its list windows at UIParent's centre and its mini list in UIParent's bottom right
corner, which with Offhand are the seam between monitors and the far monitor. The bridge
moves them to the same spots of the game monitor. It is inert (no frame, hook or timer)
unless ATT is loaded on the Forever client.

## What it does

- **List windows** (`ATTWindow<suffix>`): `ATTWindowPrime` (`CENTER 0,20`),
  `ATTWindowMiniList` and `ATTWindowLocal List` (`BOTTOMRIGHT 0,0`), and every other list
  window, popouts included, at its definition's `Defaults` or `CENTER 0,0`. Windows built
  later are found through ATT's own `OnWindowCreated` event.
- **Settings window and copy box:** `ATTSettingsWindow` and `ATTEditBox` (`CENTER`).
- **Recorded spots:** ATT records a window's offsets on hide, after a drag and at logout.
  While the bridge holds the window it records ATT's default offsets instead, so the next
  login follows the current game monitor.

## What it leaves alone

- Windows the player dragged, and windows docked to the auction house or a profession
  window (`movable = false`); the minimap button and the Blizzard Settings entry.
- Row tooltips: ATT picks their side from half of `UIParent:GetWidth()` in a local handler.

## Diagnostics

`AllTheThingsAnchors=<moved>/<total>` and `AllTheThingsSaves=<records kept>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek). Read against github.com/ATTWoWAddon/AllTheThings
  commit 48302f58 (one toc that lists interface 16001), window code only.
- Automated tests pass (tests/bridge-allthethings.lua). Live Forever QA is pending.
