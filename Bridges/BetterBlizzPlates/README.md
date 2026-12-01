# Built-in BetterBlizzPlates Bridge

Built-in Offhand bridge (`Bridges/BetterBlizzPlates/Bridge.lua`) that keeps
BetterBlizzPlates' own option windows, which open at UIParent's centre (the seam
under a span), on Offhand's game monitor. The bridge is inert (no frame, hook,
timer or global) unless BetterBlizzPlates is loaded on the Forever client.

## What it does

- **Intro / profiles window:** `BBPIntro`, default `CENTER -> UIParent CENTER 0,45`.
- **Option windows**, default `CENTER -> UIParent CENTER 0,0`: `NPC_EditFrame`,
  `BBPSmallPetsOptionsFrame`, `BBPLevelTextOptionsFrame`,
  `BBPLevelEliteIconOptionsFrame`, `BBPThreatColorRoleFrame`,
  `BBPCastBarTextOptionsFrame`, `BBPAuraTimerColorOptionsFrame`,
  `ClassOptionsFrame`, `BBPGuildNameOptionsFrame`, `BBPNpcTitleOptionsFrame`,
  `BBPFriendIndicatorOptionsFrame`, `BBPNameplateShadowOptionsFrame`.
- While a window sits at that default (or where the bridge last put it), it is
  moved to the same spot of the game rectangle; unspanned, it goes back.

## What it leaves alone

- Dragged windows; the intro beside BetterBlizzFrames' intro (`CENTER 240,45`).
- The news window `BBPUpdate` (`/bbp news`, top offset `UIParent:GetHeight() *
  -0.2` at run time), `BBPSearchFrame` (over the Settings panel), the cursor
  link box, nameplate frames, the Settings panel and StaticPopups (core).

## Diagnostics

`/offhand diag` shows `BetterBlizzPlatesAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against commit 547fdd7 of github.com/Bodify/BetterBlizzPlates, `forever/` path.
- Automated tests pass (tests/bridge-betterblizzplates.lua). Live Forever QA is pending.
