# Built-in Kiwi Farm Bridge

Built-in Offhand bridge (`Bridges/KiwiFarm/Bridge.lua`) for **Kiwi Farm**. Its stats window
is shown at login with its top-left corner on UIParent's centre, which with Offhand is the
seam between monitors. The bridge moves it to the game monitor. It is inert (no frame, hook
or timer) unless Kiwi Farm (folder `KiwiFarm`) is loaded on the Forever client.

## What it does

- `KiwiFarm` (the stats window, `TOPLEFT` on UIParent's `CENTER` `0,0` until the player drags
  it or picks another anchor corner).
- It moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned.
- Kiwi Farm puts the window back on its saved anchor at login and after `/kfarm resetpos`, so
  the bridge fits it again at once after each of those.

## What it leaves alone

- A dragged window, or one given another anchor corner in the menu: Kiwi Farm then saves
  non-zero offsets from UIParent's centre (only on the drag and the anchor change).
- The window as a Details plugin: it is reparented to the plugin frame and fills it.
- The dropdown menu, the StaticPopup and the minimap button.

## Known limits

- Picking another anchor corner while the bridge holds the window saves the moved spot as the
  player's own; it stays there while spanned and is off by the shift when the span is turned
  off.
- `/kfarm resetpos` resets only the x offset (an upstream typo), so after a drag it does not
  bring the window back to the default the bridge recognises.

## Diagnostics

`/offhand diag` shows `KiwiFarmAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against Kiwi Farm at github.com/michaelnpsp/KiwiFarm commit f463a6e
  (2026-12-31; toc version is the packager placeholder). Not run in a live client.
- Automated tests pass (tests/bridge-kiwifarm.lua). Live Forever QA is pending.
