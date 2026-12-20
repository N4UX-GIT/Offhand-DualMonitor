# Forever candidate 97, 20 December 2026

Offhand 2.1.5-beta.53, private build hud-recovery-97, on Forever 1.60.1.71542 with Companion 2.1.9-beta.9. The package SHA-256 is `4e5c5cee45d950a2e6e6c801a84948012dfe7ea8b4da65f4209f1423c9e2fe1a`. Three 2560 × 1440 landscape monitors were connected. The live checks used two of them with Mainhand on the right, and a maximized single window. Coordinates are physical pixels from the lower left. All checks were out of combat.

## Default UI returning from DPP

The [previous report](HUD-RECOVERY-96.md) records the original Player and chat failure, the cause, and two additional anchors that still reset when selecting Modern directly. In 97 the same reversible positioning code that handles personal resources and external defensives during recovery also runs on stock Modern selection and editor transitions. It checks the exact native anchor. Manually placed offsets, protected frames and previews owned by a provider remain excluded. The tests cover [selection and exit](../tests/forever-modern-preset.lua) and [custom points and provider ownership](../tests/forever-centered-roots.lua).

The original screenshot had the default Player frame at x=1922 and ChatFrame1 at x=42. Mainhand began at x=2560. With the existing DPP Centered layout active I disabled DPP and reloaded. The refresh dialog was visible. I inspected the original copy without accepting a refresh, then selected Modern and repeated the preview. The on-screen preview and the native frame trace agreed.

| 97 time | State | Player x | Chat x | First action x | Personal resources x | External defensives x |
| --- | --- | --- | --- | --- | --- | --- |
| 15:17:43 | Old DPP copy, refresh pending | 3202 | 2602 | 3119 | 3228 | 3609 |
| 15:17:44 | Edit Mode | 3202 | 2602 | 3119 | 3228 | 3609 |
| 15:17:45 | Edit Mode closed | 3202 | 2602 | 3119 | 3228 | 3609 |
| 15:18:13 | After another reload, preview on the same copy | 3202 | 2602 | 3119 | 3228 | 3609 |
| 15:18:16 | Selected Modern | 3202 | 2602 | 3119 | 3228 | 3609 |
| 15:18:18 | Modern preview | 3202 | 2602 | 3119 | 3228 | 3609 |
| 15:18:20 | Modern preview closed | 3202 | 2602 | 3119 | 3228 | 3609 |

The first update after the layout change had both corrected anchors. Both previews placed Target at x=4200 and Focus at x=4464. The spell overlay was centered on Mainhand at 3840,720. A separate detached Chattynator workspace window is user-directed and belongs on Offhand.

## DPP and the small map

On the maximized DPP baseline, the map frame was 32,627 491 × 331. Once the span settled it was 2594,660 516 × 348 before and after applying the saved layout. The map ID was 1453 and the content measured 1814 × 1210. This measures the canvas and selected map. The [earlier investigation](HUD-RECOVERY-96.md) separately verified rendered terrain. At 15:17:10 before pressing Restore and 15:17:23 after applying the DPP copy, Player was at x=3236, chat at x=2602, the first action button at x=3543 and the personal display at x=3228.

The first ready frame after spanning had the cooldowns aligned. During early loading and provider notifications, the logger sometimes observed coordinates from the previous window. For example, DPP Player had x=3077 during startup before reaching x=706 on the first observed frame update on a 2560-wide client. The first ready update on the span followed a pending sample by 449 ms. Provider notifications also reported chat temporarily in native coordinates. These observations do not establish what was visible during loading or rule out occasional resize stalls.

## Comparison with the full-size Modern reference

The supplied single-monitor screenshot is the visual reference. I used a maximized 2560 × 1369 client with the native Modern preset for the numerical reference. Offhand and the test observer were still loaded. The editor dialog itself covered more of the center in this run. The optional previews selected in that dialog differed from the screenshot, and the Damage Meter option was unavailable. Only the listed frames were measured for this comparison. Text rasterization was not compared pixel by pixel.

These are outer rectangles of the live frames during Edit Mode on the same character at 15:31:34 and 15:31:05. They include transparent margins. The span had a 2560 × 1440 Mainhand with its left edge at x=2560. I scaled the single-screen distances from the appropriate screen anchor by 1440/1369. Chat uses the left edge, the minimap uses the right edge and the remaining horizontal coordinates use the center. Y is measured from the bottom. The largest absolute difference across x, y, width and height was 0.87 physical pixels using the rounded input rectangles.

| Frame | Full-size single x,y width × height | Right Mainhand x,y width × height |
| --- | --- | --- |
| Player | 673,285 265 × 114 | 3202,300 278 × 120 |
| ChatFrame1 | 40,165 491 × 194 | 2602,174 516 × 204 |
| Action button 1 | 594,2 51 × 51 | 3119,2 54 × 54 |
| Secondary status bar | 594,58 1360 × 19 | 3119,61 1430 × 20 |
| Personal resources | 698,434 228 × 39 | 3228,456 240 × 41 |
| External defensives | 1060,1289 439 × 51 | 3609,1356 462 × 54 |
| Target | 1622,285 265 × 114 | 4200,300 278 × 120 |
| Focus | 1873,302 199 × 86 | 4464,318 209 × 90 |
| Minimap cluster | 2249,1046 311 × 323 | 4792,1100 328 × 340 |
| Spell overlay | 1163,568 234 × 234 | 3717,597 246 × 246 |

The direct single-to-span check on Modern at 15:32:38 to 15:32:41 repeated the settled Player, chat, first button, minimap and resource rectangles. One earlier sample on update 700 saw the new physical width while the previous geometry revision was still active, ahead of the recorded display and scale notifications. Player was at x=708 and chat at x=42. The next update, 172 ms later, had x=3202 and x=2602. The trace establishes an intermediate state. It cannot show whether Windows presented that frame. A brief resize flash remains possible.

## Blizzard window tests

The native panel runs on 97 took place between 15:18:42 and 15:21:29. A private test addon opened real frames, simulated drops through the Offhand drag-stop handler, closed them, reopened them and compared the settled rectangles. This checks placement and persistence independently of physical mouse hit testing. The first request to start the second set arrived while the Mainhand run was still busy. It was skipped, so the entire Offhand set was rerun. Each of the six panels matched after reopening on both screens. Spellbook and Talents used different pages of the same parent. Character was tested separately with the C key and simulated drops in both directions.

| Window | Mainhand x,y width × height | Offhand x,y width × height |
| --- | --- | --- |
| Character | 2752,661 757 × 581 | 120,709 757 × 581 |
| Spellbook | 2752,378 692 × 864 | 120,426 692 × 864 |
| Talents | 2752,392 1462 × 850 | 120,440 1462 × 850 |
| Group Finder | 2752,600 550 × 642 | 120,648 550 × 642 |
| Map | 2579,730 1242 × 641 | 24,14 2521 × 1301 |
| Social | 2752,432 492 × 810 | 120,480 492 × 810 |
| Collections | 2752,515 844 × 727 | 120,563 844 × 727 |

## OpenMap 0.8.19.2

- With the installed `widenForLog` setting off, the map measured 1932 × 1361 at 2874,50 on Mainhand and 314,50 on Offhand. After reload at 15:22:13 it still measured 1932 × 1361 at 314,50. M closed it.
- With widening on, the quest pane expanded to a total of 2531 × 1340. When opening and explicitly asking to recover on Mainhand in one operation, an early sample still showed the map at x=0 on Offhand while the delayed recovery was pending. It settled at 2574,71 on Mainhand at 15:22:36. Requesting Offhand moved it to 14,71.
- Collapsing the pane at 15:22:39 produced 329,71 1902 × 1340. These bounds persisted through reload at 15:22:53. Expanding returned to 14,71 2531 × 1340. The provider retained its saved width of 1006 UI units. The provider replays also passed for both settings through 0.8.19.2.

## Backpack handoff and full client restart

Blizzard combined bags were replaced by Baganator 876 with Syndicator 296. The native bag and keep-open key were exercised using B. The observer activated the provider close button.

- At 15:22:56 the Blizzard combined bag opened at 2030,14 516x416. Enabled Baganator with the bag visible. At 15:23:07, 15:23:11 and 15:23:16, before pressing a bag key, Baganator was at 2022,14 523x574 and the native bag was absent.
- At 15:23:16 and 15:23:17 Baganator stayed at 2022,14 523x574 across B with keep-open enabled and OffhandWorkspaceToggleKey bound.
- Used the Baganator close button. The panel was absent at 15:23:18 and after reload at 15:23:27 through 15:23:37. B reopened it at 2037,26 523x574 on Offhand at 15:23:38.

The workspace test followed the Chattynator 250 window via its hyperlink handler. The deliberately overlapping test windows make comparison possible while all are open. The game process changed from 45144 to 28500.

- At 15:26:40 OpenMap expanded at 14,71 2531x1340, Baganator at 2022,26 523x574, Chattynator at 1979,36 521x1380, Character at 120,709 757x581, Group Finder at 120,648 550x642 and Collections at 120,563 844x727. All six matched after reload at 15:27:03.
- C closed Character at 15:27:04. After another reload it was still closed at 15:27:17 with the other five rectangles unchanged. Restored to a single maximized window, then exited normally. The logout event was recorded at 15:28:08.
- Launched from Battle.net, maximized, entered the same character and spanned again. At 15:30:16, before any panel input, Character was closed. The other five positions and sizes matched. At 15:30:17 C reopened Character at 120,709 757x581 with all five other rectangles still matching. Player stayed at 3202,300 and the first action button at 3119,2.

## Package verification

The Forever release check with `--require-fresh-live`, the installed addon and the exact test ZIP passed. It matched the [backpack handoff](../tests/compatibility/forever-backpack-release.json), [restart evidence](../tests/compatibility/forever-workspace-restart.json) and installed OpenMap provider. The package comparison checked all 296 archive entries against the working tree, including the six candidate labels. Installed file comparisons excluded two Companion-generated state files. The bridge audit, 298 Lua suites and 79 Python tests passed, including 18 checker tests.

## Test limits and cleanup

The shared knowledge lookup did not establish event order on this build. These results use local source and live frame observations. The tests were outside combat with automatic redirection enabled. Exposure to combat restrictions, controller input, redirection disabled and other users’ exact saved configurations remains unverified.

The separate provider simulations on this build passed 20,304 DPP cases, 2,256 Daylight role copies and 11,280 EllesmereUI selections over 1,128 span configurations. EllesmereUI used 280 vendor fallbacks. The bridge kept 140 Healer Hub pet bars within Mainhand. Portrait monitors and the other replacement UIs were simulated on this build. The live checks above used DPP and Blizzard.

At 15:33:41 the game closed with DPP and Modern selected on the maximized display. The temporary observer logged 537 snapshots, no recorded Lua errors and no changes to the five original layout exports. All 135 protected files matched their backup hashes after cleanup. The observer was removed and the private build was left installed. No publication or community messages.
