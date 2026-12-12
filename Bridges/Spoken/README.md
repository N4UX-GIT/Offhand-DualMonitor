# Built-in Spoken Bridge

Built-in Offhand bridge (`Bridges/Spoken/Bridge.lua`) that keeps **Spoken**'s
subtitles, narrator windows and dialogs on the game monitor. Spoken places them
from UIParent's bottom-centre, centre and top-centre, which with Offhand is the
seam between monitors. The bridge is inert (no frame, hook or timer) unless
Spoken is loaded on the Forever client. Its modules and audio packs make no
frames of their own on UIParent, so this bridge covers the family.

## What it does

- **Subtitles:** `SpokenSubtitleFrame` (`TOP` on UIParent `BOTTOM 0,336` at
  Subtitle Size 100%) moves under the middle of the game rectangle.
- **Narrators:** `SpokenMinimalPlayerFrame`, `SpokenPlayerFrame` (`BOTTOM 0,200`).
- **DialogueUI narrator:** on Spoken 3.13.2 and 3.14.0 (the versions read
  against; others are left alone) the bridge starts its paper animation at the
  quest panel and docks it on Mainhand by default. A player-saved narrator
  position remains the destination.
- **Windows:** `SpokenCompendiumWindow`, `SpokenContributeBox`,
  `SpokenGatheredLines`, `SpokenProfileTransfer`, `SpokenHistoryFrame` (`CENTER 0,0`),
  `SpokenWelcomeFrame`, `SpokenNarratorOffer` (`CENTER 0,40`),
  `SpokenLayoutPrompt` (`TOP 0,-135`): to the same spot of the game rectangle.

## What it leaves alone

- Dragged frames (Spoken saves their place), subtitles at another size, and
  drag snapping (`UI/Snap.lua`) to the middle and edges of the whole spanned
  screen, its guide lines across it, and the Compendium's 95% width cap.
- `SpokenMinimapMenuCatcher` (a click catcher over all of UIParent), the
  Places panel on the map, and the quest dialog buttons.

## Diagnostics

`/offhand diag` shows `SpokenAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Spoken 3.14.0 (`Spoken.toc`, 16001), github.com/rusty-key/spoken-wow `2ff94eb`
  (first written against 3.13.2, `f5d395d`).
- The DialogueUI paper transition was exercised on Forever 71139 using the
  native narrator animation without completing a quest. See
  [Forever QA](../../docs/FOREVER-MAP-QA-20261130.md).
