# First Map R6 live verification

31 December 2026 · Forever 1.60.1.71619 · **Private, hold publication**

The tested runtime is `39f7dc0b` on `codex/first-map-qa10i`. Use `dist/paired-first-map-qa10i-r6`. This pairs add-on 2.1.5-beta.56 with the same private Windows Companion 2.1.9-beta.10 executable used in R4 and R5.

## Workspace profile recovery

The [R5 trace](first-map-qa10i-r5/prat-panels.csv) reproduced a placement leak. Both profiles started without a saved Character position. A placement saved only in the copy appeared in the original after switching back and reloading. Deleting the copy did not clear it. C then opened Character at x=118.13 on the left workspace.

The account had over 12,000 profile entries. The full session backup permits 5,000. With no complete backup, the older per-frame recovery path took an unscoped Character coordinate from the copy. R6 keeps complete, revisioned placement and visibility tables authoritative, including deliberate empty tables. It checks completeness before defaults run. It still recovers missing, partial and unversioned records. The separate character and revision safeguards for Companion recovery remain intact.

The new [regression test](../../tests/forever-cvar-persistence.lua) failed on R5 and passed on R6. It covers oversized profiles, implicit Default selection, absent and damaged session manifests, deliberate removal, existing positions, open flags and legacy recovery.

## Live restart and placement checks

Used two 2560 × 1440 displays, right Mainhand and keyboard controls, with Prat 3.9.117, OpenMap v0.8.19.2, Baganator 879 and Syndicator 296. The [192 panel samples](first-map-qa10i-r6/panels.csv) and [93 chat samples](first-map-qa10i-r6/chat.csv) cover eleven sessions across two WoW processes.

- [x] Enabled Baganator with the native combined bag open. Single view appeared after reload without additional bag input. B retained the window with keep-open enabled. Clicking X and reloading left it closed. B reopened the same rectangle. Restored ordinary toggling.
- [x] Placed two empty Prat panes with Blizzard's drag-stop callback. Created a temporary workspace, applied the left-side placement there only and opened Character over the map. At 03:55:25 a guarded reload interrupted pending restoration while map, Character and bag were closed. All six rectangles matched at 03:55:35 and on exit.
- [x] Exited at 03:55:49. Relaunched from Battle.net and manually spanned at character selection. At 03:57:24 and 03:57:35 the four panels and two detached panes matched before input. Character stayed above the map. Finder and Collections stayed closed.
- [x] Switched to the original, reactivated the copy and opened Character on the left. Switched back, reloaded, deleted the inactive copy and reloaded again. At 03:58:20 and 03:58:35 the original had no saved Character placement. Both reloads used SavedVariables with no full session backup. At 03:58:39 C opened Character on Mainhand at x=2581. The eastern test pane and Character stayed closed after explicit closure and reload. After exit the original still lacked the copied anchor on disk.

| Window | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| OpenMap v0.8.19.2 | 15.75 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 1328.72 | 43.74 | 627.03 | 1331.97 |
| Baganator | 1963.71 | 687.94 | 572.25 | 735.00 |
| Character | 118.13 | 651.00 | 828.19 | 635.25 |
| Western chat | 537.60 | 748.80 | 564.38 | 157.50 |
| Eastern chat | 3507.20 | 864.00 | 465.94 | 157.50 |

## Chattynator 251

- [x] Ran with Prat disabled. The original window had three tabs. Loaded a disposable Chattynator copy with one empty second pane and created a separate Offhand workspace with a left-side Character position. Both panes, OpenMap and the bag kept their positions through the workspace changes and reloads. The [39 samples](first-map-qa10i-r6/chatty.csv) show the original saved window positions and sizes remained unchanged.
- [x] Character opened in the copy at x=118.13 before and after reload. Switched back and deleted the temporary Offhand workspace. Reloaded while both provider panes were present. C opened Character on Mainhand at x=2581. Removed the temporary Chattynator copy and reloaded. The primary pane matched its starting rectangle at (1963.71, 40.69), size 579.23 × 581.91.
- The `isolated` flag checks the Character placement after a workspace change. In `config` the flags indicate matching the staged copy's geometry, hyperlink handler anchored to the primary and existence of the temporary profile. [R5](first-map-qa10i-r5.md) also exercised a full two-window Chattynator restart, Restore Window and re-span. The R6 full restart above used Prat.

## Fresh HUD, import and rollback

- [x] Started with fresh Offhand settings, a 1920 × 1080 window and EllesmereUI 10.2.7 with Unit Frames, Action Bars and Quest Tracker. No optional minimap. Selected the left display in Companion. Before reload the guide guessed right. Its header switch moved it to the left. The guide remained on the left after reload.
- [x] Exported the original provider profile privately. Used **Confirm & set up HUD**, created a separate Mainhand HUD and reloaded. Modern was initially active. Six original custom layouts became seven, with four of five character slots used. The generated copy used the distinct suffix (3). No original layout changed.
- [x] Followed the fit preview and the actual provider import review. Unit Frames was the only eligible section. Named a new copy, imported the selection, finished and reloaded. The distinct copy was active. **Open map on Offhand** placed the stock map and quest pane on the right at x=2574.40, width 2531.20.
- [x] The tracker ended 54.4 pixels beyond the seam on R4. The corrected R5 and R6 placements left 77.6 pixels inside Mainhand with a 7-pixel gap to the adjacent action bar. This held after configuration, import, reload and provider rollback. See the [51 HUD measurements](first-map-qa10i-r6/hud.csv) and [R4 and R5 comparison](first-map-qa10i-r5.md).
- [x] Switched back to the source, reloaded, removed the provider copy and restored the original HUD. Returned to the original window size and removed only the generated third copy in Blizzard Edit Mode. Modern and all six original layouts matched, the source comparison returned to equal and the test profile was absent. Both Blizzard layout files matched byte for byte before restoring backups.

## Evidence and remaining work

Used the shared knowledge project's status and Forever queries for Edit Mode, provider compatibility and recovery. Build-specific declaration gaps remained. Current provider source and observed client behavior determined these results. A temporary observer collected geometry and status only in the attached logs. It invoked guarded workspace, native tab and provider rollback functions. Keyboard shortcuts, setup, import review, window controls, reloads and restarts ran in the real client. Test panes contained no subscriptions and no chat was sent. These checks do not establish physical drag behavior or combat safety.

The four logs contain 375 samples with no observed Lua errors, blocked or forbidden actions, reported resilience issues or sampled bridge errors. Test series have independent session numbers. `source_savedvariables_none` means the client selected SavedVariables without a complete session backup. `stateOriginalFreeAuto` means the original workspace has no saved Character placement or explicit route.

- [x] All 315 Lua suites, 112 Python tests including the 18 checker tests and the 185-file bridge audit passed. The [R5](first-map-qa10i-r5.md) OpenMap replays, Companion and website results apply to those unchanged components.
- [x] Both release scopes passed the installed Forever check with `--require-fresh-live` on the exact R6 ZIP. All 305 add-on files matched. The [R5 backpack](first-map-qa10i-r6/forever-backpack-release-r5.json) and [R5 restart](first-map-qa10i-r6/forever-workspace-restart-r5.json) records remain separate.
- [x] Restored the original QA10i installation and Store Companion. All 715 protected files matched. Removed the seven temporary captures and the private backups, then released the shared desktop.
- [ ] Complete the [attended checklist](../BETA56-READINESS.md#attend-these-checks-before-sign-off), [distribution tests](../BETA56-READINESS.md#check-each-distribution-path-you-intend-to-ship) and [final gates](../BETA56-READINESS.md#final-artifact-gates). The private Companion version is reused. Assign fresh release versions and repeat verification against those packages before publishing.
