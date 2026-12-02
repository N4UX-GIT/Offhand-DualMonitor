# Built-in What's Training? Bridge

Built-in Offhand bridge (`Bridges/WhatsTraining/Bridge.lua`) for **What's Training?**. Its
`/wt` training window, settings window and Train All confirmation open on UIParent's centre
or top, which with Offhand is the seam between monitors. The bridge moves them to the game
monitor. It is inert (no frame, hook or timer) unless What's Training? (folder
`WhatsTraining`) is loaded on the Forever client.

## What it does

- `WhatsTrainingFloatingFrame` (training window, `CENTER 0,0` until the player drags it),
  `WhatsTrainingSettings` (`CENTER 0,0`) and `WhatsTrainingTrainAllConfirmation`
  (`TOP 0,-135`).
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A dragged window, including a training window restored from `WT_FloatingFramePoint`.
- Frames that hang off the spell book, trainer and profession windows; tooltips; the
  LibDBIcon minimap button.
- Two side choices made against the whole spanned width: the rank compare tooltip
  (`Compare.lua`, `GetScreenWidth`) and Forever menu submenus (`Forever/Menu.lua`,
  `UIParent:GetRight`). Near the game monitor's right edge they open onto the next monitor.

## Diagnostics

`/offhand diag` shows `WhatsTrainingAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/fusionpit/WhatsTraining commit 59763c2 (toc version
  `@project-version@`), Forever code path (`Forever\Forever.xml`, load type camelot).
- Automated tests pass (tests/bridge-whatstraining.lua). Live Forever QA is pending.
