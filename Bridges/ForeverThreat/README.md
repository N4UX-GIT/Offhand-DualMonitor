# Built-in ForeverThreat Bridge

> **Untested in game.** This bridge was written from source only and has never run in a live
> client. The source read is the GitHub repository github.com/foxfair/forever-threat-meter,
> whose author (Foxfair, also the toc's `## Author`) is not the author CurseForge lists for
> "ForeverThreat - Threat Meter", so it may not be the build CurseForge ships. The bridge only
> moves a frame that exists under the expected name and still has exactly the expected default
> anchor; anything else is left untouched.

Built-in Offhand bridge (`Bridges/ForeverThreat/Bridge.lua`) for **ForeverThreat**. Its
threat meter opens 250 right of UIParent's centre and its error dump window at the centre,
which with Offhand is the inner edge of the far monitor and the seam between monitors. The
bridge moves them to the game monitor. It is inert (no frame, hook or timer) unless
ForeverThreat (folder `ForeverThreat`) is loaded on the Forever client.

## What it does

- `ForeverThreatFrame` (the meter, `CENTER 250,-50`) and `ForeverThreatErrorFrame` (the error
  and debug dump window, `CENTER 0,0`).
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.
- The meter's position is saved only by its own `OnDragStop` (`ForeverThreatDB.point`,
  `relativePoint`, `x`, `y`) and restored at `ADDON_LOADED`; a first run seeds the default
  `CENTER 250,-50`. A meter the bridge moved is therefore never saved as the player's choice.

## What it leaves alone

- A dragged meter, including one restored from `ForeverThreatDB` at another spot, and a
  dragged dump window.
- The bars (children of the meter) and the Blizzard options category.

## Diagnostics

`/offhand diag` shows `ForeverThreatAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/foxfair/forever-threat-meter commit 2a98b50 (2026-11-15), toc
  version 1.3.3, Interface 16001, `## X-Curse-Project-ID: 1742475` (not checked against the
  CurseForge project). Read from source and not run in a live client.
- Automated tests pass (tests/bridge-foreverthreat.lua). Live Forever QA is pending.
