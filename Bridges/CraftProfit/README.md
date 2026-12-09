# Built-in CraftProfit Bridge

Built-in Offhand bridge (`Bridges/CraftProfit/Bridge.lua`) for **CraftProfit**. Its `/cf
options` window and its blocked-actions report open on UIParent's centre, which with Offhand is
the seam between monitors. The bridge moves them to the game monitor. It is inert (no frame,
hook or timer) unless CraftProfit (folder `CraftProfit`) is loaded on the Forever client.

## What it does

- `CraftProfitOptionsWindow` (`CENTER 0,40`) and `CraftProfitBlockedCopy` (`CENTER 0,0`).
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A dragged window (neither saves its position).
- Everything parented to the profession window, the auction house or the Settings panel;
  tooltips.
- One side choice made against the whole spanned width: the profession dock's below-or-right
  test (`ProfessionUI.lua`). Near the game monitor's right edge the dock may open onto the next
  monitor.

## Diagnostics

`/offhand diag` shows `CraftProfitAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/Vystery/CraftProfit commit 770dcbeb (toc version `0.6.3`), a
  Forever-only toc (`## Interface: 16001`). Read from source only; not run in a live client.
- Automated tests pass (tests/bridge-craftprofit.lua). Live Forever QA is pending.
