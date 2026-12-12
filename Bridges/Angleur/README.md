# Built-in Angleur Bridge

Built-in Offhand bridge (`Bridges/Angleur/Bridge.lua`) for **Angleur**. Its status button,
Advanced Angling window and three small dialogs open on UIParent's centre, which with Offhand
is the seam between monitors, and its config panel opens 500 from UIParent's left edge, on the
leftmost monitor. The bridge moves them to the game monitor. It is inert (no frame, hook or
timer) unless Angleur (folder `Angleur`) is loaded on the Forever client.

## What it does

- `Angleur_Visual` (status button, `CENTER 0,0` until the player drags it),
  `Angleur_AdvancedAnglingPanel` (`CENTER 0,0`), `Angleur_PlaterFrame` (Plater notice,
  `CENTER 0,40`), `Angleur_HelpTip_CloseWarning` and `Angleur_RedoTutorial_WarningFrame`
  (tutorial warnings, `CENTER 0,100`).
- `Angleur_ConfigPanel` (`CENTER` on UIParent's `LEFT`, `500,100`): it goes 500 from the game
  rectangle's left edge, 100 above its middle. When the game monitor is the leftmost one that
  is where Angleur already puts it, and the bridge leaves it there.
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A dragged status button, including one restored from `AngleurConfig.visualLocation`, and
  the status button parked beside a config control by the tutorial or the return button.
- The config panel while it hangs under the Settings button of the AddOns tab.
- The weapon swap overlays (secure buttons that copy the status button's and the minimap
  button's rectangle), the tutorial tip and everything parented to the config panel,
  tooltips, the LibDBIcon minimap button.
- Files Angleur's Forever toc does not load (the retail-only void scan, patient chest and
  bobber scanner frames).

## Diagnostics

`/offhand diag` shows `AngleurAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/LegolandoBloom/Angleur branch `release`, commit 5bc3f0cc (toc
  version `Angleur Forever @project-version@`), Forever code path (`Angleur_Camelot.toc`).
  Read from source only; not run in a live client.
- Automated tests pass (tests/bridge-angleur.lua). Live Forever QA is pending.
