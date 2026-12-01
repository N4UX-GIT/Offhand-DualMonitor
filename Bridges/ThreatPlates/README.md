# Built-in Threat Plates Bridge

Built-in Offhand bridge (`Bridges/ThreatPlates/Bridge.lua`) that keeps Threat
Plates' startup warning about a second nameplate addon on Offhand's game
monitor: it sits at UIParent's top centre, the seam between monitors under a
span. The bridge is inert (no frame, hook, timer or global) unless Threat
Plates (`TidyPlates_ThreatPlates`) is loaded on the Forever client.

## What it does

- **Incompatible addon warning:** the unnamed dialog of `Addon.lua`
  `ShowIncompatibleAddonDialog`, default `TOP -> UIParent TOP 0,-135`, found
  among UIParent's children (unnamed, `DIALOG` strata, 320 wide, text holding
  "Threat Plates Warning") at the load refresh and the next refresh that is not
  a tick, never from a tick. While it sits at that default (or where the bridge
  last put it), it moves to the top centre of the game rectangle; unspanned, it
  goes back.

## What it leaves alone

- A warning anywhere else, any other dialog, and a warning made after those
  two searches (Threat Plates shows it while it initializes, before bridges load).
- Library windows: AceConfigDialog options, the AceGUI `Frame` profile
  import/export window and the AceGUI `Window` script editor; StaticPopups (core).

## Diagnostics

`/offhand diag` shows `ThreatPlatesAnchors=<moved>/<total>` and
`ThreatPlatesWarning=found` once the warning was found (`-` before).

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Threat Plates commit ee2854c of github.com/Backupiseasy/ThreatPlates.
- Automated tests pass (tests/bridge-threatplates.lua). Live Forever QA is pending.
