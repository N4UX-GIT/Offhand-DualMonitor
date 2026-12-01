# Built-in ThreatClassic2 Bridge

Built-in Offhand bridge (`Bridges/ThreatClassic2/Bridge.lua`) that keeps ThreatClassic2's threat meter
and its aggro warning flash on Offhand's game monitor. With Offhand, UIParent spans every monitor: the
meter's default corner can be off the game monitor, and the flash fills every monitor. The bridge is
inert (no frame, hook, timer or global) unless ThreatClassic2 is loaded on the Forever client.

## What it does

- **Threat meter:** `ThreatClassic2BarFrame`, default `TOPLEFT -> UIParent TOPLEFT 50,-200`
  (`config.lua`, applied by `core.lua`). Moved to the same corner of the game rectangle (no change
  while the game rectangle is the leftmost, top monitor).
- **Warning flash:** `Tc2FlashFrame` and its texture, both `SetAllPoints(UIParent)` (`core.lua`
  FlashScreen, made on the first warning). The frame is fitted to the game rectangle and the texture
  to the frame (`Shared.NewRectFitter`), as it shows and on refreshes; anchors are only rewritten
  when they differ.
- When Offhand is not spanned, the meter goes back to its default and the flash gets
  ThreatClassic2's own `SetAllPoints(UIParent)` back.

## What it leaves alone

- A meter the player dragged (ThreatClassic2 saves its dragged offsets itself), a flash frame that
  does not fill UIParent.
- The position sliders (range from `GetScreenWidth()` in `core.lua`). The options (AceConfigDialog, Blizzard settings panel) and the header's MenuUtil context menu.

## Diagnostics

`/offhand diag` shows `ThreatClassic2Anchors=<moved>/<total> ThreatClassic2Flash=<none|default|fitted>
ThreatClassic2FlashFits=<n>` (how many times the flash anchors were rewritten, to the game rectangle
or back).

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against ThreatClassic2 v2.80 (`## Interface: 11509, 16001, ...`), github.com/dfherr/ThreatClassic2
  commit ed3426e.
- Automated tests pass (tests/bridge-threatclassic2.lua). Live Forever QA is pending.
