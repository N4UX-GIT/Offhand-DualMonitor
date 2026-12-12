# Built-in Social Diary Bridge

Built-in Offhand bridge (`Bridges/SocialDiary/Bridge.lua`) for **Social Diary**. Its book, sheets
and dialogs open on UIParent's centre, and its login parcel and reunion card hang from UIParent's
top middle, which with Offhand is the seam between monitors. The bridge moves them to the game
monitor. It is inert (no frame, hook or timer) unless Social Diary (folder `social_diary`) is
loaded on the Forever client; the bridge id is `SocialDiary` and it covers the folder
`social_diary`.

## What it does

- `SocialDiaryJournalFrame`, `SocialDiaryEntryFrame`, `SocialDiaryPickerFrame`,
  `SocialDiaryNoteFrame`, `SocialDiaryAutoAddFrame` and `SocialDiarySuggestFrame` (`CENTER 0,0`,
  also where the addon puts them again after a scale change).
- `SocialDiaryIntroFrame` (`TOP 40,-40` while the parcel is wrapped, `TOP 0,-40` once torn).
- `SocialDiaryToastFrame` (`TOP 0,-120` in the screen's units, divided by the card's own scale).
- Each moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned. The parcel
  and the card are anchored again by the addon (every lay, scale change and reset); the bridge
  fits them again at once.

## What it leaves alone

- A dragged window, and a reunion card the player placed (`toastAt`).
- `SocialDiaryTableSpread`, the Dungeon View table: it fills UIParent on purpose, since the
  dungeon sheet is laid inside it from the book's own screen position.
- The suggestion picker overlay and the key-binding catcher (unnamed input catchers); frames that
  hang off the book or the spread; the minimap button; the Group Finder leaf.
- Arithmetic on the whole spanned screen: window sizes capped at 95% of UIParent's width, the
  dungeon sheet sliding against UIParent's size, and the hint slip and Group Finder leaf flipping
  against UIParent's right edge.
- Known limit, not worked around: the first gamepad nudge of a card the bridge holds is worked
  out by the addon from its own default spot (`Toast.Nudge`), so the card jumps back to the seam
  plus the nudge and that spot is saved. A mouse drag is saved where the card is dropped.

## Diagnostics

`/offhand diag` shows `SocialDiaryAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source, not run in a live client: github.com/social-diary/social_diary commit c10e919
  (Social Diary 5.2.0). `Dev/` and the `Dev.lua` files are not packaged and were not read.
- Automated tests pass (tests/bridge-socialdiary.lua). Live Forever QA is pending.
