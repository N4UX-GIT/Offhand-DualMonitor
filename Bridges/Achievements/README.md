# Built-in Achievements Bridge

Built-in Offhand bridge (`Bridges/Achievements/Bridge.lua`) for **Achievements** (the
achievement UI for Classic and Forever). Its debug log and update sources window open on
UIParent's centre, which with Offhand is the seam between monitors, and its tracker list falls
back to UIParent's top-right corner, on the far monitor, when no tracker is shown. The bridge
moves them to the game monitor. It is inert (no frame, hook or timer) unless Achievements
(folder `Achievements`) is loaded on the Forever client.

## What it does

- `AchievementsDebugLogFrame` (`CENTER 0,0`) and `AchievementsUpdateSourcesFrame`
  (`CENTER 0,0`).
- `AchievementsWatchFrame` at its last fallback, `TOPRIGHT -80,-260`. The addon re-anchors
  it on every update, so the bridge post-hooks its `SetPoint` and moves it again at once.
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A dragged window, and the tracker list while it hangs under the objective tracker, the
  quest watch frame or the minimap cluster, or sits in the modern objective tracker.
- `AchievementsFrame`, a UIPanel placed by the panel manager; the toasts, which go through
  Blizzard's `AlertFrame`; the micro button; the title dropdown; the texture probe.

## Diagnostics

`/offhand diag` shows `AchievementsAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/Deathwing/achievements commit 97a9501e (toc version `1.2.4`), Forever
  code path (`[AllowLoadGameType camelot]` files of `Achievements.toc`). Read from source only;
  not run in a live client.
- Automated tests pass (tests/bridge-achievements.lua). Live Forever QA is pending.
