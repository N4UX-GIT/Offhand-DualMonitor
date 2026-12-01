# Built-in LibWindow Bridge

Bridge for **LibWindow-1.1** (embedded by RCLootCouncil, SilverDragon and others),
which places windows against UIParent's full size: with Offhand a window at its
stored or default spot often lies across the seam. It registers on the Forever
client only and stays inert (no frame or hook) until LibStub has LibWindow-1.1.

## What it does

- **Windows across the seam:** each window registered with `RegisterConfig` whose
  parent is UIParent gets a spot equal to the anchor `RestorePosition` gives it
  (`CENTER 0,0` while nothing is stored), re-read from the saved data on every
  sweep. Only a window across an edge of the game rectangle moves, to the same spot
  of it. One wholly on Mainhand needs nothing; one wholly on another monitor is
  taken as put there on purpose (a default wholly there is not corrected).
- **Saves that are not drags** (clicks, hides) of a held, unmoved window: the position
  saved before (`point`, `x`, `y`; empty keys stay empty) goes back, the window to its
  fitted spot. The stored `scale` goes back only when the save wrote the frame's current
  scale over another value; a stored scale the frame does not have yet is a pending edit
  and is never touched. Saves through functions embedded before the hooks (RCLootCouncil)
  are caught by a sweep, and repaired only when the stored point, x and y are what
  `SavePosition` would store for the window where it sits now.
- **Edits of the data** (a scale edit, an options slider, anything that is not a
  `SavePosition` result): taken as the window's data and fitted from, never undone, and
  not counted as a drag.
- **Profile switches:** a window registered again with another storage table starts
  over from that table's data. Nothing read from one table is written into another.
- New windows: hooks on `RegisterConfig` and `RestorePosition`, plus a sweep of the
  library's window list (over 64 windows: on non-tick refreshes only).

## What it leaves alone

Dragged windows (this session), other parents, legacy data (x, y, no point), and
protected windows in combat (retried later).

## Diagnostics

`LibWindowAnchors=<moved>/<total> LibWindowRepairs=<saves undone> LibWindowLib=<minor or ->`

## Origin and evidence

Contributed by Kintrok (@DCtheGeek). Read against LibWindow-1.1 revision 18 as
embedded in RCLootCouncil 3.26.0 (release zip), and its use in SilverDragon e99f681.
Automated tests pass (tests/bridge-libwindow.lua). Live Forever QA is pending.
