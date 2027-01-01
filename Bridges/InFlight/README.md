# Built-in InFlight Bridge

Built-in Offhand bridge (`Bridges/InFlight/Bridge.lua`) for **InFlight Taxi Timer**. Its
flight timer bar opens on UIParent's top centre, which with Offhand is the seam between
monitors. The bridge moves it to the game monitor. It is inert (no frame, hook or timer)
unless InFlight (folder `InFlight`) is loaded on the Forever client.

## What it does

- `InFlightBar` (the flight timer bar, `TOP 0,-36` on a fresh install, `BOTTOM` on `TOP`
  `0,-170` in profiles carried over from older InFlight versions).
- It moves to the same spot of the game rectangle while still at one of those defaults (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.
- InFlight puts the bar back on the profile's anchor on a profile change and from its Edit
  Mode integration (`ApplyBarPosition`), so the bridge fits it again at once after each of
  those.

## What it leaves alone

- A bar the player Shift-dragged or placed in Edit Mode: it is at other offsets.
- The settings menu, the settings page and the export popup (Blizzard menus, settings and
  StaticPopup, handled by core).

## Known limits

- The bar is created on the first flight or preview and shown at once; it stays on the seam
  until the next refresh (up to half a second) that first time.
- How LibLayoutSettings-1.0 drives the bar while Edit Mode is open was not read (the library is
  not in the InFlight repository). If it stores the bar's live anchor for a layout, the moved
  spot could be saved as the player's own.

## Diagnostics

`/offhand diag` shows `InFlightAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against InFlight Taxi Timer 12.1.006 (github.com/LudiusMaximus/InFlight
  commit 09fec90, 2026-12-27; toc version is the packager placeholder). Not run in a live
  client.
- Automated tests pass (tests/bridge-inflight.lua). Live Forever QA is pending.
