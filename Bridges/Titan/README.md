# Titan Panel

Use Titan Panel and Offhand alone. Disable Titan Panel Offhand and reload to
use native standard bar fitting. If TitanOffhand is loaded, Offhand yields
standard bars to it. Short-bar startup protection remains independent.

## Standard bars and auto-hide

The bridge follows Titan's Show and Hide calls and Offhand geometry changes.
It fits the original top and bottom anchor pairs to Mainhand, including the
second row at each edge. It respects Titan's scale and row offsets without
changing profile data or requesting a redraw. Hidden displays remain outside
UIParent. The auto-hide buttons follow the corresponding visible rows, even
when Titan scales the display separately from its hover button. Offhand
leaves other anchor owners alone. Diagnostics report TitanBars for fitted
display pairs and TitanShortRestores for successful startup repairs.

## Live pointer and simulated stacked layout on 29 December 2026

Forever 1.60.1.71619, Beta 56, Titan Panel 9.3.7 without TitanOffhand.
Final Bridge.lua SHA-256 D936FAE7865736B6EEAEFCD98F50CBE1E86CB2A0CB09DF719D9DC871D7A6EC8D.
An idle level 26 druid in Hillsbrad was outside combat. A temporary probe
supplied scaled GetGameRect and GetWorkspaceRects results in a window.
Mainhand covered 925.3 by 520.5 UI units below an upper-left workspace
462.7 by 520.5. The remaining upper half was unused. This exercises the
bridge in the live UI, without testing physical 4K monitors, OS scaling or
Companion detection. Separate Lua simulations covered 3840 by 4320 with
a 1920 by 2160 upper-left workspace and bar fitting at 80%, 100% and 125%.

The desktop tool positioned the actual cursor with a one-unit scroll and
a temporary inert wheel binding. No bar clicks or direct calls to enter,
leave, show or hide were used to exercise the rows. At 100% each trigger
and display received OnEnter. Each display received OnLeave and its trigger
returned after 0.50 to 0.51 seconds. The first pass went from top to bottom.
The final pass went from bottom to top. The top row stayed visible through
a normal reload with the pointer over it and hid 0.50 seconds after exit.

Before the fix, reloading with the pointer at the top of the workspace
triggered Titan at y=1041 before the bar moved to y=520.5. No leave event
followed. The bridge now checks fitted auto-hide rows once at startup and
asks Titan to hide any still exposed away from the pointer. Both normal and
forced reloads with the cursor on the workspace ended with all rows hidden.

The forced run temporarily changed UIParent scale during initialization,
reducing its bounds to 462.7 by 253.0. Short bars at (703,343) and (194,806)
snapped to (333,227) and (194,228) and returned to their original positions.
The bar at (92,208) stayed put. Widths remained 111, 129 and 148. The next
normal reload required zero repairs. This was a controlled reproduction of
a transient clamp. The original reporter's startup sequence remains unknown.
No new bridge error was found in BugGrabber. The client was closed, the
probe removed, and the prior installation and 19 settings files restored.

## Earlier live native integration on 29 December 2026

Forever 1.60.1.71619, Offhand 2.1.5 Beta 56 candidate, Companion 2.1.9
Beta 10, Titan Panel 9.3.7, **no TitanOffhand**. Two 2560 by 1440 displays,
Mainhand on the right with gamepad alignment enabled. Tested Bridge.lua
SHA-256 542A60042084A93A65167D9678F2F722F84434C60C12CFBDB7FE6AFD5AAC0555.

- All four displays matched Mainhand x=1950.5 to 3901.0 at scales 1 and 0.8.
  Clock stayed inside the upper bar. At 0.8 the four hover areas covered the
  same rows, each 19.2 units tall. Titan's Hide parked both pairs outside
  the window. Show restored the four bars. A normal reload retained 0.8.
- With all four bars and three custom short bars enabled, a controlled reload
  temporarily reduced UIParent width from 5851.4 to 2925.7 during profile
  initialization. Two repairs restored Mainhand (3450,499) and Offhand
  (1340,650). The other Offhand bar stayed at (499,350). A subsequent normal
  reload retained all positions with zero repairs. Widths stayed 200, 219
  and 240 in Titan's integer display of saved values.
- A temporary probe called the provider's visibility methods and recorded
  frame bounds. An early probe formatting error on an unplaced short bar
  was corrected. No Titan bridge error appeared in BugGrabber. The client
  was closed and the prior installation and backed-up settings restored.
  Combat, other plugin layouts, other Titan versions
  and the reporter's stacked 4K hardware have not been verified live.

## Custom short bars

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

## Earlier controlled short-bar test with the external addon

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
writes, profile replacement and combat handling are covered by simulations
in tests/bridge-titan.lua. Recovery skips combat without a delayed retry.
