# Forever window recovery and interaction checks

On 30 December 2026 the private build `visual-qa10e-recovery` passed the backpack and workspace restart checks. It fixes one reproduced problem in Recover Missing UI. Windows of equal size could completely cover one another after recovery. Runtime commit `318797ff` follows motion R2. No Companion code changed.

## Recovery

On [motion R2](visual-qa10e-recovery-before.csv), two movable test windows beyond opposite edges of the canvas both landed at (3687.75, 651.75). Each measured 304.50 × 136.50 pixels. Both were reported as moved, and a fresh preview was empty, although only one window could be seen. This happened both in sequence and in a single batch.

Missing-only recovery now uses the existing centered target when it is free. It measures visible windows with saved Mainhand positions, reserves newly recovered rectangles and tries adjacent positions within the existing bounds. When those positions are crowded it checks the corners too and selects the least overlap among the candidates. Very large windows and busy screens can still overlap. Preview, ordinary placement and Gather All retain their prior behavior.

[Patched interaction samples](visual-qa10e-recovery-chat.csv) show the following results.

| Check | Observed outcome |
| --- | --- |
| Two windows, one confirmation | Session 8 placed the windows at (3687.75, 651.75) and (3687.75, 499.50). Both were visible with a 15.75 pixel gap. |
| Cancel and separate confirmations | Session 9 left the first window offscreen after Cancel. When the second became missing after preview, Accept moved only the first. The next preview listed only the second. Its recovery preserved the first rectangle and the same gap. |
| Unrelated UI | The visible control stayed at (3072, 84). Both final previews were empty. No assignment or preview was written by Cancel. |
| Detached chat | Session 11 found the deliberately displaced ChatFrame5 at x = −892.50, recovered it to Mainhand at (3557.81, 641.25) and highlighted it. Session 12 restored the same rectangle. The explicitly closed second window stayed closed. |

Local review images in `dist/visual-qa10e-recovery/qa` show the original overlap, the two corrected cases and the chat recovery. The temporary frames and observer were outside the package.

## Dragging and chat

Windows two-point input moved the pointer to its destination before the ordinary tab's drag-start callback ran. This produced start and stop events without travel on the original package. A temporary grip invoked the existing drag callbacks at mouse-down and mouse-up so that the real frames followed the cursor. No production drag script was replaced. This is assisted live travel. The initial placement used empty staged chat slots and the native position-save hooks.

- Prat 3.9.117, sessions 9–11. The west tab moved from (537.60, 748.80) to (1089.60, 580.80) and across to (3103.60, 514.80) on Mainhand. It survived reload and returned to (727.60, 910.80) on the workspace.
- The Character window used the installed title grip. Its left coordinate went from 118.13 to 902.13, then 3382.13 on Mainhand and 756.13 on return. The saved side and workspace-open flag followed both crossings. After reload with the grip removed it was still at (756.13, 316.00), size 828.19 × 635.25.
- With Prat unloaded in sessions 13–15, the native chat tab moved back to the workspace at (533.81, 783.25), survived reload and stayed closed after explicit close and another reload. Chattynator was unloaded throughout these interaction tests.
- In both chat modes the dock background followed General and Combat Log. Escape opened and closed the Game Menu with a minimized west tab still minimized. Neither detached window was registered to consume Escape.
- The initial chat cache produced slightly narrower tab labels before the first reload (84.25 and 78.25 pixels compared with 85.31 and 78.75). The pane bounds and tab anchors were unchanged. Settled tab widths remained identical across subsequent reloads and the full restart.
- A disposable profile was created, switched back and removed. Dragging swapped draft zones on the compact board and in the on-screen editor. After cancellation and reload, the original map and combined-bag assignments were active. A drag on the map title left the measured map, quest and backpack rectangles unchanged. No physical map travel claim is made.

## Release checks

The [workspace samples](visual-qa10e-recovery.csv) and interaction samples cover the same 17 sessions, with different sampling schedules. All 258 workspace records and 318 interaction records show zero current-session BugGrabber errors, blocked or forbidden actions and resilience issues. No map, inventory or chat content was recorded. The earlier motion R2 run has 224 separate baseline records.

1. B opened Blizzard's combined backpack. After enabling Baganator 879 with Syndicator 296 and reloading, single view appeared before the next bag input. Keep-open, explicit close, reload and reopening all passed. Normal toggling was restored.
2. The OpenMap v0.8.19.2 map, quest pane, Character, backpack and two Prat chat windows matched through normal reload, interrupted restore and full process restart (48660 to 25880). The second reload in session 5 caught restoration pending with all three primary panels still closed. Character stayed above the map, and after C closed it, it stayed closed on reload.
3. Windows, English keyboard UI, Forever 1.60.1.71619, TOC 16001, two 2560 × 1440 displays, right Mainhand. Coordinates use physical pixels from the lower left. Slash commands were local observer commands for sampling, empty chat fixtures, previews and reloads. Recovery was accepted or cancelled using the production popup. The desktop reservation covered staging, restarts and restoration.
4. The installation originally differed in ExpandedMap, locales, manifests, workspace and onboarding sources. The installed provider check reported 145 sources and none requiring review. The offline knowledge plan indicated partial or missing reviews for EllesmereUI, Spoken, Lore Forever and Questie. Those integrations were unchanged.
5. All 306 staged files matched before launch. Only generated Companion state was allowed to change. The fresh-live checker passed against the installed copy and exact ZIP. Both active receipts now reference this run. The previous receipts remain archived alongside this report.
6. All 315 Lua suites and 112 Python tests passed, including a separate run of all 18 checker tests. The bridge audit and reviewed OpenMap replays passed. The new recovery regression failed before the fix. Tests also exercise scaled windows, retired and forbidden roots, oversized panels and preview isolation.

The observer was removed, 713 original files verified by hash, the screenshot inventory restored, the Store Companion restarted and the shared reservation released. No publication.

## Remaining manual coverage

A hand-operated native drag including its threshold, a real Guild tab, physical controller input, combat, merchant and bank interactions, item actions, real raid changes, quest-pane resizing, character switching and other display and provider combinations remain outside this run.

## Package hashes

```text
F8A750A03664D0FF78F9F0B02D7B9024511CF2C9BAE38D6B400CB74A182722A9  Offhand-v2.1.5-beta.56-visual-qa10e-recovery.zip
F73E945973A715158C8018942F73AEB8DC9D9A23A684C0E0592156C676697A1E  Offhand.exe
9C1C0E8A765CDB7814922EF995B4ACA2493F38747697CBB1FEB6F6B71F372C66  Offhand-Companion-v2.1.9-beta.10-visual-qa10e-recovery.zip
301242FE8C838B8B7221A562989FA5B274D78A84DFDD65273418ED2C0ACA8C3E  Offhand-Complete-v2.1.5-beta.56-visual-qa10e-recovery.zip
```
