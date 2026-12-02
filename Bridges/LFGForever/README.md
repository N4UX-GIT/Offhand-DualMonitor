# Built-in LFG Forever Bridge

Built-in Offhand bridge (`Bridges/LFGForever/Bridge.lua`) that opens LFG
Forever's group browser on Offhand's game monitor. With Offhand, UIParent spans
every monitor, so the browser's default spot (UIParent's centre) is the seam
between two monitors. The bridge is inert (no frame, hook, timer or global)
unless LFG Forever is loaded on the Forever client.

## What it does

- **Group browser:** `LFGForeverFrame`, default `CENTER -> UIParent CENTER 0,0`
  (`UI.lua` CreateUI, also `/lfg reset` in `Core.lua`). While it sits at that
  default (or where the bridge last put it), the bridge moves it to the centre
  of the game rectangle. The browser is built on first open and picked up by
  the next refresh. When Offhand is not spanned it goes back to LFG Forever's
  own default.

## What it leaves alone

- A browser the player dragged. LFG Forever saves the anchor only on drag and
  restores it at the next login, so a dragged spot is never touched.
- The minimap button (on the minimap), its MenuUtil context menus and the
  GameTooltip tooltips.

## Diagnostics

`/offhand diag` shows `LFGForeverAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against LFG Forever 1.1.0 (commit `fc5128f`, `## Interface: 16001`) from
  github.com/Digitl-Alchemyst/lfg-forever (`UI.lua`, `Core.lua`, `Minimap.lua`).
- Automated tests pass (tests/bridge-lfgforever.lua). Live Forever QA is pending.
