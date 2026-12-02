# Built-in Cooldown Manager Centered Bridge

Built-in Offhand bridge (`Bridges/CooldownManagerCentered/Bridge.lua`) that
keeps Cooldown Manager Centered's custom trackers and buff containers, at
UIParent's centre out of the box (the seam under a span), on Offhand's game
monitor. It is inert (no frame, hook, timer or global) unless Cooldown Manager
Centered is loaded on the Forever client.

## What it does

- **Custom trackers** `CMCTracker1` to `CMCTracker10`, `CENTER -> UIParent CENTER 0,200`.
- **Buff containers** `CMCBuffContainer1` to `10`, `CENTER -> UIParent CENTER 0,-150`.
- One at that default (or where the bridge last put it) is moved to the same
  spot of the game rectangle; unspanned, it goes back. A tracker holding secure
  buttons is only moved out of combat.

## What it leaves alone

- Frames dragged in Edit Mode or tied to another frame with the addon's
  anchoring (with "lock horizontal" a drag saves `x = 0`, the seam).
- Blizzard's cooldown viewers (Edit Mode, Offhand core), the WilduSettingsLib
  options window (a library window), the invisible aura tracking sensor
  (`SetAllPoints(UIParent)`) and StaticPopups (core).

## Diagnostics

`/offhand diag` shows `CooldownManagerCenteredAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Cooldown Manager Centered 6.0.0 (`CooldownManagerCentered-v6.0.0-forever.zip`,
  release v2026.12.01.05.17 of github.com/andi-74/cooldownmanagercentered-mirror).
- Automated tests pass (tests/bridge-cooldownmanagercentered.lua). Live Forever QA is pending.
