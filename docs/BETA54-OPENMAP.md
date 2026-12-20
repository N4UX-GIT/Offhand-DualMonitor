# Beta 54 investigation into OpenMap moving between displays

## What the report establishes

The player ran Forever 1.60.1.71427 with Offhand 2.1.5-beta.54, Companion 2.1.9-beta.9 and OpenMap 0.8.19.2. In the supplied diagnostics the game occupied the left 2560 × 1440 screen. The 1920 × 1080 workspace began at (2560, 2) on the right. Both rectangles matched their actual bounds. Windows scaling was 125% on both monitors. UIParent had an effective scale of 0.620 and a width of approximately 3854 UI units.

The active and preferred Edit Mode layouts matched. Account setup was complete, no resume step was pending, and the disk and active revisions were both 1044. This is a snapshot after the reported trouble. It cannot establish whether earlier work was lost, whether the setup wizard reopened, or which UI changed.

The player later confirmed that EllesmereUI Shifter was enabled. The map stayed where dragged until resized or until another window opened. They also saw jumps with the stock map and a map addon they called Titan. After disabling Shifter, the first recovery attempt reported unreadable bounds. Reopening the map and retrying recovery centered it on Offhand and resizing held. Both the mover setting and the saved map position changed during this comparison. We have no result yet with Shifter re-enabled.

The player recalled choosing Balanced then Compact with the map closed. [The wizard](../UI/Wizard.lua) sets 65% and 56% for those HUD presets. The 0.620 effective scale in the diagnostic is a separate observation. The original map position, zoom, Shifter preferences and exact sequence of scale changes remain unknown.

## What to try on the published build

1. Keep the working profiles, calibration and HUD scale. With Shifter off, resize the restored map, open Professions or Talents, open Character separately, then reload. Note the first jump, if any.
2. For a controlled comparison, change only **EllesmereUI → Quality of Life → Shifter → Enable Shifter**. Repeat those steps without running recovery again. If the jump returns, turn Shifter back off. A saved Character position can still cause docking even when the map has no pin.
3. If the window needs recovery, disable the competing mover, close and reopen the windowed OpenMap outside combat, then run `/offhand recovermap offhand` once. This command can refit OpenMap. It does not apply to the stock map. An optional **Reset Specific Window → World Map** in Shifter removes only its map position and zoom, then reloads the UI. Try this only if willing to lose that preference.
4. If the HUD itself shifts again, capture `/offhand diag full` before recalibrating and again after the reload, plus the name of the UI or setup screen that opened. Compare the HUD scale, setup and resume lines, profile, layout ID and persistence revisions. Avoid asking for raw account files or a fresh profile.

## Reproduction and local changes

The baseline was the published tag `v2.1.5-beta.54` at `1114ece1`. These are Lua replays with simulated frames and synthetic positions. The player did not supply the numerical map coordinates in these examples.

| Trigger | Published behavior | Local candidate |
| --- | --- | --- |
| Offhand map slider from 100% to 85%, top left (2300, 900), 1100 × 600 window | Reused map units, giving (1955, 765) in UIParent units. The seam was at 2202.15. Relayout and reopening preserved the displacement. | Rebase the point and scale together. The top left stays at (2300, 900). |
| Same start, 150% scale, no competing mover | The top became 1350, above the 1238.71-unit desktop. OpenMap queued a reset of its position, size and scale. | Fit the anchor before the provider's off-screen check. Preserve the requested scale and custom dimensions. An oversized fixed window can still extend past the workspace. |
| Another writer moves the map during a corner resize | OpenMap suspends placement, then saves the temporary point at release. Normal resizing and panel updates after release worked in isolation. | When a fully contained window changes size and loses its expected edges, restore the original workspace at release. A normal grip keeps its fixed edge. A displaced grip with both horizontal edges lost falls back to the prior left edge. |
| Map closed during Balanced to Compact, saved at (2200, 850) | The seam moved from 2100.51 to 2438.10. At fixed scale, x stayed at 2200 and the map straddled it. Auto-Fit clamped x to 2438.10. | With a matching workspace snapshot, opening manually restored (2553.57, 986.61) in both modes. Without one, fixed scale kept the old point and Auto-Fit clamped it. Recovery remains available when intent is unknown. |
| Legacy 70% HUD scale followed by native 62%, fixed map scale | The seam moves from 1950.48 to 2202.15. A saved left edge of 2010 now straddles it. Setup remained complete in the simulated migration. | When an unchanged owner save matches a previously contained workspace snapshot, translate its old offset to that workspace. The left edge became 2269.35. A new Mainhand position won over the old snapshot. |

Beta 53 and 54 have identical map scale controls. Beta 54 added automatic native scaling for Forever profiles with an unmarked 70% HUD setting. Earlier profiles cannot distinguish a deliberately chosen 70% from the old default. Whether this player had that setting is unknown. The patch leaves setup, calibration, HUD scaling preferences and EllesmereUI's data untouched.

The candidate's `/offhand diag full` prints the map anchor in provider units, live rectangle in UIParent units, scale, Auto-Fit, anchor agreement and optional Shifter pin flags. The extra report is read-only. On Forever, an enabled Shifter with a saved map position or zoom now triggers a compatibility notice outside the native Gamepad interface. A Character pin alone appears only in diagnostics.

## Invite near the upper right of Mainhand

The span center is x=2240 physical pixels, inside the left game display and 960 pixels to the right of its center. A native top-center dialog can therefore look like a top-right game popup. The [native dialog replay](../tests/forever-native-dialogs.lua) checks 65%, 56% and 62%. An eligible party invitation reached x=1280. A blocked combat prompt stayed at x=2240 until combat ended. Existing placement safeguards remain in effect.

The [71427 popup stack](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_StaticPopup/StaticPopup.lua#L836-L879) can also use another parent or inset. Shifter 10.2.2 lists GuildInviteFrame. Its reviewed list omits the ordinary party popup pool and LFGInvitePopup. The report leaves the invitation kind and combat state open. On the candidate, capture the State and Invite placement lines from `/offhand diag full` while the prompt is visible and note whether it recenters after combat. The diagnostic omits invite contents and sender information.

## Evidence and remaining work

- With OpenMap hooks absent on the test frame, the reviewed Shifter hook changed a requested map x=2300 to a saved x=1700. Disabling Shifter allowed x=2300. With no map pin, a visible pinned Character frame instead caused an anchor to its right edge. The same saved-point mechanism could move a simulated GuildInviteFrame.
- In a separate trial a Shifter zoom of 90% took effect during a corner resize while OpenMap stored 100%. Switching off Shifter left that live scale in place. The published command returned the generic bounds failure until reopening. The candidate identifies the scale mismatch and likewise leaves the save alone. This reproduces a possible cause of the first failure. Other failures also produced the old generic message.

- The shared knowledge query for Forever 71427 returned ownership guidance. The local compatibility inventory flagged OpenMap 0.8.19.1 → 0.8.19.2 and EllesmereUI 10.2 → 10.2.2 on December 20. The reviewed OpenMap window source is identical across 0.8.19, .1 and .2. See [the source hashes](../scripts/test-openmap-providers.py) and [the replay](../tests/support/openmap-provider-replay.lua). The local inventory describes build 71542. It cannot confirm the reporter's EllesmereUI version.
- Additional fresh-process replays serialized the OpenMap window settings and Offhand snapshot between Lua processes. The published recovery command held through two reopens in both quest width modes. Patched scale and geometry cases held through the same simulated restarts. These tests bypass WoW's actual disk writer.
- An isolated replay used the local EllesmereUIQoL 10.2.2 Shifter hook on an unprotected frame double, with a test pin at (1700, 880). At 100%, Shifter could move the map while sizing. Beta 54 committed the pin. The candidate restored the correct point at release in both hook orders. The map can still move during the gesture. At 150%, even a temporary pin can cause OpenMap's own off-screen reset on Show or panel reflow in both versions. Disabling Shifter and recovering the map restored stable placement in this test. The candidate does not change a second addon's pin, cancel vendor timers or take over its controls.
- [Beta 54 RC2](BETA54-RC.md) tested workspace restarts on Forever 71542 with two 2560 × 1440 displays, Mainhand on the right. That pass missed the mixed-height, right-workspace upgrade and competing resize hooks. The changed candidate needs fresh live backpack and workspace restart evidence. Repeat with both quest width modes, fixed and Auto-Fit settings, Shifter off and on, ordinary and interrupted corner drags, map moves to each screen, bags, Character, reload, logout and restart. Capture the new diagnostics at each failure. Reporter confirmation remains open.
