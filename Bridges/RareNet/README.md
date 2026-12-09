# Built-in RareNet Bridge

Built-in Offhand bridge (`Bridges/RareNet/Bridge.lua`) for **RareNet**. Its sighting alert,
nameplate prompt, options and database windows open on UIParent's centre or top, which with
Offhand is the seam between monitors, and its sightings list on the top right corner of the
whole span. The bridge moves them to the game monitor. It is inert (no frame, hook or timer)
unless RareNet (folder `RareNet`) is loaded on the Forever client.

## What it does

- `RareNetBanner` (alert banner, `TOP 0,-110`), `RareNetAskFrame` (nameplate prompt,
  `TOP 0,-160`), `RareNetOptions` (`CENTER 0,0`), `RareNetDatabase` (`CENTER 0,0`) and
  `RareNetFrame` (sightings list, `TOPRIGHT -220,-200`).
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.
  "Reset positions" puts the options window and the sightings list back on their defaults; the
  next refresh moves them again.
- The banner, the prompt and the two windows are built on first use and shown in the same
  call, so their first appearance in a session is at the addon's own spot until the next
  refresh (half a second); RareNet has no global function to hook.

## What it leaves alone

- A dragged window (RareNet saves no position).
- The model preview (hangs under the tooltip), the minimap button and pins, the world map pins.

## Diagnostics

`/offhand diag` shows `RareNetAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/Zyra-V21/wow-rarenet commit 0226f54 (RareNet 0.8.2,
  Interface 16001). Not run in a live client.
- Automated tests pass (tests/bridge-rarenet.lua). Live Forever QA is pending.
