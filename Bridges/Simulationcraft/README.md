# Built-in Simulationcraft Bridge

Built-in Offhand bridge (`Bridges/Simulationcraft/Bridge.lua`) that keeps Simulationcraft's
export window on Offhand's game monitor. With Offhand, UIParent spans every monitor, so the
window's factory default spot (UIParent's centre) is the seam between monitors. The bridge is
inert (no frame, hook, timer or global) unless Simulationcraft is loaded on the Forever client.

## What it does

- **Export window:** `SimcFrame`, created by the first `/simc` and placed from the profile,
  whose factory default is `CENTER -> UIParent CENTER 0,0` (`core.lua`). While it sits at
  that default (or where the bridge last put it), the bridge moves it to the centre of the
  game rectangle. Unspanned, it goes back to Simulationcraft's own default.

## What it leaves alone

- A window the player dragged somewhere else.
- A saved spot. Simulationcraft saves the window's first anchor on every mouse up over it
  (`core.lua`), a plain click included, so a window clicked while the bridge holds it comes
  back at the next login at those moved offsets. That spot is no longer the default and is
  left alone, even if the game monitor changes later.
- The LibDBIcon minimap button.

## Diagnostics

`/offhand diag` shows `SimulationcraftAnchors=<moved>/<total>`: how many of the bridged
frames are currently moved, out of how many the bridge knows.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Simulationcraft 12.1.5-05 (`## Interface: 120100, 120105, 16001`),
  github.com/simulationcraft/simc-addon commit d0f2255 (`core.lua`).
- Automated tests pass (tests/bridge-simulationcraft.lua). Live Forever QA is pending.
