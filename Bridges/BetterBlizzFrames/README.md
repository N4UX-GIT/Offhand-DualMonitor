# Built-in BetterBlizzFrames Bridge

Built-in Offhand bridge (`Bridges/BetterBlizzFrames/Bridge.lua`) that keeps
BetterBlizzFrames' windows, pet cast bar and kick popup, set at UIParent's centre
or top centre (the seam under a span), on the game monitor. It is inert (no
frame, hook, timer or global) unless it is loaded on the Forever client.

## What it does

- **Intro / profiles window:** `BBFIntro`, default `CENTER -> UIParent CENTER 0,45`.
- **Option windows**, default `CENTER -> UIParent CENTER 0,0`: `IconChangeWindow`,
  `BBF_playerCastBarTimerOptionsFrame`, `BBF_targetCastBarTimerOptionsFrame`,
  `BBF_focusCastBarTimerOptionsFrame`, `BBF_partyCastBarTimerOptionsFrame`,
  `ClassOptionsFrame`, `BBFCastbarTargetTextOptionsFrame`.
- **Detached pet cast bar** `PetSpellBar`, `CENTER -> UIParent CENTER 0,0`, and
  **kick popup anchor** `BBF.kickPopupFrame.anchor`, `TOP -> UIParent TOP 0,-225`.
- Each, at its default or last bridged spot, moves to the game rectangle; unspanned, back.

## What it leaves alone

- Dragged windows, a cast bar or popup given other offsets, and the intro
  beside BetterBlizzPlates' intro (`CENTER -240,45`).
- Popups anchored to the options panel, `BBFSearchFrame`, cursor boxes, party
  cast bars, loss of control frames (on `LossOfControlFrame`), the dragged
  resource bar spot, and Blizzard frames (`GameMenuFrame` at `CENTER 0,65`).

## Diagnostics

`/offhand diag` shows `BetterBlizzFramesAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against commit 89049f3 of github.com/Bodify/BetterBlizzFrames, `forever/` path.
- Automated tests pass (tests/bridge-betterblizzframes.lua). Live Forever QA is pending.
