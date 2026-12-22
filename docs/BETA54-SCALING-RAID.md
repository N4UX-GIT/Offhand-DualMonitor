# Beta 54 scaling and EllesmereUI raid frames

21 December 2026 · Forever 1.60.1.71542 · Published addon versions 2.1.5-beta.53 and 2.1.5-beta.54

**Beta 54 introduced two independently reproducible changes.** Following the active UI scale makes a fresh equal-height span look closer to the original single-display UI. Applying that policy to existing 70% profiles broke continuity for players who had arranged their HUD around that size. Separately, Offhand and EllesmereUI can repeatedly reposition the same raid container even when the scale stays fixed.

## Guidance for affected players

1. Preserve your existing profiles. Before moving frames, bring the game back to the monitor arrangement and window size you used when the layout worked. Outside combat, capture `/offhand diag full` and note the selected profile, Offhand HUD percentage and the scale in your UI addon.
2. If you used Beta 53's default or selected 70%, open `/offhand`, choose **Display setup → Global UI & HUD Scale → 70%** on the affected profile. The **WoW** button follows the active UI scale. Recheck the HUD and reload once. Characters using the same Offhand profile share this setting. Leave other percentages alone unless you know their previous value.
3. Compare the active Edit Mode layout and the UI addon's profile before saving a new layout or recalibrating. Restoring the percentage cannot undo edits already saved at the new size. No wipe is indicated by these reports.
4. If raid frames jump, changing the percentage alone is unlikely to help. Capture the position before a join, just after it, and a second later. Include the version of EllesmereUI, preset, Mainhand side, raid size and whether the frames are linked or use a size-specific override. A temporary return to the last working addon version helped the reporter. Back up settings before switching versions.

## Why a working layout changes

[Beta 53](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/85896f15e8e628591520109a3747445aa7f456ac/Core/Viewport.lua) multiplied the monitor fit factor by the profile's HUD percentage while spanned. It filled missing values with 0.70. Its wizard and options also wrote 0.70 for a deliberate selection. The two cases carried the same scale data.

[Beta 54 configuration](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/1114ece1f817bc887b5f9dfa321a28391be49c48/Core/Config.lua#L66) adds `hudScaleExplicit = false` to unmarked Forever profiles, including existing ones. [GetHUDScale](../Core/Viewport.lua#L404) treats an unmarked 70% as automatic on the keyboard and mouse path. The monitor fit calculation is unchanged. The input is now the live UIParent scale, which can come from EllesmereUI's saved `ppUIScale`. The installed 10.2.2 startup code applies that preference during addon load, login and UI scale changes. The WoW scale CVar alone cannot identify this value.

The [release notes](../CHANGELOG.md#L7) describe the intended default and the 70% workaround. That intent does not preserve an existing user's geometry. Both releases leave a clean, unspanned UI at its underlying scale. Native gamepad and external controller ownership are excluded from the new automatic path. The Companion source did not change between these tags.

### Same saved profile and same physical displays

The [upgrade replay](../tests/support/beta54-scale.lua) loaded the two releases in separate Lua environments. It used a completed synthetic account, one default and five selected percentages, seven initial root scales and five display shapes. All 210 combinations matched the historical behavior through repeated application, a simulated reload, a downgrade and return to a single display. The stored percentage and completed setup survived. The active scale differed only for 70% profiles when the root differed from 70%. Explicitly choosing 70% in Beta 54 restored the previous size. New automatic and already-upgraded automatic profiles had identical scale fields.

With a 2560 × 1440 game, 1920 × 1080 workspace and game root of 0.64, the reviewed EllesmereUI startup code produced these results.

| EllesmereUI saved scale | Beta 53 spanned | Beta 54 spanned | Size change |
| --- | ---: | ---: | ---: |
| 53% | 70% | 53.33% | −23.81% |
| 62% | 70% | 62% | −11.43% |
| 80% | 70% | 80% | +14.29% |

EllesmereUI normalizes 0.53 to 0.5333333333. These are constructed examples. The reporters' previous percentages are unknown.

A second check used the [actual geometry comparison](../Core/MainhandGeometry.lua#L70). At 70% the game occupied 1950.5 × 1097.1 UI units. At 62% it occupied 2202.2 × 1238.7 on exactly the same pixels. This exceeds the 1.5% tolerance. The [windowed restore path](../Core/MainhandEditMode.lua#L1787) can reject a previous layout as stale. Choosing 70% again recovered the original signature. A separate profile remained unchanged. The check exercised geometry comparison. A live Edit Mode switch remains untested.

### What the ultrawide images establish

The first supplied game image is 3434 × 1433. In the 3432 × 864 windowed capture, the visible game area is about 3426 × 823 after excluding the window frame. I measured the black border of the blue XP bar.

| Measurement | Taller view | Shorter window |
| --- | ---: | ---: |
| XP bar x range, inclusive | 1367–1846 | 2245–2518 |
| Width divided by game height | 0.335 | 0.333 |
| Distance from right edge to bar center divided by game height | 1.275 | 1.269 |
| Bar center relative to horizontal midpoint | 110 px left | 669 px right |

The visible bar tracks the right edge and game height closely. The two images show a large position change relative to center with nearly unchanged proportional size. They do not establish a changed scale setting between the images. The aspect ratio changed substantially. Possible causes include saved edge offsets or a layout created at another aspect ratio. A comparison at the same window bounds with the active layout, effective scale, and anchor readback is needed. Companion being closed alone does not establish Offhand's computed span state.

## Raid frames during joins

The [roster replay](../tests/support/beta54-raid.lua) kept the same EllesmereUI 10.2.2 source, dimensions, scale and saved position for each pair of releases. It executes the provider's deferred roster branch, tier calculations, pixel snapping and anchor setter, then runs the corresponding Offhand bridge refresh. Timers, rendering, unit painting, child headers and combat are simulated. It measures the outer container independently of normal movement inside the group grid.

- In `EUI_RaidFrames_Events.lua` lines 423–489, the deferred roster callback calls `_ApplyTierOffset` even when the size tier is unchanged. In `EUI_RaidFrames_Reload.lua` lines 894–940 that function reapplies the saved position of an unlinked container. The relevant callback, tier placement and startup scale sections also match the cached 10.2 source.
- Beta 54 added [automatic HUD recovery](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/1114ece1f817bc887b5f9dfa321a28391be49c48/Bridges/EllesmereUI/Layout.lua#L1431). When a saved source point is reapplied, [the bridge](../Bridges/EllesmereUI/Layout.lua#L406) can recognize it and fit the container back into Mainhand. The [regular bridge refresh](../Core/Canvas.lua#L3120) runs every half second. The elapsed time between writes varies. No Lua error is required.
- With two 2560 × 1440 displays, Mainhand on the right, the provider's initial LEFT offset of 200 and scale 70%, Beta 54 moved from x = 2560 to 263 and back to 2560. Beta 53 remained at x = 263, stable on the other display. This explains why a downgrade can stop jumping without demonstrating correct placement.
- Joins from 16 to 20 members reproduced the round trip **20 out of 20 times** across 56%, 62%, 64%, 70% and 85% in that configuration. Beta 53 reproduced zero. The single-display, left Mainhand and already-contained right Mainhand controls produced zero in 60 joins per version. Repeated idle refreshes made no further writes.
- At 21 members, a simulated tier override added 24 UI units. The bridge yielded to the changed position, which could leave the container on the other monitor. Replaying the previous absolute point blindly would break intentional tier offsets. This test does not establish the exact preset or tier behavior of the reporter.

## Beta 55 recovery candidate

The local branch `codex/beta54-openmap-investigation` combines this change with the earlier OpenMap, Shifter diagnostics and party-invite work. The author archived Beta 54. The new private builds use version `2.1.5-beta.55` and a separate QA identifier. The Companion is unchanged.

- [Initialization](../Core/Config.lua) checks every Forever profile after selecting the source and before merging defaults. An old percentage without a mode stays fixed. New keyboard and mouse profiles follow WoW. Existing profiles with automatic mode and a stored 70% stay automatic pending a decision. This can include players who reverted to Beta 53, since it can retain the Beta 54 mode flag.
- [Check your HUD size](../UI/ScaleRecovery.lua) offers a 15-second preview on Mainhand after setup in a confirmed keyboard and mouse span. **Save 70%** or **Keep automatic** resolves the choice for all characters on that profile. **Later** or Escape defers it until a later login or reload. During the trial the preview percentage stays out of the saved profile and its recovery snapshot. A display change or combat cancels the preview. Layout work blocked in combat waits for combat to end.
- The cumulative five-page Forever guide and the recovery prompt have translations in all eleven locales. Reading the account-wide guide never resolves other profiles. The player can change the choice later in **/offhand → Display setup**. Restoring a percentage cannot reverse manual edits to a layout.
- Copying a profile into an implicit Default destination now works. Self-copy is rejected before any profile is replaced.
- The [raid callback](../Bridges/EllesmereUI/Layout.lua#L1516) runs after the reviewed provider's tier placement. Outside combat it checks ownership, links, saved position, profile, size, scale and display geometry before reapplying the existing fit. On a tier change it translates the newly calculated position and bounds it to Mainhand. A cold fit uses the same base footprint. No provider settings, secure buttons or roster event handlers are replaced.

### Local results

| Check | Result |
| --- | --- |
| Saved profiles, seven native scales and five shapes | All 210 direct upgrades preserved the Beta 53 scale. The same cases through Beta 54 retained the existing choice. Explicit recovery and return to native sizing passed. |
| Other scale controls | Both unspanned ultrawide sizes retained the underlying 62% scale. The 4480 × 1440 span with a two-pixel workspace offset preserved 70% for legacy and 62% for new profiles. Disk, Companion snapshot and simulated session recovery passed. |
| Same-tier roster updates | The affected case fell from 20 jumps in 20 joins to zero. The other 60 joins stayed stable. No settled tick rewrote the anchor or rescanned the roster. |
| Tier changes | An added 24-unit offset survived a cold fit and 20↔21 transitions. A wider tier with a negative offset stayed on Mainhand. Returning to the previous tier restored its offset. |
| Regression checks | 298 Lua suites, 79 Python tests including 18 compatibility-checker tests, six manifests, bridge audit and syntax validation passed. The EUI wizard and bridge replays each covered 11,280 selections. OpenMap 0.8.15 through 0.8.19.2 and 144 simulated party-invite cases per build on 71427 and 71542 passed. |

### Release checks still open

The [solo Forever pass](BETA54-LIVE-SCALE.md) covered windowed, landscape and portrait HUD placement on earlier builds. The hidden raid container settled late on a fresh login. The [Beta 55 tests](BETA55-RECOVERY.md) covered both recovery choices on right Mainhand. The [release ZIP](BETA55-RECOVERY.md#beta-55-release-zip) passed the bag handoff and workspace restart checks and a separate portrait reload check. In both layouts the hidden raid container held steady through a tier refresh after login. Real group changes still need testing.

In a real group, capture the first visible frame and settled frame for join, leave, leader changes, 20→21, 21→20, combat exit and Unlock on each side. Check unit clicks, taint and real party invitations during combat. Run fresh, pre-54 and already-upgraded profiles through span, unspan, reload and character switches at fixed window dimensions. Include the short ultrawide window and a portrait workspace. The previous wizard checks sampled settled positions and could miss this interval.

## Reproduce locally

From the checkout, run `python scripts/test-beta54-upgrade.py "<Forever AddOns directory>"`. The [runner](../scripts/test-beta54-upgrade.py) uses Lua 5.1, pinned Git objects and reviewed local provider hashes. It copies only source into a temporary directory. It never loads account data or writes to the game. It checks both historical controls and the current checkout.

The shared WoW knowledge query for Forever 1.60.1.71542 returned guidance only. The compatibility inventory recorded 10.1.6 → 10.2 → 10.2.2. The comparison uses the installed 10.2.2 sources for both Offhand tags. The reporter builds and exact saved positions are unknown. The historical comparison ran offline. The subsequent live checks used a backed-up local test profile. No hotfix was published.
