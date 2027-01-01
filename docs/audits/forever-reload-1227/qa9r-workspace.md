# QA9r backpack and workspace restart

29 December 2026 · Forever 1.60.1.71619 · Windows · Companion 2.1.9-beta.10 · Offhand 2.1.5-beta.56 forever-qa9r

The [167 observations](qa9r-workspace.csv) cover the three backpack cases, ordinary and interrupted reloads, a full restart and explicit closes. The [HUD matrix](qa9r-gamepad.md) used the same archive with different addon selections.

The ZIP SHA-256 was `c379710bad642868f58ab7b1db5daf81c1ef1152afbfd87c2d2af225a3d80ce9`. The Companion SHA-256 was `e8fd89a01d7a80cd61e310678ae791556b757ab368610c088d071f8894c9f415`.

## Conditions

The keyboard test used the normal 22 addons with a temporary observer. Only Baganator was disabled during the handoff setup. Blizzard Modern was active, with Align Gamepad Aim enabled. Right Mainhand occupied client x 2560–5120 and the workspace occupied x 0–2560. The remaining 2560 px were padding. The observer recorded rectangles in physical pixels from the bottom left, with left, bottom, width and height in that order. It sampled the primary Chattynator window via its hyperlink handler. It stored no chat content.

## Backpack

- At 18:48:55 B opened the combined Blizzard bag at (1963.71, 857.25), measuring 564.37 × 565.69. Baganator 879 was then enabled with Syndicator 296 and the UI reloaded. Its single view appeared on the workspace before any further bag input at 18:49:11.
- Keep-open was enabled at 18:49:25. Pressing B, bound to TOGGLEBACKPACK, kept the same window open at 18:49:32. The observer activated its close button and verified closure at 18:49:37.
- At 18:49:54 all bag roots remained closed after reload. A second check at 18:50:01 confirmed closure before B reopened the original rectangle at 18:50:04. Keep-open returned to off at 18:50:09.

## Workspace

The observer placed the previously unassigned Character pane using the workspace planner. The first measurement below was at 18:50:30. All five rectangles matched to the displayed precision after ordinary reloads in sessions 7 and 8, the interrupted restore in session 10 and the new process in session 11.

| Panel | Left | Bottom | Width | Height |
|---|---:|---:|---:|---:|
| OpenMap v0.8.19.2 | 15.75 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 1328.72 | 43.74 | 627.03 | 1331.97 |
| Character | 118.12 | 651.00 | 828.19 | 635.25 |
| Baganator single view | 1963.71 | 687.94 | 572.25 | 735.00 |
| Chattynator 251 | 1963.71 | 65.63 | 579.23 | 581.91 |

The second bound reload began at 18:51:11 while the map was still closed and restoration pending. The five rectangles matched at 18:51:21 and 18:51:27. Group Finder and Collections stayed closed.

Companion restored the single window before process 21472 exited. Battle.net launched process 38628. The same span was applied at character selection. The five panels recovered without panel input at 18:55:57 and 18:56:01. After two further reloads the map, Character and bags were closed explicitly. All stayed closed at 18:56:50. The temporary position was removed at 18:56:55. A final reload confirmed closure at 18:57:07.

### OpenMap observations

During the first process the provider's saved point could resolve to (5142.75, 24.70) in padding before the workspace applied its own position. This was a transient measurement. The settled rectangle was fully on the workspace. At single-window exit the provider window and size fields were false and scale was 1. The observer saw the same values at loading dismissal after relaunch. Offhand's snapshot recovery restored 1024 × 729 and scale 1.45 with a new workspace-relative x of 11.97 instead of 2706.58. The provider's original absolute coordinate did change. This run did not isolate the cause of clearing those fields.

The fresh launch had the correct map rectangle by the first sampled UI update. On both subsequent reloads the map was closed on the first update, at (22.75, 24.70) on the second and docked at (15.75, 38.04) on the third. These event samples cannot establish which frames were presented to the player.

## Scope and cleanup

All 167 samples had zero recorded current-session errors, blocked or forbidden actions and resilience issues. Testing excluded merchant and bank sessions, combat, physical controller input, item interactions, detached secondary chat tabs and manual drag travel. The HUD and workspace runs had distinct observers.

Forever was closed, test observers removed and 22 selections restored. All 104 backed-up files in this pass and all 94 from the HUD pass matched their respective originals. Companion preferences and QuestTrackerHider matched. The installed QA9r files matched all 298 archive files outside the three Companion-generated state files. The existing ForeverState.lua.bak was preserved.
