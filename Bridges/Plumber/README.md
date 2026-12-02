# Built-in Plumber Bridge

Built-in Offhand bridge (`Bridges/Plumber/Bridge.lua`) that keeps Plumber's loot
window beside the middle of the game monitor instead of beside the seam of the
spanned UIParent. It is inert (no frame, hook, timer or global) unless Plumber is
loaded on the Forever client.

## What it does

- **Loot window:** `PlumberLootWindow`. Until the player drags it, Plumber's
  `LoadPosition` anchors its `TOPLEFT` (`BOTTOMLEFT` when it grows upwards) to
  UIParent's `CENTER` at an offset computed from the game view. The bridge hooks
  `LoadPosition` and moves that offset to the centre of the game rectangle, in
  the window's own scale, and follows monitor changes. Not spanned: Plumber's spot.

## What it leaves alone

- A dragged window (saved as `LootUI_PositionX/Y`) and the under-the-mouse spot.
- Unnamed windows only Plumber's private tables reach: the Control Center
  settings panel, the backpack tracker settings, the Break Time reminder
  (`TOP 0,-132`) and the Edit Mode dialog.
- The Quick Slot ring (from `UIParent:GetCenter()`), menus sided by `UIParent:GetRight()`,
  `PlumberSecureFlyoutContainer` (secure click catcher), the transmog window at `CENTER -480,0`.

## Diagnostics

`/offhand diag` shows `PlumberLoot=<moves>` (`-` before the loot window exists).

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Plumber 1.9.7 g (`Plumber-1.9.7-g-classic.zip` from the CurseForge
  mirror github.com/curseforge-mirror/plumber), Forever (`camelot`) load list.
- Automated tests pass (tests/bridge-plumber.lua). Live Forever QA is pending.
