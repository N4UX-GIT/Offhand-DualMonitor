# Built-in Manners Bridge

Built-in Offhand bridge (`Bridges/Manners/Bridge.lua`) for **Manners**. Its buff prompt, its
windows and its move bar open on UIParent's centre, top, bottom or left edge, which with Offhand
is the seam between monitors or the far monitor. The bridge moves them to the game monitor. It
is inert (no frame, hook or timer) unless Manners (folder `Manners`, `Manners_Camelot.toc`) is
loaded on the Forever client.

The remaining areas of risk include the following.

- The combat cards and fight buttons of Manners: Combat (and a consumables button attached to
  the prompt) are not moved with the prompt; see below. Until the end of the first fight after
  login or after a change to the prompt's style, they stand where the prompt would be without
  Offhand, apart from the prompt the bridge moved.
- The prompt is a secure button, so it is moved only by the half-second refresh outside combat.
  After Manners places it again (a style change, a preset picked in the options), it can show on
  the seam for up to half a second.
- The options window's saved-place repair depends on how the client reports the window's
  anchor after a press of its sizing grip; if that differs, the repair simply does nothing.

## What it does

- `MannersPrompt`, the buff prompt, at each of its three shipped places: "Below my character"
  (`BOTTOM 0,300`, the default), "Under the minimap" (`TOPRIGHT -20,-220`) and "Above the action
  bars" (`CENTER 0,-140`), the offsets divided by the prompt's scale as Manners does. Each place
  has its own fitter.
- `MannersSupplies`, the consumables button of Manners: My Buffs while it is not attached to the
  prompt (`BOTTOM -170,300`).
- `MannersCombatPromptMover`, the move bar (`TOP 0,-14`, or `BOTTOM 0,14` when the frames being
  moved lie under it at the top), and its unnamed toast (`BOTTOM 0,36`). Manners places both again
  as every move opens, so their `SetPoint` is post-hooked and they are fitted at once; a toast hung
  on the bar at the foot follows the bar.
- `MannersLedger` (the default `LEFT 40,40` divided by the ledger scale, provided
  the character has no saved ledger window), `MannersGivenBox`
  (`TOP 0,-88`), `MannersAuthorSeal` (`CENTER 0,170`), `MannersBugReport` (`TOP 0,-40`),
  `MannersOptions`, `MannersLinks` and `MannersLedgerCopy` (`CENTER 0,0`).
- `MannersFirstSetup`, the first setup window (`CENTER 0,20`, or `TOP 0,-16` for a step that shows
  the screen itself). It is re-anchored as the steps change, so its `SetPoint` is post-hooked, and
  it is fitted as `/manners` opens it.
- Each moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned. The prompt
  and the consumables button are secure: they are never moved in combat.
- The options window stores its current anchor when a drag or a press of its sizing grip ends.
  While the bridge still holds the window and the stored offsets are exactly the ones it gave, it
  writes the default `0,0` back, so the moved spot is not kept as the player's.
- Manners never stores the prompt's place without the player moving it (the Move tools, a nudge,
  a typed place, Edit Mode or "Reset position"), so the fitted prompt is not recorded.

## What it leaves alone

- Custom placements remain authoritative. With Align Gamepad Aim and adjacent full-height
  displays, a saved CENTER prompt can fall entirely in invisible padding. If the same offset
  fits on the visible span, Offhand applies a temporary screen clamp outside combat. The
  anchor and saved offsets are unchanged. The editor follows the displayed prompt. Enter,
  Set or a nudge in Manners can explicitly save both displayed coordinates, even when
  editing one axis. A pre-existing custom clamp takes precedence.
- `MannersPromptSpot`, the frame the combat cards, the fight buttons and an attached consumables
  button hang on. Manners puts it on the prompt's centre in absolute coordinates whenever the
  prompt's style is applied and at the end of every fight. It has no fixed default the shared
  fitter could test, and the function that places it is private, with nothing public to post-hook.
  So after login or a style change those frames stay where the prompt was before the bridge moved
  it, until the next fight ends and Manners puts the spot on the moved prompt.
- `MannersMoveAsk`, the "Keep the new places?" layer: it fills the screen, dims it and takes the
  mouse, so it is not fitted. Its card opens at the centre of the whole span.
- The Move mode's grid `MannersCardGrid` and guide lines, the "middle of the screen" snap, the
  limits and the typed places: all worked out from the whole spanned screen inside Manners. A
  nudge or a snap from the fitted prompt stores the game-monitor spot as the player's own, like a
  drag would.
- The achievement banner (`TOP 0,-80`) and the pinned goals strip (`LEFT 24,40`) of the optional
  Manners: Achievements module: unnamed frames it places itself. The banner opens at the top
  centre of the whole span.
- The move bar's choice between the top and the foot is worked out from the whole spanned
  screen, so with the bar on the game monitor it usually stays at the top.
- The options choice-list catcher (invisible, closes the list), `MannersSkipChoices` and the
  movers and handles on the prompt, the cards and the button.
- Sizes capped from the whole span (the options window's maximum size, the move bar's width).

## Diagnostics

`/offhand diag` shows `MannersAnchors=<moved>/12 MannersPromptMinimap=<moved>/1
MannersPromptCentre=<moved>/1`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/fpsacha/Manners commit 65728b7 (toc version 1.17.3,
  `Manners_Camelot.toc`, Interface 16001; the module folders `Manners_Combat`, `Manners_MyBuffs`,
  `Manners_Pets`, `Manners_Services` and `Manners_Achievements`). Not run in a live client.
- See `tests/bridge-manners.lua`. On Forever 1.60.1.71619 with Manners 1.17.3, the
  options window, default ledger and prompt editor were checked out of combat on
  both Mainhand sides with Align Gamepad Aim on and off. Combat and physical resizing
  were outside this check.
