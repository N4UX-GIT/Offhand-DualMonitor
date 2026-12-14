# Beta 51 candidate | Forever QA

Candidate `forever-03` extends the [shared addon resilience checks](ADDON-RESILIENCE.md)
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

This candidate targets Forever 1.60.1.71346, Interface 16001, with Windows Companion 2.1.9-beta.7. The last live restart record used OpenMap 0.8.18. Keep both active release scopes pending until the [Forever release pass](COMPATIBILITY.md#forever-release-pass) covers the actual candidate ZIP.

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
