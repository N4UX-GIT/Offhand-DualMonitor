# Built-in BigWigs Bridge

Built-in Offhand bridge (`Bridges/BigWigs/Bridge.lua`) that keeps BigWigs' timer bars, messages, countdown
and info box on Offhand's game monitor. With Offhand, UIParent spans every monitor, so the plugins' default
spots (UIParent's centre and top) are on the seam between monitors, and the normal bars (450 right of
centre) are on the far monitor. The bridge is inert (no frame, hook, timer or global) unless `BigWigs` is
loaded on the Forever client. LittleWigs, BigWigs' dungeon module pack, creates no frames and is covered too.

## What it does

- **Finding the anchors:** they are unnamed locals of the load-on-demand `BigWigs_Plugins`. When it loads (or at once, if it already has) the bridge looks once among UIParent's children for them, by the fields and fixed frame levels BigWigs gives them. It never searches from a refresh.
- **Bars:** normal anchor `CENTER 450,200`, emphasized anchor `CENTER 0,-100` (`Plugins/Bars.lua`).
- **Messages:** normal anchor `BOTTOM -> UIParent TOP 0,-262`, emphasized anchor `CENTER 0,0` (`Plugins/Messages.lua`).
- **Countdown:** anchor `TOP 0,-300` (`Plugins/Countdown.lua`). **Info box:** `CENTER -450,-40` (`Plugins/InfoBox.lua`).
- Bars, messages and countdown numbers hang on these anchors and follow them, also in BigWigs' test and move mode.
- When Offhand is not spanned, moved anchors go back to BigWigs' defaults.

## What it leaves alone

- Anchors the player dragged, and anchors set on a custom parent frame in BigWigs' options.
- The full-screen flash and the pulse icon (`Plugins/Flash.lua`, textures of UIParent itself).
- The proximity window (`Plugins/Proximity.lua`, made on first use, saved as `GetLeft`/`GetTop`).
- The loader's notice popups (`Loader.lua`, `API.lua`, unnamed, `CENTER`) and the AceGUI options window (`Options/Options.lua`).

## Diagnostics

`/offhand diag` shows `BigWigsAnchors=<moved>/<total> BigWigsFound=<n|->`: the anchors currently moved,
and how many anchors the one search found (`-` before it ran).

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against BigWigs commit 4af985ef (github.com/BigWigsMods/BigWigs; `BigWigs.toc` lists interface 16001, Forever runs `Init_Camelot.lua`) and LittleWigs commit 3350d92.
- Automated tests pass (tests/bridge-bigwigs.lua). Live Forever QA is pending.
