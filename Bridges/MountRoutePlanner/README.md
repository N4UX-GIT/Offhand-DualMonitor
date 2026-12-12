# Built-in Mount Route Planner Bridge

Built-in Offhand bridge (`Bridges/MountRoutePlanner/Bridge.lua`) for **Mount Route Planner**.
Its route window, wrong-difficulty warning, nearby-source alert popup, changelog window and
update sources window open on UIParent's centre or top, which with Offhand is the seam between
monitors. The bridge moves them to the game monitor. It is inert (no frame, hook or timer)
unless Mount Route Planner (folder `MountRoutePlanner`) is loaded on the Forever client.

## What it does

- The route window (`CENTER 0,0`), the wrong-difficulty warning (`TOP 0,-150`), the alert
  popup (`TOP 0,-80` until the player drags it) and the changelog window (`CENTER 0,0`). They
  have no global name; the bridge reaches them through the addon's public table
  `MRP_API.Frames` (`MainFrame`, `WarningFrame`, `AlertFrame`, `ChangelogFrame`), and does
  nothing for one that is not there.
- `MRPUpdateSourcesFrame` (update sources window, `CENTER 0,0`).
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A dragged window, including an alert popup restored from a dragged `MRP_Settings.alertPopup*`
  spot. The popup's spot is saved only by a real drag or, as the defaults, by its reset
  button, so a popup the bridge moved is never recorded.
- The settings category frames (placed by the Settings window), the minimap button and the
  minimap and world map pins. The `MountRoutePlannerData` folder holds data only.

## Diagnostics

`/offhand diag` shows `MountRoutePlannerAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/Deathwing/mount-route-planner commit 23388957 (toc version `v2.7.1`),
  one toc for every flavour including Forever (16001). Read from source only; not run in a
  live client.
- Automated tests pass (tests/bridge-mountrouteplanner.lua). Live Forever QA is pending.
