# QA10a on Forever

30 December 2026 • Windows • Forever 1.60.1.71619 • Moonweaver on Noggaholic • Blizzard Modern • Offhand 2.1.5-beta.56 • Companion 2.1.9-beta.10

**The three backpack cases, interrupted restore and full restart passed.** QA10a also fixed a fresh-login problem where OpenMap covered the restored Character pane. The saved position was correct in both builds. The difference was visible only when checking which window appeared in front.

[227 main observations](qa10a-workspace.csv) · [48 additional Chattynator observations](qa10a-chat.csv) · [Backpack receipt](../../../tests/compatibility/forever-backpack-release.json) · [Restart receipt](../../../tests/compatibility/forever-workspace-restart.json)

## Build and scope

- Private addon candidate `forever-qa10a` from `b50373a4` on `codex/forever-qa10-consolidated`. SHA-256 of the tested ZIP was `3355e25949c635e50aebe6667ec40d854701d0d34bd4d38c17c3788cc924664d`. The running Windows Companion hash was `e8fd89a01d7a80cd61e310678ae791556b757ab368610c088d071f8894c9f415`.
- QA9v already included Grid2. QA10 combined the original HUD backup changes, Dungeon Routes 1.8.0 boss talk (#230), the draft Wrath loot and vertical void work (#231) and selected addon changes from `45adcb39` and `bb2f838d`. Standard display metrics now expose the Companion schema. Initial Forever profile selection leaves panel restoration to world entry. Keyboard chat can compensate for horizontal aim padding without using Gamepad consent. Companion binaries and platform branches remain separate.
- The initial install matched QA9v. The QA10 differences were the expected runtime, locale and private manifest changes. Moving to QA10a changed only Canvas, Init and the private manifest labels. The original 22 selections ran with a temporary observer, except for the character-specific Baganator control. OpenMap was v0.8.19.2, Baganator 879, Syndicator 296 and Chattynator 251. Two 2560 × 1440 displays placed Mainhand on the right. Runs used keyboard mode. No named Companion plan was selected.
- The HUD backup command opened the Modern export with selectable text on Mainhand. The temporary observer invoked the addon handler directly. Escape released focus and a second Escape closed the dialog. No import or native layout switch was performed.

## Why the restart needed a fix

QA10 restored Character on the second sampled update of the second launch, at 01:29:02. The client was reporting Eastern Kingdoms (1415). The delayed OpenMap request waited for Silverpine Forest (1421), then opened over Character. At 01:29:05 and 01:29:12 the Character rectangle was still reported visible. The actual window was covered. It was in front after a normal reload at 01:29:34.

QA10a waits for that pending map request when independent Character or Group Finder restores are due. They rejoin the normal queue with the original profile and panel checks. This leaves map anchors, map zoom, bags, chat and ordinary reload timing alone. The queue also handles manual map opens, late or missing zone events and cancellation. The automated regression delays zone arrival beyond the normal 750 ms timer.

## Backpack and workspace

1. At 01:35:51 B opened Blizzard combined bags on Offhand at (1963.71, 857.25). The observer re-enabled Baganator for Moonweaver and reloaded while the native bag was visible. Baganator opened on Offhand before bag input at 01:36:07. A QA10 control had held the old replacement flag constant while varying the native bag. Only the open native bag restored Baganator.
2. With keep-open enabled at 01:36:14, B kept the same bag visible at 01:36:19. The Close button hid it at 01:36:26. It stayed closed across reload at 01:36:42. B reopened the original rectangle at 01:36:49. Keep-open returned to its original setting at 01:36:56.
3. A temporary Character assignment deliberately overlapped the map. Opening Character immediately after assigning its position closed the already-open map once during setup. Opening the map first with the assignment in place and then Character reproduced the five-panel reference. That manual opening sequence was outside the restart checks.
4. Session 4 at 01:37:37 matched session 5 at 01:37:47. Another reload at 01:38:00 interrupted the pending restore with the map, Character and backpack still closed. All five matched at 01:38:08 and 01:38:20.
5. Companion restored the normal window. After exiting process 26116, Battle.net opened process 6920. Reapplying the same span at character selection left the map and Character closed while the client reported 1415. At 01:40:19 and 01:40:26, before panel input, Silverpine Forest was open and Character was visibly in front. All five settled rectangles matched to the recorded precision. Group Finder and Collections remained closed.
6. C, M and the bag Close button closed the panels. They stayed closed at 01:41:06 after reload and at 01:41:28 after removing the temporary position at 01:41:14 and reloading again. The original map and bags were reopened.

| Panel | Left px | Bottom px | Width px | Height px |
|---|---:|---:|---:|---:|
| Map | 15.75 | 38.04 | 1945.70 | 1385.17 |
| Quest log | 1328.72 | 43.74 | 627.03 | 1331.97 |
| Character | 118.13 | 651.00 | 828.19 | 635.25 |
| Baganator | 1963.71 | 687.94 | 572.25 | 735.00 |
| Chattynator | 1963.71 | 40.69 | 579.23 | 581.91 |

## Chat and display transitions

With the original chat assignment, two reloads at 7680 × 1440 with Align Gamepad Aim on and the return to 5120 × 1440 preserved the exact chat rectangle and saved anchor. The first 5120 pixels were visible. During a span change the old geometry remained in effect until the required reload. Chat moved onto Mainhand and the bag entered the padded area during that interval. Escape closed the map while the keyboard aim notice remained open. Reopening the map and reloading cleared the notice.

A separate launch used an in-memory layout copy with only the primary chat zone assignment removed. The provider's bottom anchor stayed at (−270.73, 16.82). The padded window initially reported x = 3156.56. A temporary right clamp moved chat back to x = 1876.56, y = 22.08. The same position held without padding and the inset returned to zero. On cold login the first sampled UI update was correct. On reload it was the second. This is a possible single-update shift. These samples do not establish whether it was rendered.

## Verification limits and cleanup

All 275 QA10a observations recorded zero current-session BugGrabber errors, blocked or forbidden actions and addon resilience issues. The 311 Lua suites, 18 checker tests, five bridge audit tests and ten OpenMap replays passed. The installed-provider scan still flagged 40 changes against its review baseline. This evidence covers the cases above. It does not validate the entire provider list. Wrath loot, the Dungeon Routes boss toast, named profile changes, mirrored aim compensation and the Group Finder overlap path have automated coverage or code review only. No controller, real loot, combat, bank or merchant interaction was performed.

Forever was closed. The observer and its saved files were removed. All 412 original settings and state files, including selections, layouts, profiles and Companion preferences, matched the backup. All 299 static addon files matched QA10a. Generated Companion state was checked separately. The private addon remains installed.
