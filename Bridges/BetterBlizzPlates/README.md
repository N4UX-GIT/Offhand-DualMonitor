# Built-in BetterBlizzPlates Bridge

Built-in Offhand bridge (`Bridges/BetterBlizzPlates/Bridge.lua`) that keeps
BetterBlizzPlates' own option windows, which open at UIParent's centre (the seam
under a span), and its dialogs, at UIParent's top centre, on Offhand's game
monitor. The bridge is inert (no frame, hook, timer or global) unless
BetterBlizzPlates is loaded on the Forever client.

## What it does

- **Intro / profiles window:** `BBPIntro`, default `CENTER -> UIParent CENTER 0,45`.
- **Option windows**, default `CENTER -> UIParent CENTER 0,0`: `NPC_EditFrame`,
  `BBPSmallPetsOptionsFrame`, `BBPLevelTextOptionsFrame`,
  `BBPLevelEliteIconOptionsFrame`, `BBPThreatColorRoleFrame`,
  `BBPCastBarTextOptionsFrame`, `BBPAuraTimerColorOptionsFrame`,
  `ClassOptionsFrame`, `BBPGuildNameOptionsFrame`, `BBPNpcTitleOptionsFrame`,
  `BBPFriendIndicatorOptionsFrame`, `BBPNameplateShadowOptionsFrame`,
  `BBPPreMidnightBorderOptionsFrame`, `BBPMoveNormalBuffsOptionsFrame`.
- **Dialogs:** BetterBlizzPlates no longer uses Blizzard's StaticPopup. Its
  dialogs are pooled frames `BBGPopup<version>_<n>` (`BBGPopup2_1` and so on)
  from `shared/bbgPopup.lua`, the global `BBGPopupLib`; the first one shown sits
  at `TOP -> UIParent TOP 0,-135`, re-anchored on every show and hide. The bridge
  learns them from a post-hook of `BBP.BBG.ShowPopup` (fitted before the dialog is
  drawn) and on each refresh, and moves them only while popup redirection is on.
  With BetterBlizzFrames loaded too, both bridges hold the same frames; both give
  the same target, so that is harmless.
- While a window sits at that default (or where the bridge last put it), it is
  moved to the same spot of the game rectangle; unspanned, it goes back.

## What it leaves alone

- Dragged windows; the intro beside BetterBlizzFrames' intro (`CENTER 240,45`).
- Dialogs stacked under another dialog and dialogs the player dragged.
- The news window `BBPUpdate` (`/bbp news`, top offset `UIParent:GetHeight() *
  -0.2` at run time), `BBPSearchFrame` (over the Settings panel), the cursor
  link box, nameplate frames and the Settings panel (core).

## Diagnostics

`/offhand diag` shows `BetterBlizzPlatesAnchors=<moved>/<total>` and
`BBGPopups=<moved>/<known dialogs>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against BetterBlizzPlates 2.2.7, commit 14a4ffc of github.com/Bodify/BetterBlizzPlates,
  `forever/` and `shared/` paths.
- Automated tests pass (tests/bridge-betterblizzplates.lua). Live Forever QA is pending.
