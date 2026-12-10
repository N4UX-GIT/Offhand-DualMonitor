# Built-in Auctioneer Bridge

The installed Auc-Advanced 4.0.16 suite contains all five target windows. The core TOC
depends on Stubby, Informant and Enchantrix. The package uses `AllowLoadGameType: forever`;
successful loading on the local Forever client still needs a live check.

Built-in Offhand bridge (`Bridges/Auctioneer/Bridge.lua`) for the **Auctioneer** suite
(Swatter, Stubby, Auctioneer, Enchantrix, Informant). A few of its windows open on UIParent's
centre or top, which with Offhand is the seam between monitors. The bridge moves them to the
game monitor. It is inert (no frame, hook or timer) unless `!Swatter` or `Stubby` is loaded on
the Forever client. The bridge lists `Auc-Advanced` as a covered folder and looks up
late-created frames on refresh.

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
- On the installed suite, `!Swatter/Swatter.lua`, `Auc-Advanced/Libs/Configator/Configator.lua`,
  `Enchantrix/EnxAutoDisenchant.lua`, `Enchantrix/EnxManifest.lua` and `Informant/InfManifest.lua`
  contain the five frame creation paths and their default anchors. The secure confirmation action
  needs a live check.
