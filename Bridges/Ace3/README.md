# Built-in Ace3 Bridge

Built-in Offhand bridge (`Bridges/Ace3/Bridge.lua`) for the embedded **AceGUI-3.0**
library. Its `Frame` and `Window` containers (AceConfigDialog-3.0 options windows,
and windows addons build themselves) open centred on UIParent, which with Offhand
is the seam between monitors. The bridge registers on the Forever client only and,
until LibStub has AceGUI, creates no frame and installs no hook.

## What it does

- **AceGUI windows:** a post-hook on `AceGUI:RegisterAsContainer` gives each new
  `Frame` or `Window` the spot `CENTER -> UIParent CENTER 0,0` (`AceGUI Frame <n>`,
  `AceGUI Window <n>`). While at that centre it moves to the centre of the game
  rectangle, as it shows and on refresh, also when a pooled widget is reused.
- **AceConfigDialog:** non-tick refreshes add its `OpenFrames` and its confirm `popup`
  (`CENTER -> UIParent CENTER 0,0`, label `AceConfigDialog popup`).
- **Library upgrades:** a newer copy redefines `RegisterAsContainer`; the next non-tick
  refresh hooks it again. Unspanned, moved frames go back to the centre.

## What it leaves alone

- Dragged or resized windows (two anchors, `TOP` and `LEFT`) and every other container type.
- Pre-existing AceGUI windows not in `OpenFrames`: picked up only after a UI reload in which
  Offhand loads first, or never. `## OptionalDeps:` addons load first but build windows on
  first open, after the hook, so this is rare (built during an earlier load or an upgrade).

## Diagnostics

`Ace3Anchors=<moved>/<total> Ace3Lib=<minor>` (`Ace3Lib=-` while AceGUI is not loaded).

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against AceGUI-3.0 minor 41 (Frame 30, Window 8) and AceConfigDialog-3.0 minor 94, embedded in ThreatClassic2.
- Automated tests pass (tests/bridge-ace3.lua). Live Forever QA is pending.
