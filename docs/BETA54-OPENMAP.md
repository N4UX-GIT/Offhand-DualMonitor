# Beta 54 investigation into OpenMap moving between displays

## What the report establishes

The player ran Forever 1.60.1.71427 with Offhand 2.1.5-beta.54, Companion 2.1.9-beta.9 and OpenMap 0.8.19.2. In the supplied diagnostics the game occupied the left 2560 × 1440 screen. The 1920 × 1080 workspace began at (2560, 2) on the right. Both rectangles matched their actual bounds. Windows scaling was 125% on both monitors. UIParent had an effective scale of 0.620 and a width of approximately 3854 UI units.

The active and preferred Edit Mode layouts matched. Account setup was complete, no resume step was pending, and the disk and active revisions were both 1044. This is a snapshot after the reported trouble. It cannot establish whether earlier work was lost, whether the setup wizard reopened, or which UI changed. The report identifies EllesmereUIChat. It omits Shifter status, map scale, original map coordinates and the exact saved settings before the jump.

## What to try on the published build

1. Keep the player's profiles and calibration. Before making changes, record the current map size setting and whether **EllesmereUI → Quality of Life → Shifter → Enable Shifter** is on. If enabled, check whether **World Map** is listed under **Reset Specific Window**. Leave the list unchanged. Temporarily turn off **Enable Shifter** for the comparison.
2. Outside combat, open the windowed World Map on the span. Run `/offhand recovermap offhand`. This moves the map to the workspace and may fit it to the available area. Leave its scale unchanged during the comparison.
3. Try the bags and Character panel, resize from each corner, close and reopen the map, then run `/reload`. Record which action first changes the position. If only Shifter triggers the jump, the player can keep it off or clear just its World Map position and zoom through **Reset Specific Window**. That last option removes the Shifter map preference and reloads the UI.
4. If the HUD itself shifts again, capture `/offhand diag full` before recalibrating and again after the reload, plus the name of the UI or setup screen that opened. Compare the HUD scale, setup and resume lines, profile, layout ID and persistence revisions. Avoid asking for raw account files or a fresh profile.

## Reproduction and local changes

The baseline was the published tag `v2.1.5-beta.54` at `1114ece1`. These are Lua replays with simulated frames and synthetic positions. The player did not supply the numerical map coordinates in these examples.

| Trigger | Published behavior | Local candidate |
| --- | --- | --- |
| Offhand map slider from 100% to 85%, top left (2300, 900), 1100 × 600 window | Reused map units, giving (1955, 765) in UIParent units. The seam was at 2202.15. Relayout and reopening preserved the displacement. | Rebase the point and scale together. The top left stays at (2300, 900). |
| Same start, 150% scale, no competing mover | The top became 1350, above the 1238.71-unit desktop. OpenMap queued a reset of its position, size and scale. | Fit the anchor before the provider's off-screen check. Preserve the requested scale and custom dimensions. An oversized fixed window can still extend past the workspace. |
| Another writer moves the map during a corner resize | OpenMap suspends placement, then saves the temporary point at release. Normal resizing and panel updates after release worked in isolation. | When a fully contained window changes size and loses its expected edges, restore the original workspace at release. A normal grip keeps its fixed edge. A displaced grip with both horizontal edges lost falls back to the prior left edge. |
| Legacy 70% HUD scale followed by native 62%, fixed map scale | The seam moves from 1950.48 to 2202.15. A saved left edge of 2010 now straddles it. Setup remained complete in the simulated migration. | When an unchanged owner save matches a previously contained workspace snapshot, translate its old offset to that workspace. The left edge became 2269.35. A new Mainhand position won over the old snapshot. |

Beta 53 and 54 have identical map scale controls. Beta 54 added automatic native scaling for Forever profiles with an unmarked 70% HUD setting. Earlier profiles cannot distinguish a deliberately chosen 70% from the old default. Whether this player had that setting is unknown. The patch leaves setup, calibration, HUD scaling preferences and EllesmereUI's data untouched.

The candidate's `/offhand diag full` prints the map anchor in provider units, live rectangle in UIParent units, scale, Auto-Fit, anchor agreement and optional Shifter pin flags. The extra report is read-only. A valid viewport can coexist with a displaced window.

## Evidence and remaining work

- The shared knowledge query for Forever 71427 returned ownership guidance. The local compatibility inventory flagged OpenMap 0.8.19.1 → 0.8.19.2 and EllesmereUI 10.2 → 10.2.2 on December 20. The reviewed OpenMap window source is identical across 0.8.19, .1 and .2. See [the source hashes](../scripts/test-openmap-providers.py) and [the replay](../tests/support/openmap-provider-replay.lua). The local inventory describes build 71542. It cannot confirm the reporter's EllesmereUI version.
- Additional fresh-process replays serialized the OpenMap window settings and Offhand snapshot between Lua processes. The published recovery command held through two reopens in both quest width modes. Patched scale and geometry cases held through the same simulated restarts. These tests bypass WoW's actual disk writer.
- An isolated replay used the local EllesmereUIQoL 10.2.2 Shifter hook on an unprotected frame double, with a test pin at (1700, 880). At 100%, Shifter could move the map while sizing. Beta 54 committed the pin. The candidate restored the correct point at release in both hook orders. The map can still move during the gesture. At 150%, even a temporary pin can cause OpenMap's own off-screen reset on Show or panel reflow in both versions. Disabling Shifter and recovering the map restored stable placement in this test. The candidate does not change a second addon's pin, cancel vendor timers or take over its controls.
- [Beta 54 RC2](BETA54-RC.md) tested workspace restarts on Forever 71542 with two 2560 × 1440 displays, Mainhand on the right. That pass missed the mixed-height, right-workspace upgrade and competing resize hooks. The changed candidate needs fresh live backpack and workspace restart evidence. Repeat with both quest width modes, fixed and Auto-Fit settings, Shifter off and on, ordinary and interrupted corner drags, map moves to each screen, bags, Character, reload, logout and restart. Capture the new diagnostics at each failure. Reporter confirmation remains open.
