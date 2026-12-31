# First Map R5 live checks

31 December 2026 · Forever 1.60.1.71619 · **Superseded test build, hold publication**

The [R6 follow-up](first-map-qa10i-r6.md) fixes the profile leak found here and repeats the live checks. For the historical R5 run, use `dist/paired-first-map-qa10i-r5` on `codex/first-map-qa10i`. The add-on is Beta 56 at `7d241bcd`. The private Companion 2.1.9-beta.10 executable is identical to [R4](first-map-qa10i-r4.md). R4 remains the reference for the three-display setup run. Session numbers below restart for each test series.

## HUD and EllesmereUI

- [x] **Reproduced on R4.** Started fresh on a 1920 × 1080 window. Used two 2560 × 1440 displays, Mainhand on the left, with EllesmereUI 10.2.7 Core, Action Bars, Unit Frames and Quest Tracker, plus its options and locales. The optional minimap was absent. Checked the backup export and captured a 16,743-byte provider export privately.
- [x] **Created a separate HUD.** Started on Modern with six custom layouts and three of five character slots used. Followed Confirm & set up HUD, Create Mainhand HUD and the reload. The new copy used the next distinct name ending in (3), layout index 10 and a fourth character slot. On R5 the observer waited for all six original layouts before comparing them. The early R4 baseline missed those rows, so only the R5 per-layout comparison counts.
- [x] **Imported through the guide.** Followed Fit to Mainhand and Review profile import. Unit Frames was the only eligible section. Used a distinct name, imported the selected section into a copy, finished and reloaded. The copy was active and distinct from the source. On R5, Open map on Offhand showed the stock map wholly on the right at x=2574.40, width 2531.20.
- [x] **Fixed tracker overflow.** After R4 created the HUD, the tracker ended at x=2614.40, 54.40 pixels into the workspace. The generated layout lacked the stock Modern grid. Without the minimap the bridge missed the saved corner alignment. R5 recognizes the verified wizard anchors before reserving space for the side bar. No new profile writes are needed. Both sides and the exclusions for changed, linked, unpaired and protected placements have regression coverage.
- [x] **Retested R5.** After confirming the split, the tracker ran from x=2150 to 2482.40. It left 77.60 pixels to the seam and 7 pixels to the bar at x=2089–2143. The same geometry held through import, reload, source selection and deletion of the copy. The initial unconfigured span before confirming the split is separate.
- [x] **Rolled back.** Switched to the source via EllesmereUI, reloaded and removed only the temporary copy. Used Offhand's original layout restore on R5 and removed only the generated layout in Blizzard Edit Mode. All six originals matched and Modern was active again. Source export values changed on resize before import, including fractional rounding of four cast-bar widths. Returning to the original window restored the source comparison. Both Blizzard layout cache files matched the originals byte for byte at exit before restoring any backup.

The [R4 HUD measurements](first-map-qa10i-r5/hud-r4.csv) and [R5 HUD measurements](first-map-qa10i-r5/hud-r5.csv) contain 65 and 49 samples. A temporary in-game observer measured the frames and called guarded provider and Offhand rollback functions. The actual guide, import review, reloads and Blizzard layout removal used live controls.

## Chattynator 251

- [x] The existing profile had one window with three tabs. A disposable copy with an empty second window loaded using Chattynator's saved configuration. The observer compared its public window list, visible child frames, primary hyperlink anchor and saved positions and sizes. No chat was sent.
- [x] Both panes kept their geometry through creating an Offhand workspace, reloading, exiting WoW and launching again. They matched at 03:34:38 and 03:34:49 before panel input. The primary was at (1963.71, 40.69), size 579.23 × 581.91. The second was at (3084.38, 479.06), size 448.88 × 225.75. OpenMap and Baganator matched their earlier rectangles.
- [x] Reactivated the original workspace and removed the test workspace. Reloaded with both panes still present, then reinstated the original Chattynator profile and removed the test copy. After Restore Window and re-span the original pane returned to its starting rectangle. All 44 [Chattynator samples](first-map-qa10i-r5/chatty.csv) matched the original saved positions and sizes. The three flags in `config` indicate the active configuration matched the staged copy, the handler was anchored to the primary and the temporary profile existed, respectively.

Keep-open was shared when switching back, as expected from the [workspace field list](../../Core/WorkspaceProfiles.lua). The separate placement test below uses a per-workspace setting. The initial observation of keep-open alone cannot demonstrate workspace isolation.

## Backpack and workspace restart

The [122 panel samples](first-map-qa10i-r5/panels.csv) and [79 native chat samples](first-map-qa10i-r5/chat.csv) cover nine sessions on two processes, with right Mainhand and keyboard controls. Coordinates are physical pixels from the lower left of the game window.

- [x] Opened Blizzard combined bags with B. Enabled Baganator 879 with Syndicator 296 and reloaded. Single-view bags opened on the left without a second keypress. B retained the window with keep-open selected. The X closed it, reload kept it closed and B reopened the same rectangle. Restored ordinary toggling.
- [x] With Prat and Chattynator disabled, placed two empty detached panes via the native drag-stop callback. The eastern pane was hidden until the placement step. Both pane positions and the four panels matched after a normal reload.
- [x] The first interrupted reload attempt was late. At 03:27:33 the next guarded input reloaded during pending restoration with map, Character and bag still closed. Session 7 recovered all six rectangles by 03:27:43.
- [x] Exited WoW at 03:27:48 and relaunched through Battle.net. Manually spanned at character selection. All six matched at 03:29:22 and 03:29:33 before panel input. Character remained above the map. Finder and Collections stayed closed. Closed Character with C and the eastern QA tab via Blizzard's close function. Both stayed closed after reload. The western pane stayed in place.

| Window | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| OpenMap v0.8.19.2 | 15.75 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 1328.72 | 43.74 | 627.03 | 1331.97 |
| Baganator | 1963.71 | 687.94 | 572.25 | 735.00 |
| Character | 118.13 | 651.00 | 828.19 | 635.25 |
| Western chat | 537.60 | 748.80 | 564.38 | 157.50 |
| Eastern chat | 3507.20 | 864.00 | 465.94 | 157.50 |

## Prat and workspace profiles

- [x] Tested Prat 3.9.117 with Chattynator disabled. Session 1 loaded with the second test slot hidden. While the client was closed, confirmed the slot had no messages or channels, restored only its visibility and re-enabled the temporary observer's controls. From session 2, placed the panes on opposite displays. Both survived reload with their tab positions recorded in the [Prat measurements](first-map-qa10i-r5/prat.csv).
- [x] With two visible panes, copied the original Offhand workspace. Both started without a saved Character position. Applied a left-hand placement only to the copy and opened Character with C.
- [x] Turned on automatic span with a 15-second delay in the temporary portable configuration. With the first-use reminder still enabled, the log reported the expected pause for manual confirmation. Chose Don't ask again, confirmed the span manually and verified all six rectangles on restart at 03:43:37 and 03:43:48.
- [x] On the next launch Companion detected the new process and automatically spanned the 5120 × 1440 window at 03:45:06. At 03:45:11 it reported a stable span. The two processes were launched serially with the previous process fully exited. This leaves the rapid-relaunch race open.
- [x] Matched all six rectangles at 03:45:40 and 03:45:51. Closing the eastern tab removed its saved position. It stayed closed on reload.
- [ ] **R5 failed profile isolation after reload.** The [Prat panel trace](first-map-qa10i-r5/prat-panels.csv) shows that the original workspace had no Character placement at 03:46:04 or 03:46:20. After reload it had the copy's placement at 03:46:34. Even after deletion of the copy, C opened Character there at 03:47:05. The saved account exceeded the 5,000-entry snapshot budget. A field-specific fallback restored the old (90, 980) anchor with no region-relative coordinates. This defect is outside the two release receipt scopes. Hold R5.

## Release checks and limits

The shared WoW knowledge search covered Forever 1.60.1.71619, Edit Mode and the providers. The exact build had gaps in its declarations. Installed provider source and observed client behavior determined the results. Only keyboard and out-of-combat controls were exercised. The CSVs omit profile exports, account identifiers, chat text and character names.

- [x] All 315 Lua suites, 112 Python tests including 18 compatibility checker tests, 185-file bridge audit and ten reviewed OpenMap provider replays passed. The site check covered ten pages and 595 references. Twelve setup examples, nine emulated touch tours and three manual setup links passed.
- [x] The 305 add-on files matched the private archive. The installed Forever fresh-live check passed both release scopes against the R5 ZIP. The [R4 bag](first-map-qa10i-r5/forever-backpack-release-r4.json) and [R4 restart](first-map-qa10i-r5/forever-workspace-restart-r4.json) records remain separate.
- [x] Closed the isolated clients and portable test app. Removed the observer and temporary captures. Confirmed the original installation, settings and saved data against all 715 protected file hashes. Restored the Store Companion and released the shared desktop.
- [ ] Complete the [attended checks](../BETA56-READINESS.md#attend-these-checks-before-sign-off). Include physical drags, a real Guild tab, combat, physical controller, merchant, bank, item actions, roster and character changes, physical displays and accessibility.
- [ ] Repeat the [distribution checks](../BETA56-READINESS.md#check-each-distribution-path-you-intend-to-ship) and [artifact gates](../BETA56-READINESS.md#final-artifact-gates) with fresh release versions. The public links still specify Companion Beta 9. No publication or tagging took place.
