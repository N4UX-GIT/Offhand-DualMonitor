# HUD positions during span, selection and editor changes

[Earlier behavior](HUD-TRANSITIONS-LIVE.md) · [Anchor samples](HUD-SETTLE-EVENTS.csv) · [Editor and restore measurements](HUD-SETTLE-LIVE.csv) · [Custom layout coverage](CUSTOM-HUD-LIVE.md)

## Test conditions

Private builds of Offhand 2.1.5-beta.53 on Forever 1.60.1.71542, two physical 2560 × 1440 displays. Maximized single windows gave a 2560 × 1369 game area. Restore Window briefly produces a smaller window before maximize. The 5120 × 1440 span placed Mainhand on the right. Its center was x3840 and the workspace ended at x2560. Coordinates are physical pixels from the lower left.

A temporary observer logged frame boundaries, addon events, early and late update samples and the end of bag processing. It used test bindings for UI actions, including selecting an existing layout through Offhand, approving a displayed prompt, toggling both editors and switching suites by character with a reload. The first DPP approval used the restore prompt. Later manual selections exercised the Offhand handler directly. DaylightUI used its own matched profile and reload. The observer never selected a protected layout without an explicit test action. It did not record video or inspect the game's memory.

In the event CSV each numeric frame column gives the left edge. A dash means no visible rectangle and a blank means no new reading. The clock starts with the first recorded event of each span or reload group. Update numbers restart at reload. The other CSV contains snapshots and uses frame centers for alignment. A synchronous layout call can return before provider callbacks finish. For example EllesmereUI chat briefly read x1286 inside the selection callback on 79, but x2632 in the update trace. The recordings do not cover every rendered frame.


## Changes and observations

* The display path now checks for two agreeing readings 50 ms apart when Companion has an exact two-display match and the UI scale is ready. Uncertain geometry keeps the 750 ms fallback. The bridge receives a notification when geometry settles. Temporary points cover the known single-screen chat, resource and cooldown positions while approval is pending. They yield to custom anchors.
* On 78 the 612 px Blizzard Edit Mode panel opened at x2254, then moved to x3534 after 352–392 ms. The DaylightUI prompt first appeared at x2277 and moved to x3557 after 19 ms. Offhand now handles the panel at the end of native panel placement and the matching DaylightUI popup after it opens. Across 79 and 80 all 16 recorded Blizzard openings first showed the panel at x3534. The matching DaylightUI popup first showed at x3557.
* On 78 the EllesmereUI bottom container, swing timer and buff icons could stay centered at x2560. The two cooldown viewers started at x2441 and x2489 for 121 ms. The bridge now checks for Forever Classic's bar and menu anchors, then reapplies the viewers' own anchors. On 80 the bottom stack, swing timer, buff icons and external defensives centered at x3840 during resize, selection, Blizzard Edit Mode, Unlock Mode, exit and bag checks. They returned to x1280 on single. See samples 242, 244, 247, 249, 250, 252 and 256.
* On 79, following a switch from DaylightUI to DPP, chat returned to x42 on updates 937–938 after exiting Blizzard Edit Mode. The first sample back at x2602 was 710 ms after the first misplaced sample. This was invisible in the before and after snapshots. DPP had recalculated its layout during the second native chat read. On 80 the bridge pairs this notification with the current read and restores chat after DPP attaches the window. Unpaired changes still give DPP time to measure. The regression test in `tests/addon-options-bounds.lua` failed before this change and passed afterward.
* On 80 chat stayed at x2602 once settled through six DPP editor cycles, including three initially, one after reloading while spanned and two after switching from DaylightUI. The same coincident event was forced in the test. Its exact timing did not recur live. The Blizzard, EllesmereUI and DaylightUI checks each added one cycle on 80. A cycle includes opening and leaving Blizzard Edit Mode, then checking the suite editor where available.
* In the tested workspace configuration, native combined bags opened at x2030, width 516, in the workspace on DPP and Blizzard. No intermediate Mainhand position was sampled. EllesmereUI bags opened at x4273 and DaylightUI bags at x3446 on Mainhand. DPP's small map showed content in the initial run. [The follow-up](DPP-SMALL-MAP-LIVE.md) confirmed that it was empty after switching from DaylightUI to DPP on 80, samples 288–307. The windowed world map on Mainhand began at x2680 with three size 12 breadcrumb labels on all four suites on 79 and again on DPP on 80 (samples 49, 78, 100, 133 and 209). This pass did not repeat every fullscreen and font test from [the previous run](HUD-TRANSITIONS-LIVE.md).

## Remaining transition behavior

| Stage | What the observer measured on 80 |
| --- | --- |
| Initial span | DPP chat moved from x67 to x2602 in three updates, 1,906 and 1,756 ms between readings. DaylightUI moved from x18 to x2578 in 480 ms. Blizzard and EllesmereUI first read x2602 and x2632 at 175 and 192 ms after the display events. |
| Reload while spanned | DPP chat started at x42 during loading and reached x2602 on update six at 4,198 ms. Elapsed time includes loading and rendering pauses. It does not measure how long a player saw a misplaced frame. |
| Pending protected layout | The stock player frame and first action button began at x1922 and x1839. After selecting the new Modern copy they moved to x3202 and x3119. The personal resource display already read x3228 before selection. |
| Returning to single | With the spanned layout still active the resource display read x1915 and DaylightUI's essential viewer read x2339. Selecting Modern or applying the matching DaylightUI single profile brought them to x698 and x1169 respectively. See samples 228–229 and 273–274. |

Protected changes still need player approval. Calling the native layout API directly outside Offhand can also bypass the chat handoff. Forcing chat to stay shifted while DPP measures its original holder risks reintroducing [expensive layout searches](FRESH-HUD-LIVE.md). An earlier DPP control with Offhand disabled paused 668 ms on span and 464 ms on restore. This pass does not isolate the total cost by component or establish a minimum frame rate.

The stock offscreen flags were two decorative bar ends about 2.4 px below the bottom, also present on single. DaylightUI's chat selection outline extended about 21 px beyond its edge in Edit Mode as it did on single. The chat content was inside. Visible and offscreen counts describe the observed frame set only.

## Scope and reproducibility

The final automated run passed 297 Lua suites, 18 compatibility checker tests and four bridge audit tests. Six manifests covered 284 runtime Lua files. Simulations included 20,304 DPP 0.8.5 cases across nine layouts with saved and fresh configurations, 2,256 DaylightUI 3.0.2 DPS/Tank and Healer copies and 11,280 EllesmereUI 10.2 selections. These included 280 vendor fallbacks and 140 Healer Hub pet bars constrained to Mainhand. Other screen sizes, sides, portrait and stacked configurations were simulated. Refer to the [fresh setup](FRESH-HUD-LIVE.md) and [alternative layout](CUSTOM-HUD-LIVE.md) passes for earlier live coverage. This run did not repeat the complete wizard or every custom layout live. Tooltip comparisons, loot and transient alerts received offline coverage in this pass.

This is private QA. The compatibility checker still requires fresh backpack release and workspace restart receipts. OpenMap was disabled and installed at 0.8.19.1 versus the 0.8.19.2 fixture. Combat, controller, merchant, third-display and independent reporter verification remain open.

The logs contained no Lua errors. After exiting WoW the helper was removed, all five original native layout exports matched and the 82 backed-up settings files matched their original hashes. Modern was active. Offhand and DPP were enabled as found. The installed candidate matched the final ZIP except for the three Companion-generated state files. Companion stayed at 2.1.9-beta.9.

| Build | ZIP SHA-256 |
| --- | --- |
| hud-recovery-78 | `57EA161238BE6AEF56C77C0F1F50695A7A2E69D7972782141ECC0685BB31C893` |
| hud-recovery-79 | `F89FB51A767D4C73EC2D930BB644E99679824040E7A9C78CB132BA1B7B4855AB` |
| hud-recovery-80 | `C459AFBA4B58B474F1DC8737916315E63B42F61C94F98A384F483059C64660BB` |
