# Beta 55 HUD recovery

21 December 2026 · WoW Forever 1.60.1.71542 · [Local font fix](#post-package-font-checks), [Beta 55 release ZIP](#beta-55-release-zip) and earlier private builds

## What players should do

Use your usual monitor arrangement and span the game before moving frames. If you change monitor pairs, run `/reload` after spanning so WoW loads the new layout. Keep your current profiles and calibration.

| Previous setup | What to expect |
| --- | --- |
| Direct upgrade from Beta 53 | Your saved HUD percentage stays fixed, including the former 70% default. |
| Beta 54 recorded automatic sizing with a stored 70% | Offhand keeps your current size and asks you to check it. This can also happen after reverting to Beta 53. |
| Already chose a fixed size | The saved size stays in effect. |
| New keyboard and mouse profile | The HUD follows WoW's scale. |

On **Check your HUD size**, choose **Preview 70%** to compare the Beta 53 default. The preview ends after 15 seconds. Choose **Save 70%** if that restores your layout or **Keep automatic** to follow WoW. **Later** and Escape postpone the choice until a future reload or login. Each choice applies to all characters using that Offhand profile.

If you do not see the prompt or need another size, open `/offhand` → **Display setup**. Select the percentage you previously used, or **WoW** for automatic sizing. The prompt waits for a confirmed span, completed setup and keyboard and mouse control outside combat. Reading What's New on one screen leaves the choice available.

Changing scale cannot undo frames you already moved and saved. If the layout still looks wrong, first check the active Offhand profile, Edit Mode layout and HUD addon profile. Keep a backup. For support, capture `/offhand diag full` at the usual window size, the HUD percentage, and a screenshot with personal details hidden. Avoid resetting or recalibrating just to try this fix.

## Live checks

Both runs started with the same backed-up Beta 54 profile, completed setup, automatic mode and a stored percentage of 70%. The underlying HUD scale was 64%. Tests used Companion 2.1.9-beta.9, two 2560 × 1440 displays, Mainhand on the right, and DefaultUI++ 0.8.7. The live client ran solo outside combat. These two runs invoked the named buttons through WoW's local UI commands because the desktop tool could only address part of the span. Escape was a real keypress. Later runs used the mouse on the recovery buttons.

| Build | Observations |
| --- | --- |
| `qa-recovery-55a` | The 70% trial visibly enlarged the HUD and timed out to 64%. Saving 70% kept the larger size through reload. Restoring the window brought back the smaller HUD. The profile saved fixed mode. An incorrect Blizzard setup suggestion appeared during this run. |
| `qa-recovery-55b` | Escape showed the recovery guide and kept 64%. Reload brought the choice back. Keep automatic left the HUD at 64%. A second reload showed neither the prompt nor the setup warning. The profile saved automatic mode. |

Both saves retained completed setup, acknowledged Beta 55 and cleared the profile review flag. Backups matched the restored addon, account, client and Companion settings. The updated build suppresses the misleading default-bar warning when a provider owns the action bars and the preferred layout exists. The missing-layout and native-bar cases have regression tests.

## Combined Beta 55 check

On 21 December the `qa-recovery-55c` run used a copy of an earlier test profile with Beta 54 automatic mode and a stored 70%. This time EllesmereUI 10.2.2 Classic managed the HUD. The test used Chattynator 250, OpenMap 0.8.19.2 with `widenForLog` off, Syndicator 296, the combined Blizzard backpack and then Baganator 876. A separate local test addon recorded screen rectangles, masked chat in screenshots and invoked the recovery, guide and bag buttons. The ZIP contains no test addon.

- At 64% and in the 70% preview, **Check your HUD size** used the same Classic border as What's New. Both reported `UI-DialogBox-Border` at edge size 32. The preview returned to 64% after 15 seconds. Saving 70% opened the five-page English guide. The profile retained completed setup, fixed 70%, a cleared review flag and Beta 55 acknowledgement. Neither notice repeated after reload or restart.
- The [bag check](../tests/compatibility/forever-backpack-release-qa-recovery-55c.json) passed automatic handoff, keep-open on B, explicit close, reload and reopening. The bag first inherited the Blizzard position. After an explicit close and reopen it used Baganator's position. Both were on Offhand.
- The [workspace check](../tests/compatibility/forever-workspace-restart-qa-recovery-55c.json) matched all five open windows after reload. Closing Group Finder left four windows in place across another reload, window restore, full exit, Battle.net relaunch and re-span at character selection. Group Finder and Collections stayed closed. Group Finder and OpenMap reopened at their saved bounds.
- Changing the pair **before reloading** left the old geometry loaded. At 17:24:30 Offhand reported a mismatch and WoW treated the whole 4000 × 2560 canvas as one screen. The HUD looked enlarged and part of the warning extended above the landscape monitor. The Reload UI button was visible. Reloading loaded the portrait geometry, restored the 2560 × 1440 Mainhand and returned the five panels to Offhand. Their bounds matched again after a second reload. This transition still requires a reload.

The table compares visible frames in physical pixels from the lower left of Mainhand, subtracting 2560 from landscape x. The landscape sample was at 17:22:02 after a fresh login and the portrait sample at 17:25:33 after reload. Both used fixed 70%.

| Element | Landscape x, y and size | Portrait x, y and size |
| --- | --- | --- |
| EllesmereUI main action bar | 488, 2 · 741 × 59 | 493, 2 · 736 × 59 |
| XP | 491, 67 · 1565 × 22 | 491, 67 · 1565 × 22 |
| Micro menu | 1235, 8 · 396 × 52 | 1235, 8 · 396 × 53 |
| Bag slots | 1640, 3 · 413 × 59 | 1640, 3 · 413 × 59 |
| Swing timer | 1000, 235 · 559 × 39 | 1000, 235 · 559 × 39 |
| Personal resources | 611, 394 · 263 × 45 | 611, 394 · 263 × 45 |
| Player | 710, 479 · 304 × 131 | 710, 479 · 305 × 131 |
| Minimap | 2276, 1148 · 260 × 260 | 2276, 1148 · 260 × 260 |
| Quest tracker | 2111, 0 · 364 × 1008 | 2111, 0 · 364 × 1008 |

The five-pixel width difference left the main bar's right edge at x=1229 in both samples, six pixels before the menu. Restoring the 2530 × 1353 window returned the HUD to 64% after each span. The XP bar, menu, bags, timer, resources and player matched between those windowed samples. The main bar differed by two pixels in width and kept its right edge.

The hidden raid container started on the workspace side at login and reached Mainhand by the 12-second sample. A solo run cannot show what a grouped player sees during that interval. BugGrabber recorded no new errors. The original account, addon, WoW settings and Companion settings matched the backups after cleanup.

## Evidence through qa-recovery-55c

- The [upgrade and raid replays](BETA54-SCALING-RAID.md) exercised 210 upgrade combinations and simulated roster changes. The [dialog tests](../tests/whats-new.lua) cover interrupted previews, separate profiles, deferral, translations and the release guide. The revised build passed 298 Lua suites, 79 Python tests including 18 compatibility-checker cases, and validation of all six manifests.
- The tested private addon ZIP has SHA-256 `900ec5f67a3fa31bcd1b28d19dcced54120e0fcba6627558dca1b3a15a5d8def`. Both [Forever release checks](COMPATIBILITY.md#forever-release-pass) matched the installed files, OpenMap version and exact package with `--require-fresh-live`. The reviewed OpenMap provider replays passed. A different public ZIP needs its own package check and fresh live evidence.
- The [earlier layout matrix](BETA54-LIVE-SCALE.md) covers other builds and HUD providers. The combined run did not exercise real raid joins, invitations in combat, controller input, merchant or bank sessions, physical clicks on the prompts, other characters or each localized guide in game.

## Additional live tests and fixes

- With DefaultUI++ on 55c, mouse clicks exercised preview, timeout, Later, and Save 70%. The saved choice survived a portrait reload. With EllesmereUI on 55d, Keep automatic retained 64% after reload. The direct Beta 53 upgrade cases used test data. An original Beta 53 user backup was unavailable.
- On 55c, restoring a window from portrait left an unpinned DefaultUI++ small map using the taller screen's anchor. On 55d it returned to 70% of the current root height, with visible map content and matching bounds after reload. A separate regression test covers moving an unlinked panel during a display mismatch. That move must preserve the saved workspace position.
- A temporary EllesmereUI Shifter center pin reproduced an [OpenMap jump during a real corner resize](BETA54-OPENMAP.md#beta-55-live-resize-check). Both corners held on 55e. The formal bag and restart passes used Shifter off.
- Spellbook and Talents opened with P and N. On portrait, switching from Spellbook to Talents fitted the wider panel onto the workspace with 14 and 15 pixels of side clearance. It survived reload. A QA helper exercised the transfer code in both directions because title-bar mouse events registered zero travel. Physical dragging remains open.
- On 55e an unsaved EllesmereUI damage meter moved to Offhand after a portrait reload. The provider reapplied its default at the new root width. On 55f the first default meter returned to Mainhand at (1690, 151), 450 × 180, across two reloads with Talents parked. One loading trace caught a short-lived reset and correction within the same second. It cannot establish whether a flash was visible. Regression tests protect saved and manually adjusted positions.

## Earlier release checks on qa-recovery-55f

The 64% automatic HUD used Mainhand on the right for the 5120 × 1440 landscape span and on the left for the 4000 × 2560 portrait span. All 15 measured HUD elements matched after reload within each layout. All 15 matched across the landscape restart. Comparing the two layouts relative to Mainhand, four action bars differed by three pixels in length. The other 11 measurements matched, including XP, micro menu, bag slots, swing timer, personal resources, player, minimap, quest tracker and damage meter.

The [bag check](../tests/compatibility/forever-backpack-release-qa-recovery-55f.json) passed the Blizzard to Baganator handoff. The first reload after manually reopening the bag inset it by 14 pixels. It then held steady. The [workspace check](../tests/compatibility/forever-workspace-restart-qa-recovery-55f.json) matched OpenMap, Baganator, Chattynator, Character and Group Finder across reload. Closing Group Finder left four windows at their saved positions through another reload and a full client restart. Group Finder and OpenMap reopened at their saved bounds.

The tested ZIP SHA-256 was `a1f8e9bb1db0b86bdf9859c5d9c440699883ffcba7a9df382b15b362ddab42fd`. The installed addon and ZIP passed both fresh live checks, six manifests, 298 Lua suites, 79 Python tests, the bridge audit and the reviewed OpenMap provider replays. No new BugGrabber errors appeared. The original addon, account and settings were restored. A different package requires its own validation.

## Tooltip and battleground checks on qa-hover-55h

### Player tooltip

EllesmereUIBlizzardSkin 10.2.2 reapplies the fixed tooltip box's saved single-screen position on every default anchor call. The next Offhand layout pass put it back on Mainhand. Offhand now restores the previously fitted box in the same call when EllesmereUI still owns the anchor and the layout and saved position still match. The [regression test](../tests/forever-ellesmere-classic.lua) covers repeated calls, cursor mode, linked elements, changed positions, unlock mode, combat and a changed display.

On Forever 1.60.1.71542 a temporary test addon invoked `GameTooltip_SetDefaultAnchor` with UIParent and set the player unit. The span was 5120 × 1440 with Mainhand on the right and a 64% HUD. The table gives the tooltip's left edge in physical pixels from the left of the WoW window.

| Probe | At show | At 600 ms |
| --- | ---: | ---: |
| 55g before the tooltip fix, twice | 3601 | 4814 |
| 55h with the fix, three times including after reload | 4814 | 4814 |
| 55h after restoring the 2530 × 1353 window | 2247 | 2247 |

The two earlier jumps took 13 and 151 ms. On 55h the position was stable through the intermediate samples too. The saved EllesmereUI coordinates were unchanged. A hardware hover over another player and a combat hover remain unverified.

### Empty window after leaving a battleground

Both Beta 54 reports show 1920 × 1080 Mainhand below an equal workspace. The viewport bounds passed. The empty panel, zone heading and All tab match [Blizzard's scoreboard](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_PVPMatch/Camelot/PVPMatchScoreboard.lua#L72-L120). The reports do not include the saved open flag, so the diagnosis still needs confirmation from the player.

Offhand now discards stale open flags for `PVPMatchScoreboard` and `PVPMatchResults` while preserving placement. The [panel tests](../tests/escape-and-bags.lua) cover both windows, including a native open and a queued restore. In the live client, injecting an old flag for the loaded scoreboard and running workspace restore left it closed three seconds later on both 55g and 55h. The flag was gone and the saved bounds remained. A real Alterac Valley exit and subsequent instance change remain untested.

The private 55h addon ZIP had SHA-256 `231786a919e42bee7dc76302720c1987f7eb6734fd35287c20565cda15becdf9`. The installed code matched the checkout. Six manifests, 298 Lua suites, 79 Python tests and the bridge audit passed. BugGrabber's error count was unchanged. The original account, addon and settings were restored. The panel registry changed after 55f. The release run below repeated both checks.

## Initial Beta 55 ZIP on 21 December

Both checks in the [Forever release pass](COMPATIBILITY.md#forever-release-pass) passed on `Offhand-v2.1.5-beta.55.zip`, SHA-256 `da9dbd4970401168dea6b9c1425815d84091d1e2ba446e2ae735cddc43ccce37`. This result applies to those exact bytes. The test used Companion 2.1.9-beta.9, EllesmereUI Classic 10.2.2 with Shifter disabled, and a temporary copy of the test profile. It ran solo, outside combat. A separate helper recorded physical bounds, masked chat in screenshots and exercised the indicated actions.

- **[Backpack](../tests/compatibility/forever-backpack-release.json)**. Baganator 876 inherited Blizzard’s open backpack on Offhand before any bag key input. B kept it open. After an explicit close it stayed closed through reload. B reopened it on Offhand. The next workspace restore inset the bag 14 pixels from the seam.
- **[Workspace](../tests/compatibility/forever-workspace-restart.json)**. OpenMap 0.8.19.2, Baganator, Chattynator 250, Character and Group Finder returned to identical bounds after reload. Closing Group Finder left the other four unchanged after another reload and a full client exit, Battle.net launch and span at character selection. Group Finder stayed closed until reopened with I. M closed and reopened the map at the same bounds. Collapsing and expanding the quest pane with `widenForLog` off preserved the map rectangle.
- **Tooltip and scoreboard**. The helper set a player tooltip through the default anchor. From first show through the last sample it held 24 pixels from Mainhand’s right edge at y = 214 in both layouts. Outside a match, a stale scoreboard flag was cleared, the window stayed closed and its position survived. Both are controlled live probes. Physical player hover, combat and an actual battleground exit remain open.
- **Portrait**. After changing pairs and spanning, WoW used the old layout until reload. All five workspace panels then fit the right portrait display. Spellbook opened on Mainhand. A helper moved it to Offhand. Switching to Talents left 14 and 15 pixels of side clearance. Talents retained its bounds across reload and returned to Mainhand through the helper.

### HUD placement

The 5120 × 1440 span put Mainhand on the right. The 4000 × 2560 span put it at bottom left. Automatic scaling used 0.64 and 0.36 respectively, keeping the 2560 × 1440 game display at the same physical HUD size. Measurements below are physical pixels from the lower left of Mainhand.

| Frame | Landscape x, y and size | Portrait x, y and size |
| --- | --- | --- |
| Primary action bar | 563, 2 · 670 × 54 | 560, 2 · 673 × 54 |
| XP | 559, 61 · 1430 × 20 | Same |
| Micro menu | 1239, 7 · 362 × 48 | Same |
| Bag slots | 1609, 2 · 378 × 54 | Same |
| Swing timer | 1024, 215 · 511 × 36 | Same |
| Personal resources | 668, 360 · 240 × 41 | Same |
| First damage meter | 1690, 151 · 450 × 180 | Same |

All 15 tracked HUD rectangles matched within each layout after reload, across the landscape restart and upon returning to landscape. Comparing layouts, four action bars were three pixels longer in portrait. The remaining eleven matched, including the player, minimap, quest tracker, bottom frame container and tooltip anchor. In both layouts the hidden raid container remained at (240, 540), 600 × 360, during a tier refresh. This excludes early login and visible roster changes.

### Backpack position when changing monitor pairs

At 22:47:14 after returning from portrait, the map, Character, Group Finder and chat matched their earlier landscape bounds. The open Baganator window moved from x = 2030 to 1617 on Offhand. Its y = 26 and 516 × 574 size were unchanged. The HUD bag slots stayed in place.

An offline replay used the restore and passive capture functions from the Beta 53 and 54 tags and this ZIP with a simulated bag root. In all three versions, the narrower workspace constrained the left edge to 909.6 pixels inside a 1440-pixel workspace. [Passive capture](../Core/BagPersistence.lua) saved that fitted position. [Restoring it](../Core/CanvasPersistence.lua) at 2560 pixels wide gave 909.6 × 2560 / 1440 ≈ 1617. Omitting the portrait capture preserved the original x = 2030. Subsequent same-pair reloads in the replay were stable. This remains a limitation when switching pairs with the backpack open.

### Verification and cleanup

The strict installed-addon and package comparison matched both live records and the installed OpenMap source. Six manifests, 285 runtime Lua files, 298 Lua suites, 79 Python tests, the bridge audit and ten OpenMap provider replays passed. Offline checks covered 210 upgrade cases, 11,280 EllesmereUI selections and 144 simulated invite cases on each of builds 71427 and 71542. BugGrabber had 114 messages before and after. The test client exited, the original monitor pair, addon and account were restored, and five original file hashes matched. No publication was performed.

## Post-package font checks

The ZIP above predates the font fix. Four runtime files changed in the checkout and local Forever installation. The installed files matched the checkout after testing. The ZIP hash stayed unchanged. Before publishing a new package, repeat the [backpack and workspace restart checks](COMPATIBILITY.md#forever-release-pass) on that candidate and verify the exact installed files and ZIP with `--require-fresh-live`.

On Forever 1.60.1.71542 with DefaultUI++ 0.8.7, Guild messages and three action button labels were about 74% too large. Reloading at the same 70% HUD setting restored their usual sizes. General chat stayed at 12. The table shows `GetFont()` heights in UI units on a 5120 × 1440 span with Mainhand on the right.

| Text | Original symptom | Same settings after reload | Patched after re-span |
| --- | ---: | ---: | ---: |
| Guild & Communities messages | 24.39 | 14 | 14 |
| DefaultUI++ main button 1 hotkey | 24.39 | 14 | 14 |
| Macro name | 17.42 | 10 | 10 |
| Item count | 27.87 | 16 | 16 |
| General chat | 12 | 12 | 12 |

The first repair missed hotkeys and item counts. Restoring the window shrank them to 8.04 and 9.19. They belong to the button's text overlay, while the macro name belongs directly to the button. The [updated test](../tests/forever-resize-fonts.lua) covers both ownership patterns, a foreign overlay, resizing in both directions and simulated combat deferral.

After a windowed reload to load the revised files, Guild stayed open through span, restore and a second span with no further reload. The text looked normal at each transition. The last column records the final measurement. The live check ran out of combat on two landscape displays. The local map's **Hide in Combat** option was enabled in DefaultUI++.

### Outgoing damage numbers on 22 December

**Tester observation.** On two 2560 × 1440 displays with a 70% HUD and DefaultUI++ enabled, ordinary hits and critical hits still looked too large after reloading while spanned. With **Compensate combat, healing & XP text** enabled, setting **World text fine tuning** to 50% brought the numbers closer to the expected size. The earlier in-game reading of `WorldTextScale_v2` was 1. There was no post-change reading or matched single-screen measurement. Healing and XP were not visually compared.

**Offline comparison.** Replaying [the viewport code](../Core/Viewport.lua) from the Beta 53 and 54 tags and this candidate with an original value of 1 gave the same results. These are target settings, not measured pixel sizes.

| Simulated layout | HUD setting | At 100% fine tuning | At 50% fine tuning |
| --- | ---: | ---: | ---: |
| 5120 × 1440, two equal displays | 64% or 70% | 1 | 0.5 |
| 4000 × 2560, portrait workspace | 70% | 0.39375 | 0.196875 |
| Restored single window | Native | 1 | 1 |

The same profile carries fine tuning between layouts. On portrait, start at 100% to check the automatic adjustment. A second automatic reduction based on width could shrink an existing 50% choice again. The candidate keeps the original calculation. The [geometry test](../tests/geometry.lua) also checks repeated applies, a non-default starting value and restoration.

**Expanded range.** The [Game HUD slider](../UI/Options.lua) now offers 25% through 150% in 1% steps. The default stays at 100%. Speech bubbles still start at 50%. The [slider tests](../tests/slider-stepping-and-editbox.lua) cover a saved 50% setting, stepping below it, direct entry and both limits. An offline sweep of all 126 values covered landscape, simulated reload, HUD changes, portrait and return to landscape, followed by a window restore at each value. All 756 spanned checks and 126 restores passed.

The local Forever addon matched the updated checkout after installing the viewport, settings and eleven locale files. The release ZIP above is unchanged. The 50% visual comparison predates this update. The tester found combat text acceptable at 25% on the same landscape span before loading the preview. The 40% comparison and return to 50% remain open.

**Preview.** The button beside **World text fine tuning** displays four sample numbers in the settings panel. They illustrate the relative slider adjustment using local font strings. The [Forever combat text source](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_CombatText/Shared/CombatText.lua#L321-L436) does not establish a way to reproduce the outgoing hit renderer on demand. Verify the preview visually in game, including at both limits, separately from actual damage. Opening and closing the preview should leave the saved scale and compensation checkbox untouched. Changing the slider still saves the setting.

Before changing the default, compare ordinary hits against the same target from the same distance in a single window and on the span. Keep the camera and HUD settings constant. Record **Combat text diagnostics** from `/offhand diag debug` and compare with DefaultUI++ enabled and disabled.

## Warsong Gulch queue and return

The tester was out of combat when the Enter and Leave Queue dialog straddled the seam at x = 2560 on a 5120 × 1440 span with Mainhand on the right. The Blizzard Map & Quest Log stayed open through the loading screen on departure. It still showed Warsong Gulch after the coordinate label changed to Stormwind City. DefaultUI++ was enabled and OpenMap was disabled.

The old out-of-combat replay started on the seam and moved on the next update. The screenshot does not establish how long it stayed there. The candidate places a writable stock `PVPReadyDialog` root immediately, preserves the native stack and rechecks the anchor. The pinned replays passed 30 battleground and 144 party cases per revision on 71427 and 71542. The simulated center on this layout was x = 3840. Actual frame identity, timing and port responses need a live check.

**Follow-up in Warsong Gulch.** The tester confirmed the queue invitation appeared on Mainhand. Their screenshot shows Silverwing Hold on the minimap while the open Blizzard map still shows Stormwind City. The map remained on Stormwind after returning, so the exit refresh was never exercised. The tester also saw the small Leave Battleground confirmation flash on Offhand before moving to Mainhand.

The first fix carried only the outgoing battleground ID. It still excluded all instance destinations. The revised candidate remembers the previous player zone on either side of the loading screen and allows a refresh from the outdoor world into a battleground or back. The [map tests](../tests/forever-map-content-boundary.lua) run two round trips with a single open map. They also cover delayed zone and instance updates, combat before and after loading, another load, logout, browsing, hidden maps and other map owners. Confirm a live round trip and check the map and quest pins after returning.

The leave confirmation uses the ordinary popup pool. The candidate translates an eligible stack root as soon as Blizzard shows it. An additional 32 simulated cases per reviewed revision check the initial position, a later stock reset, stacking, Yes and Cancel. Check the first visible frame in game. The queue prompt and scoreboard are separate checks.

### Open map after reloading the two-way candidate

The tester reproduced the entry failure on Forever 1.60.1.71542. The map was visible, windowed and on Offhand. Its displayed ID was 1453 (Stormwind) while the player's map was 1460 (Warsong Gulch). A live check in the match confirmed both IDs and the PvP instance type. One out-of-combat request to Blizzard for the current player map changed the displayed ID to 1460. The tester confirmed the artwork changed too.

The previous build could forget the departure zone before the workspace was ready. The first sample and panel restoration were both due at 0.5 seconds. The [lifecycle test](../tests/lifecycle.lua) runs the real event handler with simulated timers and frames. It covers that ordering and a second arrival without a matching departure. The [map tests](../tests/forever-map-content-boundary.lua) also cover late zone data, manual browsing during a delay, native readback and bounded retries. The live failure predates the new diagnostic, so its exact timing remains unknown.

**Automatic entry confirmed by the tester.** With the revised local Beta 55 candidate, the open map switched to Warsong Gulch after a slight delay. The first check is scheduled at 0.75 seconds so the 0.5-second layout pass can run first. The elapsed time and number of attempts were not measured.

**Return check completed by the tester.** The follow-up reported no new issue. There was no separate measurement of the first visible frame, quest pin clicks or update timing. If the map sticks again, capture **World Map view** and **World Map follow** from `/offhand diag panels` before reloading.

## Cross-suite font verification on 22 December

Forever 1.60.1.71542, two landscape screens, 2530 × 1353 restored and 5120 × 1440 spanned. Offhand used a 70% spanned HUD. The test measured the first main action button's hotkey, macro name and count, Guild's private message frame and General chat. These are font heights in UI units. Some panels closed on resize and the helper could still read the hidden message frame. The readings establish settled sizes, not that every intermediate frame displayed correctly.

These five checks used the earlier B406 build. The [December 22 release check](#december-22-release-check) describes the subsequent cold login failure and the replacement ZIP.

| Interface | Before the additional repairs | Settled button heights | Guild | Earlier ZIP transition |
| --- | --- | --- | --- | --- |
| Blizzard | Guild briefly rose to 24.39 and recovered | 12 / 10 / 14 | 14 | Restore |
| DaylightUI 3.0.3 | Buttons held their sizes | 12 / 9 / 11 | 14 | Span |
| DefaultUI++ 0.8.7 | Original failure and first repair documented above | 14 / 10 / 16 | 14 | Span |
| EllesmereUI 10.2.2 | Fresh span left buttons at 20.90 and Guild at 24.39. Restore left them at 6.89 and 8.04. | 12 / 12 / 12 | 14 | Fresh span and independent restore |
| ElvUI 16.04 | Fresh span left buttons at 17.42. Restore left them at 5.74. Guild kept its own size. | 10 / 10 / 10 | 12 | Fresh span, independent restore and round trip |

General chat measured 12. ElvUI's normal font returned to 11 with its Expressway face. The original ElvUI settings specified a 40% single-screen UI. EllesmereUI changed the shared chat font to Friz while Guild still used Arial. The new checks compare the same objects, font faces, flags, button ownership and configured heights across a settled resize. A fresh load at each endpoint matters because a second resize can reverse the first error.

On the preceding font test build, the four preview numbers fit at 25% and 150%. Their heights were 9 / 11.5 / 9 / 9 and 54 / 69 / 54 / 54 respectively. Closing the preview after returning to 25% left compensation enabled and the slider at 25%.

## Public release risks

The tester reported completing battleground return, combat confirmation and raid roster checks on December 22. The earlier party invitation appeared on Mainhand in combat. The follow-up supplied no exact build hash, roster counts or list of buttons used. The two automated release records describe the separate solo sessions.

1. The mixed-display replay uses the reported 2560 × 1440 and 1920 × 1080 rectangles. A second test alternates two character records on a shared profile with 125% display metadata. These are simulations. Physical dragging and resizing at 125% and a real character swap on that system remain unconfirmed.
2. Changing monitor pairs still requires a reload. A map or backpack fitted to a narrower workspace can return to a different horizontal position on a wider one.
3. Controller input, merchant and bank interactions, detached chat tabs and in-game review of every translation remain outside the final solo pass.

## December 22 release check

The first replacement 2.1.5-beta.55 ZIP had SHA-256 `8d86df401b71a30d9f4861c88c13f4e3caa9327a91016838110d9a434d36dd96`. The client was Forever 1.60.1.71542 with Companion 2.1.9-beta.9. See the [subsequent tracker check](#tracker-spacing-and-elvui-layout) for the latest package.

A cold login with ElvUI 16.04 at 40% exposed another resize failure. Two shared font copies began at 12 instead of 11, so the previous test for matching sizes skipped the correction. The tracker went from 11 to 19.16, quest headers from 16 to 27.87 and action labels from 10 to 17.42. The replacement build checks the measured accessibility height and requires independent evidence of drift before repairing those copies. The same cold login and span held the respective values at 12, 11, 16 and 10 without reloading. At 70%, the original ElvUI buttons grew from about 24 × 20 to 41 × 34 pixels. This scale change was local.

The [backpack](../tests/compatibility/forever-backpack-release-release55-before-tracker.json) and [restart](../tests/compatibility/forever-workspace-restart-release55-before-tracker.json) passes used this ZIP with EllesmereUI and the same two landscape displays throughout. All five workspace windows matched after reload. After a full process restart, the other four matched while Group Finder stayed closed. Reopening it restored its bounds. The OpenMap key and quest pane both worked. BugGrabber stayed at 114 entries and the observer recorded no blocked or forbidden addon actions. Switching display pairs with Baganator open is a separate scenario. An earlier check placed its left edge at 1617 instead of 2030 after a pair change.

## Tracker spacing and ElvUI layout

The current Beta 55 ZIP has SHA-256 `892a7f7964271e189647800c1b24a1d94f26ab66edb682ddb5cf72c449ae2edf`. The client and Companion versions are unchanged. The [backpack handoff](../tests/compatibility/forever-backpack-release.json) and [workspace restart](../tests/compatibility/forever-workspace-restart.json) checks ran again with this ZIP. The combined Blizzard backpack handed off to Baganator across reload. Closing and reopening it with B after reload initially put it flush with the seam. A subsequent reload moved it 14 px inward. All five windows then held their bounds across another reload. After closing Group Finder, the other four held through reload and a full client restart. Group Finder reopened at the saved position. The OpenMap quest pane toggled both ways without resizing the outer window. BugGrabber stayed at 114 messages with no blocked or forbidden events in the observer log.

After reloading while spanned on the previous build, restoring the window left the ElvUI tracker with 69 text regions where 45 had fit before. The font recovered after the tracker had measured the rows. The overlap remained after 30 seconds. The new build corrects two ElvUI 16.04 tracker fonts before row measurement when their sizes follow the observed resize ratio. On restore, the objective font returned from 6.315 to 11 at +0.210 s and the tracker showed 45 regions. On the portrait transition it returned from 9.623 to 11 before the first measured layout at +0.277 s. Combat remains outside this check.

### Local Modern comparison

One local ElvUI profile used Mainhand as its reference for the action bars, resources, unit frames, chat, minimap, tracker, bags and micro menu. The comparison used a 70% ElvUI scale and a 125% workspace map instead of the previously saved 40% and 203%. The larger map scale enlarged the map's own quest list with the rest of the panel. The independent objective tracker retained a nominal 14.4 px body on both spans. These settings belong to the test account. The ZIP leaves other users' ElvUI profiles in place.

| Display configuration | Mainhand center | Workspace map | Result |
| --- | ---: | --- | --- |
| Two landscape displays, game on right | 3840 px | 1698 × 876 px | Lower bars and swing timer centered. Chat starts 34 px inside Mainhand. |
| Portrait workspace, game on left | 1280 px | 1409 × 727 px | Same profile after reloading for the changed display pair. Chat retains the 34 px inset. |
| Restored window, 2530 × 1353 | 1265 px | Single display | Centered controls and readable tracker without another reload. |

The captures show solo play outside combat. The party, raid, arena and boss checks measured the layout anchors with no group or encounter active. See [public release risks](#public-release-risks) for the separate tester report and coverage limits.
