# Forever QA9b · backpack and workspace restart

29 December 2026, Windows, Forever 1.60.1.71619, Offhand 2.1.5-beta.55 `zones-border-layout-qa9b`, Companion 2.1.9-beta.10. The tested ZIP SHA-256 is `447331983faa03e2b117e479962e0fa842cafb3a66f01be9063e7e99937d06d5`. QA9b remains installed. No runtime changes were required by these tests.

## Attended checks

The temporary observer captured [187 samples](qa9b-live.csv) in 18 UI sessions. The game ran out of combat on a 7680 × 1440 padded window with Align Gamepad Aim. Each visible display was 2560 × 1440. Mainhand occupied x 2560–5120 within the padded surface. For the backpack and restart checks Mainhand was on the left and the workspace started at x 5120. Measurements use physical pixels from the bottom left. The usual 22 addon selections were active except during the native backpack control. The observer was additional.

| Check | Observation |
| --- | --- |
| Keyboard and Gamepad | The primary Chattynator 251 window followed the keyboard workspace on both sides. The previously approved Gamepad fit cleared the player frame by 15.75 px in both orientations. The test changed UI mode without using a physical controller. |
| Handoff | With Baganator disabled, B opened the native combined backpack at (7083.71, 857.25). After enabling Baganator 878 with Syndicator 296 for the character and reloading, the single view opened automatically at (7083.71, 687.94). |
| Keep-open | Pressing B with keep-open enabled left the single view open at the same size and position. |
| Explicit close | The observer activated the actual close button. Native, single and category bags stayed hidden through reload. B reopened the same view at the same bounds. The original keep-open setting was restored. |
| Reload | Session 9 before reload and session 10 after reload matched. Group Finder and Collections stayed closed. |
| Interrupted restore | The first two attempts arrived after map restoration. In session 13 at 13:08:24 a second reload started with the map hidden and pending. The saved map flag survived leaving the world. Session 14 matched the reference before restoring the single window. |
| Full restart | With the saved map and Character still requested, Companion restored the single window. Forever exited completely and relaunched through Battle.net. The same span was applied at character selection. Session 15 matched at 13:11:15 and 13:11:25 before any panel key. Group Finder and Collections stayed closed. |

### Reference and restored rectangles

All five rectangles agreed to the recorded precision in sessions 9, 10, 14 and 15.

| Window | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| OpenMap 0.8.19.2 | 5136.72 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 6449.68 | 43.74 | 627.03 | 1331.97 |
| Character | 5238.13 | 651.00 | 828.19 | 635.25 |
| Baganator single view | 7083.71 | 687.94 | 572.25 | 735.00 |
| Chattynator primary | 7083.71 | 65.63 | 579.23 | 581.91 |

The saved bag fallback was (1500.95, 1078.67) in UI units across those four sessions. During the initial native handoff it briefly used a different fallback, (1503.14, 448.95). The original returned on the next reload. The generic Baganator flag was true even at the initial closed baseline. The dedicated bag snapshot cleared on close and the live roots stayed closed after reload. Early samples can place the map in the invisible padding at x 22.75 before placement settles. These measurements establish restored state, not frame-by-frame rendering.

### Manual Character shortcut

Opening Character with C while OpenMap was open dismissed the map. Reopening the map with M let both coexist. A second observer pass recorded the hide path from `CharacterFrame.lua:25` through Blizzard's `UIParentPanelManager.lua` lines 900, 129, 401, 494, 1194, 136, 703, 530, 583, 513 and 480. No Offhand function appeared in this path. The automatic restore code in `Core/Canvas.lua` avoids requesting a competing slot when the map already occupies the workspace. No keyboard override was added. A separate Offhand-disabled control for this shortcut remains untested.

### Cleanup and limits

All samples reported zero blocked or forbidden actions, zero current-session BugGrabber errors, no Chattynator or Baganator bridge errors and zero resilience issues. The first temporary Character placement request in session 7 used the wrong workspace origin and was rejected. The corrected test used the actual workspace origin. Session 17 removed that temporary placement. Session 18 matched the original keyboard state and closed panels on right Mainhand.

The original 22 selections, layout records, tracker preference, Chattynator profile and geometry, and Companion settings were verified against backups. Only the saved chat height needed a precision correction of roughly 0.00009 UI units. Restoring the single window before exit left a 1904 × 1041 windowed client at render scale 1. This avoided the unusually short launch seen when the previous padded 7680 × 1440 size was saved. The observer and its saved variables were removed. All 298 non-generated package files matched the installation.

Separate detached chat tabs, controller hardware, combat, banks, merchants, item operations, physical dragging, other monitor pairs and other provider builds were outside these live checks.

## Review of the four publisher updates

The Forever archive comparison used the shared knowledge project's `compare-releases` preview. The eight ZIP digests were rechecked before reading Lua, XML and manifests. The publisher alerts describe available downloads. None of these updates was installed or run live during this pass. The installed provider inventory remains unchanged. The shared knowledge project's broader offline warnings are independent of these four comparisons.

| Provider and file IDs | Source review | What remains |
| --- | --- | --- |
| Baganator 878 → 879, 10537166 → 10692411 | The only changed files were the manifest, `API/Junk.lua` for Scrap2 tagging and `Sorting/Order.lua` for missing pet species IDs. No change to the backpack windows or placement code. The existing zone check matched both reviewed archives and Syndicator 296. | Low placement risk. Run the same handoff, B and close checks with 879 before claiming live coverage. |
| Books on Map Forever 2.5.3 → 3.0.0, 10653628 → 10691951 | 41 files changed. All five bridge names remain. `modules/Home.lua:392–394` still creates the centered options window. The toast, saved route, welcome, update window and animation home pattern remain recognizable. The new `BooksOnMapForeverIntro` anchors to UIParent center on creation and on replay. `modules/Intro.lua:284–288,524,571` also computes the closing animation from that center. | **First live follow-up.** On an ordinary unpadded span the intro could straddle the seam. Check first run and `/bom intro`, skip and completion with Mainhand on either side. A simple anchor rewrite could break the animation. The aligned-aim test centers the padded surface on Mainhand and cannot rule this out. |
| DungeonsForever 2.3.0 → 2.3.1, 10673119 → 10693443 | 38 files changed. The eight literal placement keys checked in the bridge remain present. `Core/Core.lua:56` introduces `ns.OpenWorldMapSafe`, including a delayed map open after combat. `DFZoneHintListFilterPop` is parented to the zone list in `Core/ZoneHintList.lua`. | Test user-requested map opens from the orb and list with OpenMap, including deferred opens and the filter popup. No evidence tied this candidate to the live C shortcut. |
| Manners 1.17.1 → 1.17.3, 10612302 → 10693531 | 84 files changed. Nine literal placement keys remain present. Both versions place `MannersCardPlace` beside the selected card and check the full UIParent width. `Prompt/MoveBar.lua:894–908` now fixes the editor at the computed screen coordinates while a player resizes the card. | Check the editor at the inner edge and in aligned-aim padding. Exercise resize, cancel and a saved custom location. Offhand leaves this editor under Manners control. |

Matching names establish source continuity only. The separate Books on Map, Manners and DungeonsForever bridge simulations passed. No publisher baseline was advanced to clear the alerts.

## Reproducibility

The strict combined-candidate check passed against the tested ZIP and installation with `--require-fresh-live` and `--require-unchanged-providers`. Both active scopes matched, including the installed OpenMap version and source. It checked 148 integration folders, 145 installed provider modules, six manifests and 289 runtime Lua files, and ran 309 Lua suites. All 18 compatibility checker tests passed. The OpenMap replay with the latest-version check and the zone provider checks passed. Archive comparisons and simulations cannot certify the four candidate versions in a live client.

### Reviewed ZIPs

| Publisher file | SHA-256 |
| --- | --- |
| 10537166 | `85f0a11b1824d34de5f0ce59f4bab6b0846b9a290a7158bcd34359490fd1cba1` |
| 10692411 | `50245aa6b61cc02202a78ccb6427763506ca2976e15547a432afcad5f371fa7d` |
| 10653628 | `a183616c5e7c50bf8fe2635140f70187f7c49156254ee7eecaee30bd741ca799` |
| 10691951 | `d63bf3be1845d7513106f8cd6f1222f374ca48fce56b9893550e57179fbb8085` |
| 10612302 | `662e8e00f4efa0330bb03cd6df11d5b39ac4dcd94d6b1a6fc8f59ba706f7ef58` |
| 10693531 | `f28ba0075def0f3f08287f080b0683a7ffad9a9db2f056d6aaead2041a4b74ab` |
| 10673119 | `f7680cd90c0f3f1908c383551784656ff74aa1c794623bed68c54f865f47055e` |
| 10693443 | `2d6a8ada3a0ea43c19053086d467776471c24bca93cc504e978f8fcf6a0c06a9` |

[Backpack record](forever-backpack-release-qa9b.json) · [Restart record](forever-workspace-restart-qa9b.json) · [QA9b diagnostics and earlier checks](qa9-updates.md)
