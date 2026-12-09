# Built-in BetterBlizzFrames Bridge

Built-in Offhand bridge (`Bridges/BetterBlizzFrames/Bridge.lua`) that keeps
BetterBlizzFrames' windows, pet cast bar, kick popup and dialogs, set at
UIParent's centre or top centre (the seam under a span), on the game monitor.
It is inert (no frame, hook, timer or global) unless it is loaded on the
Forever client.

## What it does

- **Intro / profiles window:** `BBFIntro`, default `CENTER -> UIParent CENTER 0,45`.
- **Option windows**, default `CENTER -> UIParent CENTER 0,0`: `IconChangeWindow`,
  `BBF_playerCastBarTimerOptionsFrame`, `BBF_targetCastBarTimerOptionsFrame`,
  `BBF_focusCastBarTimerOptionsFrame`, `BBF_partyCastBarTimerOptionsFrame`,
  `ClassOptionsFrame`, `BBFCastbarTargetTextOptionsFrame`,
  `BBFSecondResourceClassFrame`.
- **Detached pet cast bar** `PetSpellBar`, `CENTER -> UIParent CENTER 0,0`, and
  **kick popup anchor** `BBF.kickPopupFrame.anchor`, `TOP -> UIParent TOP 0,-225`.
- **Dialogs:** BetterBlizzFrames no longer uses Blizzard's StaticPopup. Its
  dialogs are pooled frames `BBGPopup<version>_<n>` (`BBGPopup2_1` and so on)
  from `shared/bbgPopup.lua`, the global `BBGPopupLib`; the first one shown sits
  at `TOP -> UIParent TOP 0,-135`, re-anchored on every show and hide. The bridge
  learns them from a post-hook of `BBF.BBG.ShowPopup` (fitted before the dialog is
  drawn) and on each refresh, and moves them only while popup redirection is on.
  With BetterBlizzPlates loaded too, both bridges hold the same frames; both give
  the same target, so that is harmless.
- Each, at its default or last bridged spot, moves to the game rectangle; unspanned, back.

## What it leaves alone

- Dragged windows, a cast bar or popup given other offsets, and the intro
  beside BetterBlizzPlates' intro (`CENTER -240,45`).
- Dialogs stacked under another dialog and dialogs the player dragged.
- Popups anchored to the options panel, `BBFSearchFrame`, cursor boxes, party
  cast bars, loss of control frames (on `LossOfControlFrame`), the dragged
  resource bar spot, and Blizzard frames (`GameMenuFrame` at `CENTER 0,65`).

## Diagnostics

`/offhand diag` shows `BetterBlizzFramesAnchors=<moved>/<total>` and
`BBGPopups=<moved>/<known dialogs>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against BetterBlizzFrames 2.2.5, commit 0668d39 of github.com/Bodify/BetterBlizzFrames,
  `forever/` and `shared/` paths.
- Automated tests pass (tests/bridge-betterblizzframes.lua). Live Forever QA is pending.
