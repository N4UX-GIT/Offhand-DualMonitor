# Forever QA9e · backpack and workspace restart

29 December 2026 · Windows · Forever 1.60.1.71619 · Offhand 2.1.5-beta.55 `zones-border-layout-qa9e` · Companion 2.1.9-beta.10

**Both requested checks passed.** This run used the installed QA9e package with SHA-256 `59070f707868212a40ff6d5152ea55b40f10ef7fc73bb4520099d719e0925081`. No new Offhand defect was confirmed and no runtime changes were needed. [All 151 observations](qa9e-live.csv) cover 14 UI sessions. Sessions 1–11 ran in the original process, and sessions 12–14 in a fresh process after a full exit.

## Backpack

The usual 22 selections were active except for the native bag control. A temporary observer was installed separately. The test ran out of combat with left Mainhand and Align Gamepad Aim enabled. In the 7680 × 1440 client, the game occupied x 2560–5120 and the workspace occupied x 5120–7680. Coordinates are physical pixels from the bottom left. The two visible displays were each 2560 × 1440.

| Test | Live observation |
|---|---|
| Native to Baganator | With Baganator unloaded in session 5, B opened the native combined backpack at (7083.71, 857.25), size 564.37 × 565.69. Re-enabling Baganator 879 with Syndicator 296 for the character and reloading opened the single view automatically at (7083.71, 687.94), size 572.25 × 735.00 in session 6. |
| Keep-open | B was bound to TOGGLEBACKPACK. Enabling keep-open and pressing B left the single view visible with unchanged bounds at 15:55:32. |
| Explicit close | The observer invoked the bag's own close button. Both native and both Baganator roots were closed at 15:55:43 and remained closed after reload at 15:56:01. B reopened the same rectangle at 15:56:15. The original keep-open setting was restored at 15:56:24. |

The generic saved flag for the single view was already true at the closed baseline. The dedicated bag record cleared on explicit close. The native handoff temporarily reported a fallback of (1503.14, 448.95) UI units. The original (1500.95, 1078.67) returned on the next reload and held through restart.

## Workspace persistence

Session 7 used the existing workspace planner to give the previously unassigned Character pane a temporary position. The five rectangles below matched at 15:57:26 before reload, at 15:57:37 after normal reload, at 15:58:40 after the interrupted reload and at 16:01:10, 16:01:20 and 16:01:31 after a full client restart. Group Finder and Collections remained closed.

| Window | Left | Bottom | Width | Height |
|---|---:|---:|---:|---:|
| OpenMap 0.8.19.2 | 5136.72 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 6449.68 | 43.74 | 627.03 | 1331.97 |
| Character | 5238.13 | 651.00 | 828.19 | 635.25 |
| Baganator single view | 7083.71 | 687.94 | 572.25 | 735.00 |
| Primary Chattynator 251 window | 7083.71 | 65.63 | 579.23 | 581.91 |

**Interrupted restore.** Forever blocked a timed reload attempted by the temporary observer in session 9. BugGrabber attributed the single blocked action to ZZ_OffhandReleaseQA/Probe.lua line 80. That attempt is excluded from the pass. A bound key started the second reload during session 10 at 15:58:26 with the map still hidden and pending. Saved open intent survived exit. Session 11 restored all five windows without a blocked action or recorded error.

**Restart.** Companion restored the original single window before shutdown. The saved map and Character open flags stayed set. The first process exited, then Battle.net launched a new one. Companion reapplied the same span at character selection. All five panels settled without touching a panel key. After explicitly closing the map, Character and bags, a further reload in session 13 kept them closed. The temporary Character placement was removed. Session 14 matched the original keyboard state on right Mainhand.

**Initial placement.** On reload and restart the first measured OpenMap rectangle began at (5142.75, 24.70). The next measured docked point was (5136.72, 38.04). Size, saved point and scale were preserved. Both points were within the workspace. This sampling does not establish whether the initial adjustment was visible during loading.

Keyboard chat followed the selected workspace on both sides. In Gamepad UI, the approved Chattynator fit cleared the player by 15.75 px in each orientation. The run used the primary chat window. Separate detached tabs, physical controller input, combat, bank and merchant sessions, item interactions, other monitor pairs and other provider versions were outside this pass.

## Validation

The strict compatibility check with --require-fresh-live passed against the installed Forever addon and the tested ZIP. Both active records match, with zero installed differences or pending backpack cases. The combined candidate passed 309 Lua suites, 18 checker tests and 10 reviewed OpenMap replays. Advisory provider update notices remain separate from these two checks. The records apply to the combined QA9e source and package only.

## Cleanup

Forever was closed and the observer removed. The original addon selections, layouts, tracker state, Companion preferences and chat dimensions were verified. The account and character profiles for OpenMap, Baganator, Chattynator and Offhand matched after restoring a subpixel chat size change, apart from Offhand's normal revision counter. All 298 package files checked outside Companion-generated state matched QA9e.

[Backpack record](forever-backpack-release-qa9e.json) · [Workspace record](forever-workspace-restart-qa9e.json)
