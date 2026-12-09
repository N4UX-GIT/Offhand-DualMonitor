# Built-in DoesItDie Bridge

Built-in Offhand bridge (`Bridges/DoesItDie/Bridge.lua`) for **DoesItDie**. Its options window and
learned tick viewer open on UIParent's centre, which with Offhand is the seam between monitors. The
bridge moves them to the game monitor. It is inert (no frame, hook or timer) unless DoesItDie
(folder `DoesItDie`) is loaded on the Forever client.

## What it does

- `DoesItDieOptions` (`Options.lua` `createWindow`, `/did`, `CENTER 0,0`, movable, position not
  saved) and `DoesItDieLearnedTicks` (`Options.lua` `toggleTickViewer`, anchored `CENTER 0,0`
  again before every open while the options window is closed).
- Each moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A dragged window, and a tick viewer centred on the options window (it follows that window).
- The kill icon `DoesItDieSkull` (`Display.lua`): its UIParent anchor is only the fallback behind
  `TargetFrame`. The damage marker and execute icon on the target frame.
- The frame picker's hint label at UIParent's `TOP 0,-120` (`Frames.lua`): a font string on an
  unnamed local frame that nothing reaches. It still shows on the seam while picking a frame.
- The options drop-down list and the focus host (`Focus.lua`, an empty frame that fills UIParent).

## Diagnostics

`/offhand diag` shows `DoesItDieAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/swirllyman/DoesItDie commit 7b310ba (tag v1.0.0, toc version
  `@project-version@`, Interface 16001; the addon is the `DoesItDie` folder of the repository).
  Not run in a live client.
- Automated tests pass (tests/bridge-doesitdie.lua). Live Forever QA is pending.
