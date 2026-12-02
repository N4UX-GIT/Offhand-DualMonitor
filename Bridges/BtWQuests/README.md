# Built-in BtWQuests Bridge

Built-in Offhand bridge (`Bridges/BtWQuests/Bridge.lua`) for **BtWQuests**.
BtWQuests opens its quest chain journal at UIParent's centre, which with
Offhand is the seam between monitors. The bridge moves the journal to the
middle of the game monitor instead. It is inert (no frame, hook or timer)
unless BtWQuests is loaded on the Forever client.

## What it does

- **Journal:** `BtWQuestsFrame` (`CENTER 0,0`, from `BtWQuests.xml`) moves to
  the same spot of the game rectangle while it still sits at BtWQuests'
  default, and follows the game rectangle when it changes. When Offhand is not
  spanned it goes back to BtWQuests' own default.

## What it leaves alone

- A journal the player dragged somewhere else.
- The chain tooltip beside the journal: while the journal is dragged it picks
  its side from `UIParent:GetWidth()`, the whole spanned width.
- BtWQuests' own dropdown lists, which clamp themselves to `GetScreenWidth()`.
- The minimap button (parented to the minimap).
- The `BtWQuestsClassic` data folder, which creates no frames.

## Diagnostics

`/offhand diag` shows `BtWQuestsAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against BtWQuests v2.70.2-forever and BtWQuests: Classic v19.4 (CurseForge
  Forever file, interface 16001): `BtWQuests.xml`, `BtWQuests.lua`,
  `BtWQuestsTemplates.lua`, `BtWQuestsMinimapButton.xml`.
- Automated tests pass (tests/bridge-btwquests.lua). Live Forever QA is pending.
