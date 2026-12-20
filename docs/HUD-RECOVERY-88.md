# Forever candidate 88, 20 December 2026

**Decision.** Keep this as an internal candidate for the tested Forever workflows. Repeat cold DPP startup and display transitions before a public release. A brief cooldown displacement and a failed first resize still warrant attention. No claim of combat safety, reporter acceptance or complete cross-client coverage.

- Client Forever 1.60.1.71542, Companion 2.1.9-beta.9 and Offhand 2.1.5-beta.53 hud-recovery-88. ZIP SHA-256 `cbdf930655acc800da609805806e6e5318eddded22a85d36df7dbcbe81e9c015`. The six manifest labels and the LibQTip bridge, boss visibility check and English warning were the changes from [87](HUD-RECOVERY-87.md). See the [report review](COMMUNITY-REVIEW-2026-12-20.md).
- Companion SHA-256 `71abb17940c44bbee407bb6aa3b58f26e5b53b49272996d9ff936786bdf38329`. Three physical 2560 × 1440 landscape displays at 100% Windows scaling. Mainhand was the center or left display. Single-monitor checks used a maximized window with 2560 × 1369 client area. All coordinates below are rounded physical pixels from bottom left. Clock times are local.
- A temporary addon recorded visible bounds, layout export differences and provider state. It exercised the actual panel buttons, APIs and Offhand drag-stop path with injected drop coordinates. Physical mouse capture, combat, flight, encounters and controller behavior are separate checks. Keyboard input exercised C, B and M. Some saved panels deliberately occupied the same space to expose persistence errors.

## Display and panel checks

On the 6120 × 1440 custom span, Mainhand ran from x=2560 to 5120. Two 1000 × 1080 workspaces started at x=0 and x=5120. Under the new Modern-based HUD, the Edit Mode boss preview was at x=4737, width 257, fully inside Mainhand. With unmodified Modern on the span it had been at x=5737 on 87. The active HUD matters. Character returned to (5240,709) on the right after reload at 13:34:41 and to (120,709) on the left after the reverse transfer. The measured 757-pixel window has 77 additional pixels of tabs. See [87](HUD-RECOVERY-87.md) for the smaller workspaces and the initial resize that reverted.

On the reversed 5120 × 1440 span with Mainhand left, both columns below matched after closing and reopening the corresponding view. The map used the native presentation. Spellbook and Talents share PlayerSpellsFrame.

| View | Mainhand x,y | Offhand x,y |
| --- | --- | --- |
| Spellbook | 192,378 | 2680,426 |
| Talents | 192,392 | 2680,440 |
| Group Finder | 192,600 | 2680,648 |
| Map | 19,730 | 2584,14 |
| Social | 192,432 | 2680,480 |
| Collections | 192,515 | 2680,563 |

Character moved from (192,661) to (2680,709), which matched after reload at 13:39:35. Action button 1 and player started at x=559 and x=642. The equivalent positions on the center Mainhand of the custom span were x=3119 and x=3202. Both temporary HUDs were removed only after comparison with their creation exports. Original five exports matched afterward. On reversing sides again the previous positions persisted until loading the new Companion topology via Reload UI. The original display pair was restored with Mainhand right.

## OpenMap and backpack

OpenMap 0.8.19.2 with widenForLog enabled recovered to Mainhand at x=2574 and back to the workspace at x=14. At 13:41:23 it retained (14,71) 2531 × 1340 across reload. Collapse produced (329,71) 1902 × 1340 at 13:41:25. It retained that after reload at 13:41:37. Expansion returned to the original geometry. Stored width stayed 1006 while actual width was 1006 or 1339. These observations cover panel recovery and quest-log sizing. They do not test moving between zones or third-party window managers.

13:41:38 Blizzard combined bag 2030,14 516x416. Enabled Baganator with the native panel visible. At 13:41:48 and 13:41:53 the vendor bag was 2022,14 523x574 before bag input and the native panel was absent. 13:41:56 and 13:41:58 visible at 2022,14 with keep-open on before and after pressing B, bound to OffhandWorkspaceToggleKey. 13:41:59 vendor close X hid it. Reload at 13:42:11 still closed. B at 13:42:12 reopened 2037,26 523x574 exactly to the seam. After reload at 13:42:22 it had margin at 2022,26. Live character outside combat on a 5120x1440 span. Physical coordinates measured from lower left by a temporary addon. It activated the vendor close button and saved the character addon selection. B was keyboard input. No new recorded Lua errors.

## Exit and restart

The process changed from 14436 to 25684. 13:42:24 expanded OpenMap 14,71 2531x1340, Baganator 2022,26 523x574, Chattynator 1979,36 521x1380, Blizzard Character 120,709 757x581. All four matched on reload at 13:42:33. C closed Character, then reloaded. At 13:42:50 Character was closed. The other three retained their positions. Group Finder 120,648 550x642 and Collections 120,563 844x727 were also visible. Restored and maximized on one monitor, exited at 13:43:13 and relaunched via Battle.net. 13:45:03 after login and re-span, before any panel input, all five visible panels matched the pre-exit bounds above. Character remained closed. At 13:45:05 C had restored it to 120,709 757x581. Two 2560x1440 monitors with Mainhand on the right. Compared the visible Chattynator window referenced by its hyperlink handler. Physical pixels rounded to the nearest integer. This tested persistence of overlapping saved windows. No new recorded Lua errors. The closed Spellbook and Social positions were stored. Their visible positions after full restart were not sampled.

## DPP 0.8.7

With map keep-open temporarily off, M advanced from the native map to DPP's small map. A helper-only check for a direct CloseButton failed, so that path is unverified. The native key cycle, a reload with the small map visible, and a fresh span from maximized single were successful. Terrain, the Valley of Heroes label and the player marker were visible on Mainhand. From 13:49:15 before Apply through 13:49:29 after Edit Mode, the small map remained at (2594,660) with a 516 × 348 frame. The 1814 × 1210 child covered its clip. Personal resources stayed at x=3228 and chat at x=2602. Chat y changed from 67 to 42 on applying the saved HUD. No repeat cross-seam chat jump was observed on Edit Mode exit.

**Transition caveat.** A direct provider switch on a spanned Modern preset left cooldowns by the seam and the bag controls overlapping the main bar until the matching DPP HUD was activated. On the separate maximized-to-span run, the first changed sample was pending with unshifted chat and resources. They reached Mainhand at the next sample. Essential cooldowns passed through x=2472 and utility through x=2520 at frame 405. By frame 408 they were at x=3724 and x=3772, before Apply. The timestamps were 1.72 seconds apart, including a slow resize. This is not a frame-perfect transition. An immediate competing projection during DPP's deferred MovedRects read risks restarting its layout search. Steady-state performance and a user's reported FPS loss cannot be inferred from these intervals.

## Package verification

The fresh-live checker matched the installed runtime, ZIP digest, [backpack evidence](../tests/compatibility/forever-backpack-release-hud88.json), [restart evidence](../tests/compatibility/forever-workspace-restart-hud88.json) and installed OpenMap. Six addon manifests, 284 Lua files, 298 Lua suites and 79 Python tests passed, including all 18 compatibility checker tests. The bridge inventory and the reviewed OpenMap replays through 0.8.19.2 passed. The separate character logout was checked on [87](HUD-RECOVERY-87.md).

## Test boundary and cleanup

No new recorded Lua error messages on candidate 88. Earlier observer errors are described in [87](HUD-RECOVERY-87.md). The shared knowledge check had declaration gaps. Exact-client source, installed vendors and real frame measurements took priority. Separately, provider simulations covered 20,304 DPP stock and saved cases, 2256 Daylight role copies and 11,280 EllesmereUI selections across 1128 test spans, including portrait. EllesmereUI chose vendor fallbacks 280 times. The bridge contained 140 Healer Hub pet bars. These simulations do not certify those layouts on real portrait hardware or other clients.

At 13:52:14 the game exited normally with Modern, all five original exports matching and DPP enabled. The temporary observer was removed. All 135 protected files matched their pre-test hashes. Offhand and DPP were enabled, OpenMap, Chattynator, Baganator, Daylight and EllesmereUI disabled. The installed addon remained on the tested private candidate. No publication or external posts.
