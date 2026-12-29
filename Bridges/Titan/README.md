# Titan Panel short bars

The existing popup exclusion preserves registered Titan bar roots, including
full-width bars. During startup the bridge also protects movable short bars
from a temporary reduction in the UI dimensions. [Titan Panel 9.3.7](https://www.curseforge.com/wow/addons/titan-panel/files/9656248)
selects the active BarVars table before SetStrata. ShowPlugins then calls
CheckBarBounds and saves offsets through SetBarPos. [Titan Panel Offhand 0.2.0](https://www.curseforge.com/wow/addons/titan-panel-offhand/files/10045475)
adjusts normal bars but also requests a redraw of all bars.

The bridge remembers only the first profile in memory. A matching right or
top edge correction must be observed while the original position exceeds
the temporary bounds. One second after the first world entry, the original
bar must fit wholly on a single active display and the affected dimensions
must have grown. A changed anchor, size, scale, frame or profile cancels
the repair. The guarded point update precedes Titan's own save. If the
saved coordinates do not match, the frame returns to its prior anchor.
The bridge never resets a profile or stores a second copy between sessions.

Use Offhand diagnostics to check TitanShortRestores. A bar already displaced
in the saved profile must be repositioned once. Moving a bar during normal play
and switching to a smaller unspanned window remain Titan's decisions.

## Evidence on 29 December 2026

Forever 1.60.1.71619, Beta 56 candidate based on c6dcd9b1, Companion 2.1.9
Beta 10, both providers above, idle level 26 druid in Hillsbrad, no combat.
The prior zones-border-layout-qa9e installation was set aside. The game was
on a 2560 by 1440 display with a 1440 by 2560 portrait workspace to the right.
Tested Bridge.lua SHA-256 4D83BA1828AE3E27634D1A909652351047DC0D2C4D09FF07137DBE06943FDE6F.

A normal reload preserved all three bars before the fix. A temporary QA addon
then doubled UIParent scale only during Titan's profile initialization,
reducing UI width from 3047.6 to 1523.8 units. It restored the original scale
before the next frame. The unpatched client kept short bar 2 at x=1213 instead
of 1509 and short bar 3 at (1339,951) instead of (2644,1209). Bar 1 stayed put.

With recovery active, the same forced reload restored bars 2 and 3. After
deliberately moving and resizing through the probe, the final bridge recovered
(1430,581) and (2570,1209) from (1188,581) and (1314,951). Bar 1 stayed at
(253,482). Widths stayed 238, 335 and 209. A subsequent normal reload removed
the injected scale change and preserved all three positions with zero repairs.
Frame traces, screenshots and saved offsets agreed. No corresponding errors
were found in BugGrabber. The client was closed and the prior installation,
display selection and backed-up settings restored.

The physical stacked 4K pair and the reporter's original startup sequence
remain unverified. The controlled test demonstrates the failure mechanism.
The stacked half-width workspace, hidden bars, conflicting moves, rejected
writes, profile replacement and combat deferral are covered by simulations
in tests/bridge-titan.lua. Recovery skips combat without a delayed retry.
