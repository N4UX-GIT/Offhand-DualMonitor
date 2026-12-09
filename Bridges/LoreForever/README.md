# Built-in Lore Forever Bridge

Built-in Offhand bridge (`Bridges/LoreForever/Bridge.lua`) for **Lore Forever**. Its panel and
pop-ups open on UIParent's centre or top, which with Offhand is the seam between monitors, and
its floating player defaults to the bottom-left corner of the whole screen. The bridge moves them
to the game monitor. It is inert (no frame, hook or timer) unless Lore Forever (folder
`LoreForever`) is loaded on the Forever client. The voice and narration packs make no frames and
are not covered.

## What it does

- `LoreForeverFrame` (`CENTER 0,0`) and `LoreForeverMiniPlayer` (`BOTTOMLEFT 24,260`).
- The `T.Movable` pop-ups: `LoreForeverPageSlip` (`TOP 0,-120`), `LoreForeverPinArrive`
  (`TOP 0,-190`), `LoreForeverKeyPrompt`, `LoreForeverLiveAnswers`, `LoreForeverGetWillo`,
  `LoreForeverMoreVoices` (`TOP 0,-140`), `LoreForeverJourneyRecordBox`,
  `LoreForeverJourneyMapWindow`, `LoreForeverPictureViewer`, `LoreForeverShare`,
  `LoreForeverClipReport`, `LoreForeverExport` and `LoreForeverReport` (`CENTER 0,0`).
- `LoreForeverRecapToast` (`TOP 0,-90`).
- The move-mode bar `LoreForeverMoveBar` at each of its three spots (`TOP 0,-40`, `CENTER 0,60`,
  `BOTTOM 0,220`), one fitter per spot.
- Each moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned. The addon
  anchors these frames again on every show, on a screen or UI scale change and on reset; the
  bridge fits them again at once.

## What it leaves alone

- A dragged window: the panel's saved corner, the floating player's saved anchor and a pop-up's
  saved share of the screen all restore to anchors other than the default.
- The subtitles `LoreForeverSubtitles`: their default height comes from the action bars through a
  private function and they move aside for the windows they avoid, so their default spot cannot
  be told from outside.
- The live sky `LoreForeverLiveSky`: it follows the minimap on whole physical pixels for Willo.
- Frames that hang off the panel, the minimap, a button or the quest window; the options panel.
- Arithmetic on the whole spanned screen: the subtitles' width, the journey map and picture viewer
  sizes, and the move bar's choice of spot, which tests the whole screen's centre line and so may
  sit over what is being moved.

## Diagnostics

`/offhand diag` shows `LoreForeverAnchors=<moved>/<total> LoreForeverMoveBarCentre=<moved>/1
LoreForeverMoveBarBottom=<moved>/1`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source, not run in a live client: github.com/mliudev/LoreForever commit 7a9db05
  (Lore Forever 1.31.0, `addon/LoreForever`).
- Automated tests pass (tests/bridge-loreforever.lua). Live Forever QA is pending.
