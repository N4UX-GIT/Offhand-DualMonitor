# Forever release checks for dpp088-rc1

## Setup

- 2026-12-26, Forever 1.60.1.71619, Nog Tester, out of combat.
- Exact ZIP: Offhand-v2.1.5-beta.55-dpp088-rc1.zip, SHA-256 `CA21B117B7740774190064A8BE7539BE8FBE9AE236553DE118FB56663BDC01BD`. All 297 installed files matched the ZIP byte for byte.
- Store Companion 2.1.9 Beta 9, executable SHA-256 `71ABB17940C44BBEE407BB6AA3B58F26E5B53B49272996D9FF936786BDF38329`. Primary 2560 × 1440 landscape Mainhand on the right and secondary 2560 × 1440 landscape workspace on the left.
- Providers: DefaultUI++ 0.8.8, OpenMap 0.8.19.2, Baganator 878 and Syndicator 296. Workspace Character and detached chat are Blizzard frames.
- OpenMap's latest provider check and all ten reviewed replays passed again. The earlier candidate compatibility, Lua and DefaultUI++ results apply to this same ZIP.

## Backpack release

All three cases passed.

1. With Baganator disabled, combined bags enabled and the default B binding verified as TOGGLEBACKPACK, B opened Blizzard's combined backpack on the workspace. While it stayed open, enabled Baganator for the same character, saved addon selection and ran /reload. Before any further bag input, Baganator was loaded and its backpack visible on the workspace at the same left coordinate as the native backpack (1212.857 frame units).
2. The keep-open setting was true. The visible Baganator backpack kept identical rounded scale-adjusted bounds before and after pressing B (849, 166, 305 × 153).
3. Baganator's own close button hid the backpack. An isolated repeat confirmed it was still hidden after /reload before any bag input. B then reopened it on the workspace, entirely to the left of Mainhand.

Reference captures are 03-native-backpack.jpg, 04-baganator-handoff.jpg, 05-baganator-closed-reload.jpg and 06-baganator-reopened.jpg in dist/dpp088-rc1.

## Workspace restart

Passed for the settled workspace. OpenMap, the Baganator backpack, Blizzard Character and a dedicated detached Blizzard chat window restored open on the left display without panel input. Spellbook stayed closed and subsequently reopened with P.

Placed Character through Offhand's workspace planner. Created and undocked a disposable native chat window called Offhand Restart QA. The first reload left it open and detached and moved it from (105.00, 72.19) to (114.84, 78.95) pixels. Its dimensions stayed the same. This was a one-time adjustment during this run. The settled position then survived a full exit, fresh process, and Companion re-span at character selection. PIDs were 12948 before and 41804 after.

| Panel | Before full exit, after setup reload | After cold restart and re-span |
| --- | --- | --- |
| OpenMap | 15.75, 414.36, 1957.37 × 1009.89 | 15.75, 414.36, 1957.37 × 1009.89 |
| Baganator | 1766.46, 28.61, 572.25 × 286.13 | 1766.46, 28.61, 572.25 × 286.13 |
| Character | 1632.06, 773.25, 828.19 × 635.25 | 1632.06, 773.25, 828.19 × 635.25 |
| Detached chat | 114.84, 78.95, 643.12 × 317.63 | 114.84, 78.95, 643.12 × 317.63 |
| Spellbook | Closed | Closed |

Bounds are x, y, width and height in physical pixels from the bottom left. Reference captures are 07-workspace-before-reload.jpg, 08-workspace-after-reload.jpg and 09-workspace-after-restart.jpg in dist/dpp088-rc1. M closed and reopened OpenMap. Toggling the quest pane moved the map width from 1957.37 to 1327.60 pixels and back to 1957.37 while retaining the same left, bottom and height. The observed behavior corresponds to the provider's widen-for-quest-log mode.

FrameXML and taint log timestamps and sizes stayed unchanged through the measured scenarios. These cases cover one character, one dual-landscape display pair and these provider versions. Merchant and bank sessions, item interactions, controller inputs, combat, and other chat or window providers were outside this run.


## Release gate and cleanup

The strict release checker passed on the exact installed ZIP with both live receipts refreshed and OpenMap's installed fingerprint matching. It ran all 298 Lua suites. The archive retained its SHA-256 after the run. The candidate carries a private QA label.

Closed the temporary chat window and the test client. Restored the prior addon and verified its TOC hash. Verified all 59 backed-up settings files, including native chat settings. Companion's Store settings file hash matched its pre-test value. Released the shared desktop reservation.

