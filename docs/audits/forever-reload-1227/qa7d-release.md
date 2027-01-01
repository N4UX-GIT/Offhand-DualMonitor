# Forever QA7d live checks

The QA7d addon ZIP passed the backpack and workspace restart checks on Forever 1.60.1.71619. The private package uses Offhand 2.1.5 Beta 55, candidate `zones-border-layout-qa7d`, SHA-256 `93681e8ca0eb7782925d442a4ac9529a35fe83a009ed53326aa9548970666aa6`. Companion was 2.1.9-beta.10. Testing began on 28 December 2026 and continued past midnight local time.

Two 2560 × 1440 displays were selected at 100% render scale with Align Gamepad Aim enabled. On the 7680 × 1440 padded surface Mainhand was always x 2560–5120. Left Mainhand put the workspace at x 5120–7680 and right Mainhand at x 0–2560. Measurements are physical pixels from the lower left of the game surface unless marked as UI units. The normal 22 selections included Chattynator 251, OpenMap 0.8.19.2, Baganator 878 and Syndicator 296. A temporary observer sampled the public UI out of combat. It recorded the chat root via its hyperlink handler, without message text.

## What changed

* **Chattynator 251.** QA7 accepted only 250. With an existing approved fit, QA7 left the keyboard window at x 3156.56. In native Gamepad mode that window extended 520.07 pixels past the player's left edge. The 250 and 251 provider archives matched for API/Main.lua and Display/Main.lua. The tab changes concerned whisper notification colors. The bridge now accepts both reviewed versions. Tests cover an unknown version, changed points, profiles and sizes. There is no automatic consent for a new placement.
* **Interrupted restore.** On QA7b a second keyboard-triggered reload started before the first display pass finished. The map was pending and hidden. At exit its saved flag changed from true to false, and the map stayed closed. QA7c preserves the pending map for the same profile during that transition. On QA7d session 58 the flag survived the second reload. Session 59 restored all four windows. Tests also cover an explicit cancellation, a different profile, both exit events and a closed map after settlement.
* **Map and Character.** In QA7c session 46 OpenMap first appeared at x 22.75, then x 5136.72. Its saved flag was false by the first sample. It disappeared as Character restored. The delayed restore had required that stale flag to avoid requesting a competing Blizzard panel slot. QA7d rechecks the live map's position and visibility and honors an explicit Mainhand position. It never opens a closed map in that check. The same guard covers Group Finder in simulation.
* **Bag fallback.** A Canvas top-edge position can omit the bag snapshot version. Saving that record unmodified for a zoned backpack allowed the old bottom-edge migration to add a height again. The visible zone held while the stored fallback rose from 1078.67 to 1638.67 and 2198.67 UI units. QA7d copies and marks an ordinary Canvas position before saving the zone's open state. The legacy conversion still applies to actual old bag snapshots. The test restored the backed-up coordinate for this profile only. QA7d does not guess past positions for other users.

## Final package observations

On left Mainhand the B key was bound to TOGGLEBACKPACK. It closed the native combined bag at 23:54:03 and reopened it at (7083.71, 857.25), 564.37 × 565.69. With the native bag open we enabled Baganator for the character and reloaded. At 23:54:17 its single view appeared on Offhand before another B press. With keep-open enabled, B left its bounds unchanged at 23:54:26. The observer invoked the actual close button. A second later the bag was hidden. After reload at 23:55:15 native, single and category roots were all hidden. B reopened the same view at 23:55:20 and the original key preference was restored.

Character had no workspace assignment. We used Offhand's opening-position planner temporarily. The following bounds matched at 23:55:20 before reload, 23:55:36 after reload, 23:56:00 after interrupted reload and 23:58:10 after a full exit and launch through Battle.net. The span was applied at character selection. No panel key preceded the first restarted sample.

| Window | Left, bottom | Width × height |
| --- | --- | --- |
| OpenMap | 5136.72, 38.04 | 1945.70 × 1385.17 |
| Quest pane | 6449.68, 43.74 | 627.03 × 1331.97 |
| Baganator | 7083.71, 687.94 | 572.25 × 735.00 |
| Character | 5238.13, 651.00 | 828.19 × 635.25 |
| Primary Chattynator | 7083.70–7083.71, 65.63 | 579.23 × 581.91 |

Group Finder and Collections stayed closed. The bag fallback stayed at (1500.95, 1078.67) UI units before and after restart.

On the next launch we selected Display 1 as right Mainhand. At 00:01:07 the map was at (15.75, 38.04), Character at (118.12, 651.00), the backpack at (1963.71, 687.94) and keyboard chat at (1963.71, 65.63). The sizes matched the left-side run. The bag fallback still matched.

In Gamepad layout 9 the primary chat was at (2620.74, 22.08), size 656.20 × 659.23. The player frame began at x 3292.69. The measured clearance was **15.75 pixels** on left Mainhand at 23:53:11 and right Mainhand at 00:02:00. This check used the existing approved fit. Both keyboard samples used the original workspace zone.

## Scope and cleanup

* The [measurements](qa7d-live.csv) cover the controls and final build. Rows identify the candidate and session. Rectangles contain left, bottom, width and height. The first status value counts current-session BugGrabber entries, followed by Chattynator and Baganator bridge errors, layout ID and keyboard focus. The fallback column gives Canvas x, y and version, then snapshot y and version. The recorded time is local. Sessions 62 onward follow midnight.
* There were no observed errors or blocks on the QA7d run. On QA7b, the temporary observer's timer-based reload was blocked by Forever in session 24. The timer was removed. The interrupted-reload trials used an explicit key press, and the observer was never part of the ZIP.
* The restart check is for keyboard mode. The workspace map was closed in native Gamepad mode and stayed closed on returning to keyboard in sessions 51–52. We used M to reopen it for the keyboard test. A separate manual C press on QA7b dismissed an open map, also observed on QA6c. This run does not establish that Offhand caused the manual toggle behavior. Neither case is covered by the delayed panel fix.
* The primary chat window, keyboard B, and the actual Baganator close handler were exercised. Separate floating tabs, a physical drag on 251, physical controller input, combat, merchant and bank interactions were outside this pass. Earlier hands-on results used Chattynator 250. EllesmereUI was disabled. Its installed 10.2.6 suite differs from the reviewed anchor inventory. The source audit flagged that change and its baseline was left intact. No 10.2.6 live compatibility claim follows from these results.
* The original map, backpack and Character were closed again. The temporary Character position, native bag flag and observer were removed. All 22 addon selections, both Blizzard layout caches, keyboard preference 8, Gamepad preference 9, chat point and size, approved fit, tracker and Companion preferences matched. The client closed in keyboard mode. The saved window setting is 2560 × 1440 with render scale 1. The measured restored client area was 2405 × 1353. Display 1 and aligned aim remain selected. Chattynator 251 added three icon preferences. Two cached Blizzard bag dimensions differed by less than 0.0002 UI units. We kept those provider and rounding changes.

## Verification

All 297 packaged files outside the three Companion-generated paths matched the Forever installation. The fresh-live checker passed both scopes with the exact ZIP and installed path. OpenMap 0.8.19.2 matched and the reviewed provider replays passed with the latest-version check. The combined candidate passed 308 Lua suites, 18 checker tests, four bridge audit tests, five anchor checker tests, the bridge audit and manifest, XML and Lua validation.

The primary development checkout contains the map changes. The layout worktree contains the Chattynator and bag changes. Their respective checks passed 268 Lua suites and 17 checker tests, and 302 Lua suites and 18 checker tests. The combined QA7d source and active receipts are in the private candidate directory. The combined patch applies to QA7. Earlier checkout receipts remain historical. No public release was made.
