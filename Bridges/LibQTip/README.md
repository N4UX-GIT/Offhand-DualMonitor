# Built-in LibQTip Bridge

Bridge for **LibQTip-1.0** (embedded by Decursive, SilverDragon and many data
broker addons), whose tooltips pick their side from the whole screen: with
Offhand a tooltip opened near the game monitor's inner edge spills across the
seam or onto the next monitor. It registers on the Forever client only and stays
inert (no frame or hook) until LibStub has LibQTip-1.0.

## What it does

- **Tooltips across the seam:** `lib:Acquire` is post-hooked; the tooltip is read
  from `lib.activeTooltips[key]`, where Acquire stores it. Each tooltip frame gets
  one `OnShow` hook that calls `Offhand.API.QueuePopupBounds(tooltip, nil, nil, true)`:
  Offhand moves it onto the game monitor one frame later, only when the pointer
  is on the game monitor and the tooltip crosses an edge of the game rectangle.
  A tooltip already shown when first seen is queued once at that moment.
- Released tooltips are recycled as the same frame, so the hook stays per frame.
  Tooltips acquired before the hook are found by a sweep of `activeTooltips` on
  non-tick refreshes.
- A newer copy of the library (a higher minor version) is hooked again on the next
  non-tick refresh.

## What it leaves alone

Where a tooltip is anchored (`SmartAnchorTo` and the addon's own anchors are not
replaced), a tooltip opened from another monitor, and everything while Offhand is
not spanned or in combat (decided by Offhand core).

## Diagnostics

`LibQTipLib=<minor or -> LibQTipTooltips=<frames hooked> LibQTipQueued=<queued shows>`

## Origin and evidence

Contributed by Kintrok (@DCtheGeek). The Forever top 100 sources list LibQTip-1.0
in Decursive's and SilverDragon's `embeds.xml` but do not include the file, so
`lib:Acquire`, `AcquireTooltip`, `ReleaseTooltip`, `activeTooltips` and
`SmartAnchorTo` were read in the copy RareScanner ships (`LibQTip-1.0.lua`, minor
49, registered under its own major `LibQTip-1.0RS`, which this bridge does not look
up). Automated tests pass (tests/bridge-libqtip.lua). Live Forever QA is pending.
