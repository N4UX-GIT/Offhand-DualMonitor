# First Map R4 live checks

31 December 2026 · Forever 1.60.1.71619 · **Private, hold publication**

Use `dist/paired-first-map-qa10i-r4` on `codex/first-map-qa10i`. The tested runtime is `1240a57c` (Beta 56 and Companion 2.1.9-beta.10). The [R2 run](first-map-qa10i-r2.md) and [QA10i release checks](forever-reload-1227/qa10i-recovery.md) describe their original builds. This follow-up distinguishes each live run from automated checks.

## What changed

- **Three monitors.** R2 spanned all three, but the preview showed just one workspace. The 800-pixel right workspace was too narrow for Character including tabs and margins. A real C press after routing Character to the right placed it on Mainhand at x=1701.40. R3 draws all configured regions and tries 1024 pixels for new workspace widths where the existing budget allows. Smaller drafts retain a fallback and existing custom layouts are preserved.
- **EllesmereUI.** In R3 the first HUD page was built before the add-on had enabled its viewport. Only Back and Next revealed the bridge guidance. R4 refreshes that page if a HUD transfer first becomes available when confirming the split. The short guide no longer directs players to a numbered sixth step. Both EllesmereUI and DefaultUI++ instructions use the same approach in all 11 locales. A test simulating the activation-dependent bridge failed before the fix and passed afterward.

## Live setup

- [x] R2 and R3 used the same three displays at 100% scaling. The central 2560 × 1440 game display and left 2560 × 1440 display used HDR. The right 1440 × 2560 portrait display used SDR and extended 1120 pixels above the game display. R2 spanned 4160 × 1440. R3 spanned 4608 × 1440 with the game starting at x=1024. The two 1024 × 1080 workspaces started at (0, 360) and (3584, 360) in bottom-left coordinates.
- [x] R3 showed both workspaces. The first map opened at (14.40, 912.13) on the left. A Character placement rule and C put Character at (3604.48, 837.60) on the right. Reload, Restore Window and a fresh span recovered both windows. The R4 Companion is byte-identical. The four-display automated tests cannot establish live four-display behavior.
- [x] R4 used empty Offhand settings with EllesmereUI 10.2.7, its unit frames, action bars, quest tracker, locales and options. The placement page described profile export. Before the first reload the add-on only had the provisional right side. The header arrows moved the guide to the chosen left screen. After reload it followed the saved Mainhand and showed suite-specific alignment advice.
- [x] **Confirm & open map** immediately showed the EllesmereUI instructions under the short HUD stage. Explicitly deferring HUD creation produced the pending reminder. The map opened in the right workspace (x=2574.40). **Find Addon Windows** identified built-in support when searching for EllesmereUI. Both pages of the HUD preview worked. Closed without importing or creating a permanent layout.
- [x] **Combined R4 three-display retest.** Repeated a fresh Companion setup with EllesmereUI active. Both side areas appeared in the before/after and HUD previews. The first map and quest pane opened on the left. **Window Placement → Character → Workspace 2**, then C, opened Character on the portrait area. The [R4 coordinates](first-map-qa10i-r4/three-r4.csv) matched R3 on both sides. They were identical at 02:56:33 before reload, 02:56:42 and 02:56:53 afterward, and 02:57:22 and 02:57:33 after restoring the 1920 × 1080 window and re-spanning. While unspanned, both panels hid and retained their saved open flags. The warning cleared when re-spanned. The [player frame, tracker and action bar measurements](first-map-qa10i-r4/three-r4-modules.csv) were within the center screen at all four settled checkpoints.

## Backpack and workspace release checks

Right Mainhand across two 2560 × 1440 displays. Aligned gamepad aim was off. Testing used an isolated copy of the existing character settings, OpenMap v0.8.19.2, Syndicator 296, Baganator 879 and Prat 3.9.117 or native chat. Companion was left running through three full game restarts. Each new process was spanned at character selection. The temporary observer used native chat callbacks on empty test tabs and the existing placement API. No test code ships in the ZIP.

- [x] **Backpack.** With the Blizzard combined backpack open, enabled Baganator and reloaded. Single view opened on Offhand before bag input. The bound B key kept it open with keep-open enabled. Clicking the actual X, reloading and waiting kept it closed. B restored the same rectangle and the original preference was reinstated.
- [x] **Prat.** Sessions 3–5 established four panels and one detached pane. After the full exit at 02:43:54, session 6 matched all five at 02:45:34 and 02:45:45 before input. Character was above the map. Finder and Collections stayed closed. C closed Character, which stayed closed across the following reloads and the next full restart.
- [x] **Native chat.** The second seeded slot had been closed from the first Prat sample, so only one pane counts for Prat. With both chat providers disabled, the restaged empty slot opened. Session 9 placed the two native panes on opposite displays. The first attempt to interrupt restoration arrived too late. The second triggered a reload at 02:49:08 with restoration pending and map, bag and Character closed. Session 13 recovered all six rectangles.
- [x] **Second open-workspace restart.** After the 02:49:28 exit, session 14 matched the table below at 02:51:05 and 02:51:16. Closing the eastern pane cleared its saved position and it stayed closed after reload. The western pane remained in place.

All measurements are physical pixels from the window’s lower left, rounded to two decimal places.

| Window | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| OpenMap | 15.75 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 1328.72 | 43.74 | 627.03 | 1331.97 |
| Baganator | 1963.71 | 687.94 | 572.25 | 735.00 |
| Character | 118.13 | 651.00 | 828.19 | 635.25 |
| Western chat | 537.60 | 748.80 | 564.38 | 157.50 |
| Eastern native chat | 3507.20 | 864.00 | 465.94 | 157.50 |

[198 panel samples](first-map-qa10i-r4/panels.csv) and [130 chat samples](first-map-qa10i-r4/chat.csv) across 15 sessions show no observed Lua errors, blocked or forbidden actions or resilience issues. These are snapshots outside combat. [R2](first-map-qa10i-r4/three-r2.csv), [R3](first-map-qa10i-r4/three-r3.csv), [R4 onboarding](first-map-qa10i-r4/elles-r4.csv) and [EllesmereUI module samples](first-map-qa10i-r4/ellesmere.csv) have separate session numbers. The logs omit player names, account IDs and chat content.

## Verification and remaining checks

- [x] Release gate `python scripts/check-compatibility.py --require-fresh-live --installed <Forever AddOns/Offhand> --package <R4 add-on ZIP> --candidate-id first-map-qa10i-r4` passed with both current receipts, installed OpenMap v0.8.19.2, 6 manifests, 292 runtime Lua files and 315 Lua suites. All 18 checker tests and 112 total Python tests passed.
- [x] Verified 305 archive entries against source, both paired inventories, executable and all four checksums. Ran 24 Companion test scripts plus three recovery variants on the unchanged Companion build, bridge audit, 10 OpenMap replays, website integrity (10 pages and 595 local references), 50 browser viewport checks, 12 setup tour examples and 9 emulated touch tours.

| Artifact | SHA-256 |
| --- | --- |
| Add-on | `2c3ed7c9212a3e564f7add14f851229832229b3b65bc99ab93ac2afcf99f3162` |
| Complete | `e07e6b4622c1e788f9ae8e0c99a8036919a6e61eae86255c95edd5f480d0af91` |
| Companion ZIP | `2135cb5aa75a18a34ac716562df271973fba62468d772492bf6577d465b585d4` |
| Companion EXE | `28e457c5ebdb0dfd7f9f156d6c438118c98948f6abfca4722e9bcd97bcf2a464` |

The original QA10i installation, game settings, character and account files and Companion configuration matched all 715 protected file hashes after cleanup. Removed the temporary observer and nine captures. Reopened the original Store Companion and released the shared desktop.

### Still open at the end of R4

The [R6 follow-up](first-map-qa10i-r6.md) supersedes this snapshot for HUD
creation, EllesmereUI import, rollback, chat profiles and release checks.
Use the [current checklist](../BETA56-READINESS.md) for outstanding work.

- [ ] Use a disposable HUD for actual Edit Mode layout creation, export, selection, reload and rollback. Import a copy through the EllesmereUI preview and verify both the copy and original profile. The tests here intentionally deferred permanent layouts and imports.
- [ ] Verify physical identification and swap, mixed DPI, display disconnect/reconnect, fast restart with automatic span, four displays, performance and perceived HDR/SDR colors. A portrait workspace at 100% scaling was covered.
- [ ] Check two simultaneous Prat panes, Chattynator profiles, actual drag gestures across the seam, the OpenMap title and quest resizing, and a real Guild tab. Test other supported providers and characters separately.
- [ ] Complete the [attended checks](../BETA56-READINESS.md#attend-these-checks-before-sign-off), including combat, controller, merchant, bank, item interactions, roster changes, physical recovery and accessibility.
- [ ] Complete the [distribution checks](../BETA56-READINESS.md#check-each-distribution-path-you-intend-to-ship) and [final artifact gates](../BETA56-READINESS.md#final-artifact-gates). Public manifests still target Companion Beta 9. The private Beta 10 label is reused. Assign fresh versions and repeat the gates on the exact final packages before any promotion.

### Evidence basis

The shared WoW knowledge status, Forever 1.60.1.71619 EllesmereUI bridge query and historical Offhand bags and maps note informed the checks. A build-specific search for `SetChatWindowName` returned no declaration. The native test used empty chat slots and observed live callbacks. Installed provider source and observed client behavior take precedence. These runs establish the scenarios above and do not establish protected input safety in combat.
