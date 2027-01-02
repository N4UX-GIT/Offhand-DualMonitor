# Built-in BigWigs Bridge

Built-in Offhand bridge (`Bridges/BigWigs/Bridge.lua`) that keeps BigWigs' timer bars, messages, countdown,
info box and proximity window on Offhand's game monitor. With Offhand, UIParent spans every monitor, so the plugins' default
spots (UIParent's centre and top) are on the seam between monitors, and the normal bars (450 right of
centre) are on the far monitor. The bridge is inert (no frame, hook, timer or global) unless `BigWigs` is
loaded on the Forever client. LittleWigs, BigWigs' dungeon module pack, creates no frames and is covered too.

## What it does

- **Finding the anchors:** they are unnamed locals of the load-on-demand `BigWigs_Plugins`. When it loads (or at once, if it already has) the bridge looks once among UIParent's children for them, by the fields and fixed frame levels BigWigs gives them. It never searches from a refresh.
- **Bars:** normal anchor `CENTER 450,200`, emphasized anchor `CENTER 0,-100` (`Plugins/Bars.lua`).
- **Messages:** normal anchor `BOTTOM -> UIParent TOP 0,-262`, emphasized anchor `CENTER 0,0` (`Plugins/Messages.lua`).
- **Countdown:** anchor `TOP 0,-300` (`Plugins/Countdown.lua`). **Info box:** `CENTER -450,-40` (`Plugins/InfoBox.lua`).
- **Proximity window:** `CENTER 450,-20` (`Plugins/Proximity.lua` `plugin:RestyleWindow`, which sets it again on every profile update, so the bridge fits it again at once). It is made later, when the plugin is enabled, so the bridge learns it from the `BigWigs_FrameCreated` message BigWigs sends for it, or from the one search if it already exists.
- Bars, messages and countdown numbers hang on these anchors and follow them, also in BigWigs' test and move mode.
- When Offhand is not spanned, moved anchors go back to BigWigs' defaults.

## What it leaves alone

- Anchors the player dragged, and anchors set on a custom parent frame in BigWigs' options.
- The full-screen flash and the pulse icon (`Plugins/Flash.lua`, textures of UIParent itself).
- A proximity window at a dragged or typed position (BigWigs saves it only on drag stop or from its options and applies it as `TOPLEFT -> UIParent BOTTOMLEFT`).
- The loader's notice popups (`Loader.lua`, `API.lua`, unnamed, `CENTER`) and the AceGUI options window (`Options/Options.lua`).

## Diagnostics

`/offhand diag` shows `BigWigsAnchors=<moved>/<total> BigWigsFound=<n|->`: the anchors currently moved,
and how many anchors the bridge has found (`-` before the one search ran).

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against BigWigs v434 (commit f4d172ee, github.com/BigWigsMods/BigWigs; `BigWigs.toc` lists interface 16001, Forever runs `Init_Camelot.lua`) and LittleWigs commit 3350d92.
- Automated tests pass (tests/bridge-bigwigs.lua). Live Forever QA is pending.
