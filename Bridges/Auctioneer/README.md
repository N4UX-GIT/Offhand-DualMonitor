# Built-in Auctioneer Bridge

> **Untested in game.** This bridge was written from source only and has never run in a live
> client. The source read is github.com/NoobyGains/Auctioneer-Forever, an unofficial Forever
> port of the Auctioneer suite (last pushed 2026-09-24). It is not Norganna's official package
> and may not be the build CurseForge ships under the Auctioneer name. The bridge only moves a
> frame that exists under the expected name or table path and still has exactly the expected
> default anchor; every table path is type-checked, and anything else is left untouched.

Built-in Offhand bridge (`Bridges/Auctioneer/Bridge.lua`) for the **Auctioneer** suite
(Swatter, Stubby, Auctioneer, Enchantrix, Informant). A few of its windows open on UIParent's
centre or top, which with Offhand is the seam between monitors. The bridge moves them to the
game monitor. It is inert (no frame, hook or timer) unless `!Swatter` or `Stubby` is loaded on
the Forever client. Enchantrix and Informant are load-on-demand and Stubby loads them at
`PLAYER_LOGIN`, after Offhand, so the bridge registers on Stubby and looks every frame up again
on each refresh.

## What it does

- `SwatterErrorFrame` (Swatter's error window, `CENTER 0,0`; with autoshow it opens by itself).
- `ConfigatorHelpFrame` (Configator's help window, `CENTER 0,0`; Auctioneer, Enchantrix and
  Informant each embed Configator, the first copy loaded makes it).
- The Enchantrix auto-disenchant prompt (unnamed, `TOP 0,-100`), reached as the parent of its
  named item button `AutoDisenchantPromptItem`. It holds a secure button, so it is never moved
  in combat.
- The Enchantrix and Informant file-version warnings (unnamed, `CENTER 0,150`), reached as
  `Enchantrix_Manifest.messageFrame` and `Informant.Manifest.messageFrame`. In the source read
  their revision lists are empty, so they cannot appear; a packaged build may fill them.
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- The Configator settings windows `ConfigatorDialog_<n>` (Enchantrix and Informant settings) and
  the Informant window `InformantFrame`. Both save their current spot at every logout, dragged
  or not: the dialogs as `configator.left`/`configator.top` (`GetLeft`/`GetTop`, restored as
  `TOPLEFT` on `BOTTOMLEFT`), `InformantFrame` as `InformantConfig.position` (`GetCenter`,
  restored as `CENTER` on `BOTTOMLEFT`). The stored values use another anchor than the default
  and the default is no stored value at all, so the shared helper's `saved` option (which
  writes the default offsets back into the same anchor) does not fit them, and a plain spot
  would be saved as the player's choice. They stay on the seam: the first open is centred on
  the span, and the logout save then keeps that spot until the player drags them.
  `/configator reset` re-centres the dialogs.
- The SlideBar dock. `lib.ApplyLayout` re-anchors it to an edge of the whole span on every
  open, close, drag step and button change, with offsets that depend on its state, so it needs
  a hand-written hook rather than a spot; with the bar on the default right side it stays on
  the right edge of the rightmost monitor.
- The scan progress bar and the DealFinder and Appraiser panels (children of
  `AuctionHouseFrame`); tooltips and the select-box menu (anchored to their owners); the
  Enchantrix minimap button; the SlideBar options page.
- A dragged window.

## Diagnostics

`/offhand diag` shows `AuctioneerAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/NoobyGains/Auctioneer-Forever commit ee4e5bd (2026-09-24), toc
  version `12.x.x (Midnight)`, Interface list including 16001, folders `!Swatter`, `Stubby`,
  `Auctioneer`, `Enchantrix`, `Informant` (also `SlideBar`, `Auctioneer_Stats_OverTime`,
  `Auctioneer_Util_DealFinder`, `Auctioneer_Util_Valuer`, which have nothing this bridge
  moves). Read from source and not run in a live client.
- Automated tests pass (tests/bridge-auctioneer.lua). Live Forever QA is pending.
