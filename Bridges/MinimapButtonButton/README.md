# Built-in MinimapButtonButton Bridge

Built-in Offhand bridge (`Bridges/MinimapButtonButton/Bridge.lua`) that keeps
MinimapButtonButton's collector button on Offhand's game monitor. With Offhand,
UIParent spans every monitor, so the button's default spot (UIParent's centre)
is the seam between monitors. The bridge is inert (no frame, hook, timer or
global) unless MinimapButtonButton is loaded on the Forever client.

## What it does

- **Collector button:** `MinimapButtonButtonButton`, default
  `CENTER -> UIParent CENTER 0,0` (first run and `/mbb reset`). Moved to the
  centre of the game rectangle, with the offset converted to the button's own
  scale setting. The button list hangs off the button and follows it.
- When Offhand is not spanned, a moved button goes back to the default.

## What it leaves alone

- A button the player dragged (MinimapButtonButton saves it in
  `options.position` with the anchor the drag left behind).
- The collected minimap buttons, which live inside the button list.
- The Blizzard Settings page, which Offhand's core handles.

## Diagnostics

`/offhand diag` shows `MinimapButtonButtonAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against MinimapButtonButton 1.24.18 (`## Interface-Forever: 16001`),
  commit `35100b6` of github.com/syndenbock/MinimapButtonButton
  (`Logic/Main.lua`, `Layouts/Gridlayouts.lua`, `Settings/SettingsMenu.lua`).
- Automated tests pass (tests/bridge-minimapbuttonbutton.lua). Live Forever QA is pending.
