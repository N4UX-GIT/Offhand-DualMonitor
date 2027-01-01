# Visual onboarding release regression on Forever

On 30 December 2026 the exact add-on ZIP passed both active [Forever release checks](../../COMPATIBILITY.md#forever-release-pass). This is a private build from `aaf0129d`, based on the compact controls follow-up to QA10e R2. No publication or release sign-off.

## Live results

[203 measurements in 13 sessions](visual-qa10e-release-check.csv) cover Forever 1.60.1.71619 on Windows, English keyboard UI and Blizzard Modern. The right 2560 × 1440 display was Mainhand and the left display held the workspace. The two displays formed a 5120 × 1440 window. Companion 2.1.9-beta.10 stayed running across the full game restart.

| Check | Observed result |
| --- | --- |
| Native to Baganator | B opened the combined bag at 16:32:54. Enabled Baganator 879 with Syndicator 296 and reloaded while it was open. Single view was visible on the left at 16:33:06 before any bag input. |
| Keep-open key | With keep-open enabled, pressing B left the same bag at the same size and position. |
| Explicit bag close | Clicked the X at 16:33:26. Both bag types were closed after reload. B reopened the same single view at 16:33:45. Restored the previous key setting. |
| Ordinary reload | The workspace planner staged the previously unassigned Character position. C opened the pane. Sessions 3 and 4 matched at 16:33:53 and 16:34:08. |
| Interrupted reload | Session 9 recorded both the key and leave events at 16:36:02 with restoration pending and map, Character and bag hidden. Session 10 recovered all five panes, measured again at 16:37:10 and 16:37:11. |
| Full restart | Client 31988 left at 16:37:20. Waited for exit, launched client 34180 through Battle.net and spanned at character selection. Sessions 10 and 11 matched, including two samples at 16:39:08 and 16:39:15 before panel input. |
| Explicit Character close | C closed Character at 16:39:18. It remained closed after reload at 16:39:33 and after the setup guide reload at 16:42:25. The other four panes still matched. |

The measured rectangles below matched to 0.01 physical pixel at the settled checkpoints. Origin is the bottom left of the client. Finder and Collections stayed closed. Character remained at frame level 2 above the level 1 map, both at MEDIUM strata and full alpha. Chat measurements use Chattynator's hyperlink handler. The CSV contains no chat text.

| Pane | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| OpenMap 0.8.19.2 | 15.75 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 1328.72 | 43.74 | 627.03 | 1331.97 |
| Baganator single view | 1963.71 | 687.94 | 572.25 | 735.00 |
| Character | 118.13 | 651.00 | 828.19 | 635.25 |
| Chattynator 251 primary | 1963.71 | 40.69 | 579.23 | 581.91 |

**Excluded attempt.** In session 5, Forever blocked the temporary observer's timer-initiated reload. BugGrabber attributed the single action to `ZZ_OffhandReleaseQA` in `Probe.lua`. Its count persists through 13 samples. The sample labelled `interrupted` therefore does not establish a second reload. Replaced the observer's timer action with a temporary, previously unbound shortcut and verified the actual leave event in session 9. The observer was separate from the package. All other sessions recorded zero current-session errors and blocked or forbidden actions. All 203 samples recorded zero resilience issues or Baganator and Chattynator bridge errors.

In the CSV, `saved` records the map, Character, Baganator single and native combined flags in that order. Provider handoff can retain flags for inactive roots. The visible rectangles are the test for open and closed panels. `bridgeErrors` records Baganator then Chattynator. The timestamps are local client times. Early samples describe restoration in progress.

## Step headings and onboarding

The guide, practice tour and wizard share a gold step counter with short rules. Practice instructions occupy their own block. The wizard measures the next action separately and clears it when a page has no recommendation. The first automated pass found an unnecessary visibility call unsupported by the slider test's font string. Removed that call and reran the suite.

Checked all four practice pages, Back, Swap sides, Replay and Done. The longest copy cleared the illustration. Checked all five wizard pages through the HUD preview without creating or switching HUD layouts. Restarted the isolated guide, selected Companion, returned from Placement to Window, advanced again and reloaded through the guide. **Check your screens** opened and **Adjust alignment and scale** led to the seam page. Cropped examples are stored locally in `dist/visual-qa10e-release-check/qa`.

## Package and checks

The comparison before staging detected the earlier ExpandedMap, eleven locales, Controls, Onboarding, Options, SetupVisuals and Wizard files. The candidate also supplied both setup textures. All 305 ZIP files matched the temporary installation before launch. After spanning and login only the generated topology, window coverage and Forever state differed. The exact ZIP and installed candidate passed `check-compatibility.py --require-fresh-live` with the matching installed OpenMap source. See the [backpack](../../../tests/compatibility/forever-backpack-release.json) and [workspace](../../../tests/compatibility/forever-workspace-restart.json) receipts. The previous [backpack](forever-backpack-release-qa10e.json) and [workspace](forever-workspace-restart-qa10e.json) receipts are unchanged archives.

* Six manifests, 291 runtime Lua files, 314 Lua suites and 112 Python tests passed, including 18 compatibility checker tests. All 145 installed provider sources were reviewed. Ten OpenMap replay cases passed and the latest stable version matched v0.8.19.2.
* Website integrity covered ten pages and 594 local references. Twelve Chromium cases passed. There were no website or Companion code changes in this follow-up.
* The shared knowledge base search for Forever binding APIs returned source examples. Live bindings and client behavior were measured directly. No inference about combat safety was made from those examples.
* Removed the observer and temporary installation, verified all 713 original files by hash, checked the screenshot inventory and reopened the Store Companion. The shared desktop reservation was released.

The local directory `dist/visual-qa10e-release-check` includes the following verified artifacts.

| File | SHA-256 |
| --- | --- |
| Offhand-v2.1.5-beta.56-visual-qa10e-release-check.zip | `1BEC3DB45E5904A55F055A359C1A184C5DC86BB4C9A08590927837ADAAE15896` |
| Offhand.exe | `C94144B4C7589963DA98AC64F26A20ADA904789AB360C097556AF4CD060CEEE4` |
| Offhand-Companion-v2.1.9-beta.10-visual-qa10e-release-check.zip | `9F8E105EF266945644325FA8D7798C98A820BA7C316D0CC53CFB586B1CC8E2D5` |
| Offhand-Complete-v2.1.5-beta.56-visual-qa10e-release-check.zip | `A13EA1429DC417EC2F01D9C93E6DE8AF75A02C2380C4712B7C9F00FAE3FF6A9B` |

The [later detached chat run](visual-qa10e-interactions.md) extended coverage on the same ZIP to two undocked native tabs with Prat enabled and disabled. It includes a full restart and a separate Blizzard control.

The results below describe the original keyboard and display run. Combat, controller input, merchants, banks, item actions, secondary detached chat, roster changes, other monitor pairs, character switching and provider versions, MoveAny, physical dragging and changing quest width remain outside this run. No live non-English, manual or FancyZones completion, HUD creation, or reporter acceptance is claimed. Changes to the tested ZIP require fresh evidence.
