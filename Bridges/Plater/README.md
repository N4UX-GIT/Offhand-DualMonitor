# Built-in Plater Bridge

Built-in Offhand bridge (`Bridges/Plater/Bridge.lua`) that keeps Plater's own
UIParent windows on Offhand's game monitor. Plater's nameplates and personal
resource bar live on nameplate frames, but three of its windows sit at
UIParent's centre or top left corner: under a span, the seam between monitors
or the leftmost monitor. The bridge is inert (no frame, hook, timer or global)
unless Plater is loaded on the Forever client.

## What it does

- `PlaterExportingProfileAlert` and `PlaterPerformanceProfilingResultPanel`,
  default `CENTER -> UIParent CENTER 0,0`.
- `PlaterColorPreview` (colour palette), default `TOPLEFT -> UIParent TOPLEFT 0,0`.
- While a frame sits at that default (or where the bridge last put it), it is
  moved to the same spot of the game rectangle; unspanned, it goes back.

## What it leaves alone

- A panel the player dragged somewhere else.
- The options window and import, script, help and URL dialogs (DetailsFramework
  `DF:CreateSimplePanel`, a library window) and the AceConfigDialog page.
- The personal bar position guide (`PlaterPersonalBarLocation`), sized from
  `GetScreenWidth()` and placed from `GetScreenHeight()` while a slider moves.

## Diagnostics

`/offhand diag` shows `PlaterAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Plater commit e7fab90 of github.com/Tercioo/Plater-Nameplates.
- Automated tests pass (tests/bridge-plater.lua). Live Forever QA is pending.
