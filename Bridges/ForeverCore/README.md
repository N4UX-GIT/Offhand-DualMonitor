# Built-in ForeverCore Bridge

Built-in Offhand bridge (`Bridges/ForeverCore/Bridge.lua`) that keeps the windows
of Forever Core UI (ForeverCore and suite addons built on its hub) at the centre of
the game monitor instead of the seam of the spanned UIParent. It is inert (no
frame, hook, timer or global) unless ForeverCore is loaded on the Forever client.

## What it does

- **ForeverCore:** `ForeverSettingsWindow`, `ForeverHubConflicts`,
  `ForeverCoreTransfer`, `ForeverCoreProfiles` (`CENTER`) and
  `ForeverSetupWindow` (`CENTER 0,40`).
- **Suite addons, when loaded:** `ForeverSpellbookFrame`, `ForeverChatCopy` and
  `ForeverAltsWindow` (`CENTER`).
- Each moves to the same spot of the game rectangle while it is at that default,
  in the scale the hub saved for it; not spanned, back to the default.

## What it leaves alone

- Windows the player dragged or resized (resizing pins a window by its top-left).
- The suite's HUD frames placed through `/fmove` (unit frames, cast bar, bars,
  minimap, bags), each with its own saved spot; they were not audited.
- The `/fmove` grid and guides (fill UIParent, snap around `UIParent:GetCenter()`)
  and the hub menu's click catcher.

## Diagnostics

`/offhand diag` shows `ForeverCoreAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against ForeverCore 0.541b (`## X-Curse-Project-ID: 1743753`), commit `85a631a`
  of github.com/Patzlinger/ForeverCore (`ForeverCore/ForeverHub.lua`, `ForeverCore/Setup.lua`).
- Automated tests pass (tests/bridge-forevercore.lua). Live Forever QA is pending.
