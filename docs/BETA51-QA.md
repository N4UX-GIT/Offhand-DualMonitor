# Beta 51 candidate | Forever QA

Candidate `forever-04` tests two fixes from the `forever-03` live run.
The earlier candidate extended the [shared addon resilience checks](ADDON-RESILIENCE.md)
from `forever-02` across the [bridge inventory](BRIDGE-AUDIT.md).
Repeat both release scopes on this build. Include `Core/AddonResilience.lua`,
`Core/Bridges.lua` and `Core/PopupBounds.lua` in both source fingerprint lists
when recording the new live observations.

Check initial load and a layout change with an alert, a secondary popup,
a bag and a map. Verify a manually added window still yields to a user move.
Check the Narcissus guide after a sizing reset and the MapWise sidebar after
expansion. Reopen Angler's Journal on a short display. Compare
`/offhand diag addons` before and after. Record the exact vendor versions
available for each case and defer any unavailable cases explicitly.

This candidate targets Forever 1.60.1.71346, Interface 16001, with Windows Companion 2.1.9-beta.7. Follow the [Forever release pass](COMPATIBILITY.md#forever-release-pass) for the exact ZIP.

## December 14 | forever-04

Private addon build `b00ae891`, SHA-256
`e53e21d5ba91ccccf2aa66b9de1d5f674794443903adfc77cfd7405415251d9c`.
Compared the installed `forever-03` against the new checkout before the
swap. Only the recovery module and English messages differed in the
runtime source. Preserved the previous install outside AddOns and copied
Companion state into the staged addon. Verified the archive against the
commit and compared it with the new installation.

**Regression coverage.** Both failures reproduced before the fix. The
0.8.19 replay uses OpenMap's own option setter with an open quest pane.
The previous observer only armed a fit on show or span. It now checks a
settled size change at the provider's saved anchor on the existing tick.
The replay also checks deferral during combat and held input, stability
after fitting, and numeric scale opt-out. Mainhand recovery previously
validated only the title. It now reduces the inset when possible, scales
oversized windows and checks all four edges before accepting the move.
The 1149 × 1568 test covers both 0.78 and 0.75, plus an impossible fit.
An additional local Lua sweep varied four widths, six heights, seven
scales and four map sizes. All 560 feasible placements stayed inside the
destination. All 112 cases with a 149-unit destination height failed
without changing the saved point, size or scale. These are simulations.

**Live status.** The backpack, both full restarts, live widening and
Mainhand recovery still need a run on this ZIP. The existing receipts
describe the previous build.

## December 14 | forever-03 live results

Tested `forever-03` from `6387cc41`, SHA-256
`8d5752570b23b6338ce2893992672320002de0f9517a9c7a739e612ccd93e2fe`.
The installed Beta 50 `suite-hud-2` also had separate HUD editor code.
It was backed up outside AddOns and the generated Companion state was preserved.
The new build prompted for HUD setup. Selecting **Later** kept the current layout.
The keyboard session used Store Companion 2.1.9-beta.7, a 1440 × 2560 left
workspace and 2560 × 1440 Mainhand on the right. Positions below are physical
pixels from the lower left of the 4000 × 2560 span.

**Backpack passed.** With Baganator 874 disabled for this character, the native
combined backpack appeared on Offhand after reload. Re-enabled Baganator with
the bag visible and merchant closed. After reload the populated Single view
was at (894, 15) before any bag input. The bound B key left it there with
`keepBagToggleOpen` enabled. After clicking Close and reloading, it stayed
closed until B reopened it at (894, 15). The initial position before changing
providers had been (886, 27). [Backpack receipt](../tests/compatibility/forever-backpack-release.json)

**OpenMap 0.8.19, API 1.7.** With the 1149 × 1568 custom size, widening off
and the pane closed across reload, Offhand reported `setting-outer` and
accepted 0.78 scale before the first pane toggle. Mainhand title recovery
returned success. The map was 1092 × 1491 and the lower edge remained 74
pixels below the desktop after 18 seconds. The [title recovery contract](../Bridges/OpenMap/README.md)
only requires a reachable title on Mainhand. Auto Fit recovered the entire
map at scale 0.73823 with a 1034 × 1411 rectangle. Dragging the title back
to the portrait workspace restored 1411 × 1925 at scale 1.00743.
Opening the pane kept that width. Switching widening on while open added
333 logical units and put the left edge at −190. Combat began during this
transition. The same overflow reproduced out of combat after a fresh launch.

**Open issue when widening changes.** At 04:09:50, explicitly moving the
expanded map to Offhand with widening off left 14.6 pixels on each side.
The provider's own `widenForLog` option setter changed the live setting to
true at 04:09:52. With Auto Fit enabled the 1820-pixel window still started
at −190 at 04:10:04. The bridge reported `setting-body` and its scale
control remained available. Hiding the map and reopening with M at 04:10:16
fitted it at x=0, width 1411. A separate explicit Auto Fit also worked.
This identifies a missing refit after a live change in width. The width
decision itself was correct. Recheck the setting with the pane open on both
sides of the span before recommending a fix for this specific case.

**Widening on, pane initially closed.** After the first full restart,
the saved dimensions were still 1149 × 1568. The contract reported
`setting-body` with zero reserved width. Setting scale 0.70 and moving to
Offhand succeeded before the first toggle. Opening the pane changed the
reserved width to 333 and increased the physical width from 980 to 1264.
Auto Fit produced 1411 × 1493. Two temporary holds through OpenMap's API
made the scale control unavailable until the last release. The rectangle
stayed unchanged. A title drag to Mainhand fitted the expanded map at
1333 × 1411. Restored widening off, moved to Offhand and clicked the
map close button. M reopened the full window with the quest pane expanded.

**Two full restarts passed for the active providers.** Quit fully each
time, launched Forever from Battle.net and entered the same character.
Waited for the single-display UI before manually choosing **Span WoW Now**.
Compared native 4000 × 2560 captures before panel input. The first restart
kept the quest pane closed with widening enabled. The second restored the
original expanded pane with widening disabled. Both kept Baganator and
Chattynator 249 open and Character and Collections closed.

| Physical measurement | First restart | Second restart |
|---|---|---|
| Map position and size | (0, 1038), 1094 × 1493 | (15, 606), 1411 × 1925 |
| Backpack position and size | (894, 15), 531 × 583 | (894, 15), 531 × 583 |
| DefaultUIPlusPlus 0.8.2 Character on C | (1440, 766), 415 × 553 | (1440, 766), 415 × 553 |
| Game and workspace | (1440, 6), 2560 × 1440 and (0, 0), 1440 × 2560 | Same |

The game and workspace matched the live viewport plan within one physical
pixel. Effective UI scale held at 0.365625. Comparing the map header, bag
header and chat controls over ±10 pixels gave the best match at zero offset
on both runs. The second run also matched the quest pane at zero offset.
C reopened the replacement Character pane on Mainhand at its earlier
position. [Restart receipt](../tests/compatibility/forever-workspace-restart.json)

**Cleanup and limits.** Restored the original backpack coordinates through
the guarded placement and panel save paths after the restart comparisons.
After the final clean quit the saved bag position and character addon list
matched the backup. The OpenMap anchor and 1149 × 1568 dimensions matched
the original with a scale difference below 0.000001. Battle.net and
Companion remained open. The final report showed 67 integrations, six saved
rules and zero active issues. BugGrabber remained at 107 records through
session 1723 with no new entry. No blocked action was observed. The local
taint log predates the run. A separate disabled `Offhand_UserMedia` package
uses schema 1, which both the previous and current reader reject.

The native Character pane, controller, instance transitions, alternate
monitor arrangements, combat safety and manual rules remain unverified.
Narcissus was disabled and MapWise and Angler's Journal were unavailable.
These results cover the local installation. The two release receipts do
not certify the live widening transition or reporter acceptance.

## Why the map broke

The [public API](https://github.com/openmap-world/openmap/blob/bd241ab0569f8c37ac732295188cbb5a3e70d43f/OpenMap/API.lua#L167-L173) exposes docking ownership. Offhand still needs the vendor's window settings to move, size and restore its compact map. OpenMap 0.8.18 and 0.8.19 both use API 1.7. The saved pair of numbers stayed the same while the meaning of the first number changed.

| OpenMap | Meaning of saved width with quest log open | Example for 1152 saved and 333 reserved |
|---|---|---:|
| 0.8.15 | Entire window | 1152 |
| 0.8.16 through 0.8.18 | Map body | 1485 |
| 0.8.19 with widening off | Entire window | 1152 |
| 0.8.19 with widening on | Map body | 1485 |

With the log closed both modes measure 1152. Beta 50 saw no way to distinguish them until the log was opened. It withheld scaling and recovery even after repeated observations. [Window.lua](https://github.com/openmap-world/openmap/blob/bd241ab0569f8c37ac732295188cbb5a3e70d43f/OpenMap/Map/Window.lua#L18-L21) declares the setting on the module. [The width calculation](https://github.com/openmap-world/openmap/blob/bd241ab0569f8c37ac732295188cbb5a3e70d43f/OpenMap/Map/Window.lua#L142) uses its live value.

[Contract.lua](../Bridges/OpenMap/Contract.lua) now checks the active module declaration and the current boolean, independently of the patch label. A leftover saved key alone cannot select the mode. Live geometry still has to agree when a saved size exists. Conflicts use the existing two-sample observation path. Unknown partial widths yield to the provider. Changing modes invalidates stale observations. Restoring a custom size after a vendor reset requires a matching snapshot mode on switchable providers. The ordinary map diagnostics include the API and width decision when the provider is active.

**Future updates**

1. Ordinary CI uses `python scripts/test-openmap-providers.py --warn-latest` to flag an unfamiliar stable Forever ZIP. Only reviewed, SHA-256-pinned source runs in the replay. Promotion still requires `--check-latest` and matching live evidence.
2. Check whether the new release changes the settings schema, width arithmetic, options setter, docking, drag or reset behavior. Add the reviewed source to the [runner](../scripts/test-openmap-providers.py) and expected dimensions to the [replay](../tests/support/openmap-provider-replay.lua). Keep the [future-provider simulations](../tests/openmap-recovery.lua) for unknown versions and incompatible shapes.
3. The durable upstream improvement would be a versioned public getter returning the effective outer rectangle, scale, reserved quest width and ownership, plus a validated placement request and change notification. These are proposed capabilities. Until available, keep vendor assumptions in the bridge and avoid taking a permanent docking hold.

## Verify on Forever

- **Workspace.** With a 4121 × 1440 span and 2560 × 1440 game on the left, reload and enter and leave an instance. Capture `/offhand diag full` before and after settling. WorldFrame and OffhandCanvasFrame should both match their planned rectangles within one physical pixel. The right canvas should begin at 2560 and reach the top. Confirm the effective scale stays at the player's setting. Repeat with stacked and multi-workspace displays, after combat and during a new span. Single-screen mode should leave the background hidden.
- **OpenMap.** For each value of “Widen the window for the quest log”, start with a saved custom size and the pane closed. Before opening the pane, test scale and explicit move. Toggle the pane, change the setting while open, drag between displays, use Auto Fit, reopen, and repeat the restored-window restart and late span. Check the title and the full outer rectangle, including the quest log. Confirm a held window stays under its owner's control until the last holder releases. Record map version, width decision, starting and final dimensions, and any blocked actions.
- **Backpack and persistence.** Run both release scopes on the same ZIP as the map tests. Repeat after a full restart. Keep the existing 0.8.18 record until replacement observations exist.

## Capture a report

Start one capture out of combat. It ends on read, at 120 seconds or after 24 lines. Read again to redisplay the last capture of that type before reload. No payloads, character identifiers or error stacks are collected. Attach the first complete error separately.

| Scenario | Start before the interaction | Finish and display |
|---|---|---|
| Dungeon | `/offhand diag dungeon capture` | `/offhand diag dungeon` |
| Merchant | `/offhand diag merchant capture` | `/offhand diag merchant` |

**Dungeon.** Compare similar pulls with the map closed and open, then vary the bags while holding the map state constant. Repeat with each addon alone. Each combat boundary reports cumulative spell changes, bag events, visible native roots and Offhand follow counters where available. The last spell change has a relative timestamp. Tracked replacement bag counts are sampled outside combat. Zero glide requests rules out an Offhand follow request in that interval only. Count changes cannot identify a slow callback. Keep the item-context and map-pan errors separate.

**Merchant.** Read while the problem is visible, before Restore. Compare MERCHANT_SHOW, next frame, 0.15, 0.75 and 2 seconds, then the final sample or MERCHANT_CLOSED. Check visibility, alpha, anchor, UIParent-unit bounds, containment and whether a saved position exists. A transition from full to partial or outside suggests a later layout change. A missing show event or a hidden root needs a different investigation. Capture `/offhand diag panels` for other roots. The trace never opens, closes or moves the merchant.
