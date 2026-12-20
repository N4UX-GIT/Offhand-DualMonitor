# Forever UI regression test on two landscape monitors

19 December 2026 · Offhand 2.1.5-beta.53 · `landscape-windows` · `4de999f2`

**Placement still fails during display and profile changes.** All nine new DPP imports and the older Centered migration retained their fitted positions after reload. Changing the window with a panel open and switching a saved profile without reloading exposed failures that a reload-only check would miss.

Tested Forever 1.60.1.71542, Companion 2.1.9-beta.9 and stock DefaultUI++ 0.8.5 on two landscape 2560 × 1440 displays. Mainhand occupies the right half of a 5120 × 1440 span. The left half is the workspace. All coordinates are physical client pixels from the lower left unless specified. The maximized single-screen client measured 2560 × 1369 with the title bar and taskbar. The Companion requires windowed mode. The tests also recorded the immediate Restore Window result before maximizing and an earlier 2544 × 716 window for comparison.

The installed addon matched the QA archive. Its SHA-256 was `D4C48F3065CF308A6AEBB170FECEB5F9F3D4835C86E3D5B53ABF5A7A5102AC5E`. The local knowledge index was stale for this build. The installed addons and client measurements are the evidence for these results.

## DPP first run

DPP started with its own database set aside. Offhand retained the character configuration. The first-run checks included two complete preview passes at maximized size, one before and one after reload, and a complete preview pass on the span. An interrupted trial sequence during a size change was repeated. DPP's options API drove the previews. The nine layouts were Centered, Classic, Bottom, Side, Focused, Compact, Tank, Healer and Damage.

- **Welcome and Setup** opened on the single display at x = 888. Spanning with Welcome open left it across the seam at x = 2142–3019. After reload it opened at x = 3401 on Mainhand. Restoring moved Setup up against the right edge of the maximized window. Reload centered it. Dragging the exposed title moved the frame from x = 888 to 638.
- **Classic** lost both the micro menu and bags beyond the right edge in the spanned preview. The same happened on a new Classic source. After Fit, the menu started at x = 4826 and bags at x = 4841. Before Fit the top Info Bar straddled the seam. Its inferred bounds intersected the Classic player frame by 7 px vertically. The preview treats this strip as an estimate.
- **Chat** covered part of the minimap and meter in the maximized single-screen view after returning from the span and reloading. The single-screen prompt covered part of Setup. These are visual observations. DPP's replacement chat did not consistently expose a measurable holder.
- Main bars centered within 0.11 px in full-size previews. Visible meters cleared the action buttons. Compact kept its meter hidden out of combat.
- **Installer** testing included Custom → Normal → Centered → 100% in the smaller window and Preset → Tank → 100% maximized. The first Tank Finish attempt left Welcome eligible to reopen. Repeating the sequence with the visible controls through a temporary key binding saved completion, retained Tank across reload and stopped Welcome reopening. The first click may have missed.
- OpenMap fit the maximized client after restore. It exceeded the earlier 716 px window by 361 px and closed on reload.

## Existing profile and all nine imports

Restored the original DPP database and tested Offhand HUD 6 on a single screen. As [documented](DPP-UPDATES.md#switching-back-to-one-screen), a fitted profile can put its main bar, minimap and meter outside the smaller window. Spanning recovered the fitted HUD. Selected the older Offhand HUD 3 and ran the Offhand wizard through detection, placement, seam, scale and HUD using the existing Companion calibration. Repeated steps 1–5 after cycling through the saved layouts. A pending DPP chat module required a source reload. Prior to that reload the legacy bars were on the workspace. After reload the wizard completed Fit, Review, Create and activate, and Finish Setup. Focused also required a source reload.

A temporary in-game test addon selected each fresh DPP source through the options API, used the actual Offhand wizard and preview controls, and measured the frames after activation and after a separate UI reload. The graphical installer was exercised separately for Centered and Tank. Each import created a distinct profile.

All ten copies reached Finish Setup. Each of the **145 planned anchors** matched its saved position both immediately and after reload. The largest difference between a measured anchor and its intended point was 0.4995 px. The greatest change across a reload was 0.00026 px. The additional 62 paired controls had no recorded placement flags at those checkpoints.

| Source | Saved and reloaded | Largest measured error after reload | Later switch to saved copy on span |
| --- | ---: | ---: | --- |
| Existing Centered | 17/17 | 0.4995 px | Menu and bags overlap action rows |
| New Centered | 14/14 | 0.3746 px | Menu and bags overlap action rows |
| Classic | 15/15 | 0.3126 px | No button overlap detected. Meter right of menu |
| Bottom | 15/15 | 0.3126 px | Menu and bags overlap action rows |
| Side | 15/15 | 0.3126 px | Menu and bags overlap action rows |
| Focused | 13/13 | 0.3746 px | Same overlaps. Raid container on workspace |
| Compact | 14/14 | 0.4375 px | Menu and bag bounds intersect first button. Meter hidden |
| Tank | 14/14 | 0.3126 px | Menu and bags overlap action rows |
| Healer | 14/14 | 0.3746 px | Menu and bags overlap action rows |
| Damage | 14/14 | 0.3746 px | Menu and bags overlap action rows |

## Reproducing the failures

1. Start with the original one-screen profile in the maximized window. Switch through the saved source profiles. All nine activated without measured action-button overlaps. Open Settings and span with Companion. Settings moved from x = 773 to 2019, across the seam. After a reload on the span, opening it placed it at x = 3279. Setup opened at x = 3401 on the reloaded span.
2. Select the fitted Centered copy on the span. The menu moved to x = 3546, intersecting the first button by about 35 × 40 px. The default tooltip holder moved to x = 3530. A separate pass captured the actual tooltip covering 74 × 27 px of the upper bar. A separate transition with Setup open still showed both the seam and the overlap 27 seconds after the profile switch. Reload moved the menu to x = 4826 and the holder to x = 4708. A subsequently visible tooltip cleared the bars.
3. Cycle through all ten saved fitted profiles using DPP's profile selector API, sampling 2.5 seconds after each change. Eight of nine presets plus the migrated Centered copy put the menu over the first button and the tooltip slot over the central rows. On Focused the solo raid container moved to x = 280 and the visible meter moved 1280 px left from its post-import x = 4468 to x = 3188. Compact uses mouseover controls. A bounds intersection does not prove they were opaque. The meter often fell on the wrong side of the menu because the menu moved. For Centered the meter stayed at x = 4537 through the switch and reload.
4. Restore the window with Settings open. Companion returned a 2530 × 1353 window. Maximize and check actual client size again. The fitted Centered main bar started at x = 3302, the meter at x = 4248 and the minimap at x = 4553, beyond the 2560 px client. Reload alone did not recover the fitted profile. As [documented](DPP-UPDATES.md#switching-back-to-one-screen), select the original single-display DPP profile. The bar returned to x = 988, centered at 1280, and the minimap and meter came back.

With Raid Frames, Raid Warnings and HUD Tooltip checked in Edit Mode, the raid holder intersected the target-of-target bounds by 15 × 56 px in the preview. RaidWarningFrame was hidden at measurement. The reported false repair prompt did not recur on exit. A real raid warning was outside this solo test.

## Other suites

### EllesmereUI 10.2

The existing profile had placement problems on both displays. The initial setup also reported Chattynator and competing bag providers. A second run disabled the competing addons and OpenMap. With only the suite, Offhand and diagnostics active, the maximized layout still stacked bars 4 and 5 at the right edge. Bars 2 and 3 overlapped across most of their widths. On the span after reload, the main bar extended from x = 1992 to 2672, the stance bar sat on the workspace, and the damage meter intersected the minimap. After returning to a maximized window and reloading, the meter intersected both the minimap and main bar. The chat input box extended 18 px below the single-window edge in four samples, then returned on screen. On the span the options window, character sheet and bag frame were on Mainhand. These observations concern the selected saved profile. We did not overwrite it with a new Fit import.

EllesmereUI's cooldown module displayed an Edit Mode Update on login. The native layout exports changed before opening any provider settings. This happened only after switching suites. No EllesmereUI label appeared in the DPP workflow observed here.

### Daylight UI 3.0.2

Kept the existing setup. The main bar centered at x = 1280 on one display and x = 3840 on two. On the span, options, character sheet, map and minimap fit on Mainhand. Chat and bags were on the workspace. The main bar, minimap and chat returned to their original bounds at full size. The default status tracking container still crossed the seam, but this alone does not establish that it drew anything over Daylight's XP bar. Several Daylight containers share bounds by design, including the minimap and its surrounding panel.

### Blizzard with Offhand

After restoring the three original native exports, the one-screen recovery prompt offered **Use Modern**. Selecting it switched layout 6 to 1, which survived reload. This cleared the bag and menu overlap and separated the bottom rows. Until the saved layout was selected on the span, Modern placed the player and main bar on the workspace as expected for a layout centered on the entire canvas.

The desktop tool could not reliably click a right-screen point in the spanned game. A temporary key binding clicked the visible **Restore Saved Layout** button. Layout 6 became active again. All three exports still matched the originals. The main bar, stance buttons, menu, bags, minimap, game menu, character sheet, map and Edit Mode window fit on Mainhand. Chat and the open combined backpack used the workspace.

**The player frame stayed on the workspace** at x = 1912–2194 through reload. The target appeared at x = 2926–3208 in Edit Mode. The pet preview followed the player onto the workspace. The status tracking container crossed the seam at x = 1834–3286. No new native layout was created. The original source of these saved anchors remains uncertain.

Returning to the maximized window with layout 6 still selected reproduced the original overlapping bottom rows through reload. The menu at x = 2215–2560 overlapped the bag bar at x = 2201–2560. The two upper action bars overlapped by about 316 px horizontally. Use Modern cleared those intersections on one screen.

### Window restore with a map open

Daylight UI and Blizzard both left the map at x = 2386 with a width of 1167 after Restore Window. That put about 1023 px beyond the 2530 px window. Maximizing brought it back to x = 18 with a width of 1181. Companion did not restore maximization on its own. The first EllesmereUI restore also returned to the earlier smaller window. The test explicitly maximized WoW before assessing the full-size layout.

## Evidence and limits

The three measurement files are stored locally under `%LOCALAPPDATA%/OffhandQA/windows-4de999f2`. Each session has its own sample numbers.

| File | Contents |
| --- | --- |
| `DPP-WINDOWS.csv` | Original import and reload pairs, Edit Mode and transition checks |
| `DPP-FULL.csv` | 81 fresh samples and 91 existing-profile samples. Fresh 15–23, 27–35 and 41–49 cover the complete preview passes. Existing 9–18 and 35–44 cover profile switching. Existing 63 and 84 capture the intermediate restore size |
| `SMOKE-WINDOWS.csv` | 3000 frame measurements. Use Blizzard samples from 8 onward for the restored native data, 12–16 for Modern and 25 onward for the saved span and return. The file omits the intermediate restore dimensions |

- These checks compare visible bounds, selected buttons and saved anchors. Parent frame bounds include padding. Hidden controls, individual raid members, inactive tooltips and unmeasured child buttons remain unverified. Combat and controller testing were deferred.
- Two earlier timer-driven reload attempts and a character-window shortcut in the test helper triggered blocked-action reports. Subsequent reloads used hardware input and the normal character shortcut worked. The last two DPP runs started and ended with 114 BugGrabber records. No new product Lua error was identified.
- The compatibility checker, 281 Lua suites, 22 checker tests and stock DPP replay passed in preflight. The package and installed-file comparison passed again after cleanup. The historical backpack and workspace restart checks still require a separate release pass on this ZIP. OpenMap was 0.8.19.1 here and 0.8.19.2 in the prior workspace receipt.
- The temporary addon was retired after normal client exit. The original suite profiles, addon selection, chat and native layout caches were restored from backup. The three native exports matched the originals at the final live sample with layout 6 selected. The logout callback reported 1, as it did on the tested reloads that returned to 6. The Offhand account revision was kept current. The saved windowed client resolution was left at 2560 × 1369. No code or provider configuration fix is included in this report.
