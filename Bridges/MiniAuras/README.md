# Built-in MiniAuras Bridge

Built-in Offhand bridge (`Bridges/MiniAuras/Bridge.lua`) that keeps MiniAuras'
(formerly MiniCC) displays and windows, at UIParent's top centre or centre (the
seam under a span), on the game monitor. It is inert (no frame, hook, timer or
global) unless MiniAuras is loaded on the Forever client.

## What it does

- **Named windows**, `CENTER -> UIParent CENTER 0,0`: `MiniAurasConfigFrame`,
  `MiniAurasIconSelector`, `MiniAurasAddonUrlWindow`, `MiniAurasAuraIOWindow`,
  `MiniAurasProfileIOWindow`, `MiniAurasTexturePicker`; the healer in CC
  warning `MiniAurasHealerContainer`, `CENTER -> UIParent TOP 0,-220`.
- **Displays named with a running number** (`MiniAuras_Container_<n>`,
  `MiniAurasPersonalAura<id>`), looked for among UIParent's children 1 s after
  a loading screen or zone change, when the options window closes and on
  non-tick refreshes, at a factory anchor: alerts `CENTER -> TOP 0,-150` (split
  `-220,-150`, `220,-150`), kicks `CENTER -> CENTER 0,-200`, aura groups `0,80`, `0,220`.
- Each, at its default or last bridged spot, moves to the game rectangle; unspanned, back.

## What it leaves alone

- Displays dragged in test mode, or on unit frames or nameplates; the unnamed
  ally kick tracker (`TOP -> CENTER -620,160`, Dungeons only); the test mode
  party frames (run time spot); StaticPopups; the `MiniCC` import shim folder.

## Diagnostics

`/offhand diag` shows `MiniAurasAnchors=<moved>/<total> MiniAurasDisplays=<found>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against MiniAuras 5.46.1 (commit a8a59b9 of github.com/Verubato/mini-auras).
- Automated tests pass (tests/bridge-miniauras.lua). Live Forever QA is pending.
