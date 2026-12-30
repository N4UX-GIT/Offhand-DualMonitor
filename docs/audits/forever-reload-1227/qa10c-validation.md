# Forever QA10c · 30 December 2026

**Installed candidate** `Offhand-v2.1.5-beta.56-forever-qa10c.zip` on Forever 1.60.1.71619. Companion 2.1.9-beta.10. SHA-256 `5b63085ae4be08bde703c8dc41b5cf3ba958e2fd382929c3e6ff68aaa68b6332`.

Two adjacent 2560 × 1440 displays, keyboard Modern, 5120 × 1440 standard span. QA10a also ran with Align Gamepad Aim adding a hidden 2560-pixel region and a 7680 × 1440 client. The physical controller was not exercised. The final QA10c comparisons used the standard span.

[Workspace observations](qa10c-workspace.csv) include selected diagnostic sessions on QA10a and QA10b and all 252 observations on QA10c. [Provider observations](qa10c-providers.csv) cover both orientations before and after the opening fixes. Rectangles are left, bottom, width and height in physical client pixels. Times are local. Session numbers count UI loads. No screenshots, chat contents or profile identifiers are included.

## OpenMap and Character

With the ordinary left Mainhand in session 11, OpenMap 0.8.19.2 was on the right workspace while still occupying Blizzard's left panel slot. Offhand had already taken its map hold. The first Character open displaced the map. Session 6 reproduced the closure with the padded left layout and an assigned Character frame. The failure also occurred without an assignment. Releasing the hold alone exposed the free map on Mainhand, outside the normal workspace preservation check.

QA10b separated the slot release from saving a docked map. Before taking a new hold for an independent, persistent workspace, Offhand releases the native slot while the provider can safely handle its own hide and show. It checks the layout, map owner and API again after those callbacks. Only a verified workspace placement commits the open state and Escape behavior. An existing lease, custom external holder or an unsafe transition does not trigger forced eviction. See [the dock path](../../../Core/WorkspaceZones.lua) and [map ownership](../../../Core/CanvasMapPresentation.lua).

Sessions 16 and 17 kept the map visible on first C with free and assigned Character. QA10c sessions 36 and 37 repeated the check on right and left. Both retained the zone map and quest pane. The zone ID and player map ID were 1421. Session 37 used the temporary workspace placement. Session 36 used the normal Mainhand placement. The QA10c restart also kept Character in front of the restored map.

## First visible provider windows

The normal half-second refresh found newly constructed windows after their first paint. On QA10b the first Books library animation, Manners options and DungeonsForever settings opened at the span center before moving to Mainhand. Manners ledger also opened at the outer edge before moving. A single settled measurement missed the issue.

QA10c hooks the existing Books slash handler, Manners command handler and DungeonsForever public opening functions. It asks the existing default-anchor fitter to watch and fit those windows before the next draw. Books uses the same animation home table captured by its opening tween. The existing default and custom-placement checks still apply. The normal refresh remains available for other entry points.

| Opening on right Mainhand | QA10b observed at the seam | QA10c right | QA10c left |
| --- | ---: | --- | --- |
| Books library | ~279 ms | Clear | Clear |
| Manners options | ~230 ms | Clear | Clear |
| DungeonsForever settings | ~208 ms | Clear | Clear |

These are approximate sampled intervals from the first visible seam change to movement, including the Books fade. Each capture sampled a 5120 × 67 strip at y=305 from the top. The QA10b right capture contained 2,029 samples. The QA10c right and left captures contained 2,037 and 2,042. Median intervals were 8.2–8.3 ms. A central 130-pixel crop of each strip was compared with the pre-open background and checked against the window sequence. On QA10c none of the three windows showed the same seam transition. This check cannot exclude a frame between samples or certify every possible opener.

The intro, library, update panel, options, ledger, dungeon handbook, hint list, filter, settings and orb all settled within Mainhand on both sides. The original Manners prompt has a saved CENTER offset of (1422, −416). The mover and editor stayed at x=4282 and 4589.13 in both orientations. Those custom positions are on the workspace with left Mainhand. The editor was closed without applying a new position.

## Chat, HUD and named plans

On QA10a eight reload captures sampled a 5120 × 145 strip at y=725 from the top, 9,227 samples in total with a median interval of 8.51 ms. We compared the first visible rail and resize corner, changes during restoration and the settled UI. No default-to-saved chat jump was visible. Four assigned runs covered both orientations with aim off and on. With the workspace assignment temporarily removed, the other runs covered left ordinary, left aligned and right aligned twice.

In both right aligned controls the first UI update read x=3156.56 and the next read x=1876.56. The first visible chat rail was already at the corrected position. The custom chat rectangle overlapped the restored quest pane by about 79 pixels horizontally. That pane covered the rail when it came forward. The saved negative center offset can also overlap Player on aligned left Mainhand. Assigned chat occupied a separate workspace cell. These controls do not justify rewriting the custom anchor.

The Modern backup decoded through the native Edit Mode API with 59 systems. A disposable in-memory name and character type round-tripped to the identical export. Activated layout 7, then restored Modern (1) through Offhand. No extra layout was saved and the manual paste flow was not tested. Created separate left and right Companion plans and loaded the saved left plan again. The active profile matched the selected Companion ID on both sides, including after restart. The original Companion configuration was restored.

## Source review

Compared the grouped fingerprints for every flagged module against both the previous and installed releases in the local archive cache. Verified the cached archive content hashes and inspected the source changes. Only the matching 7 reviewed source records and 33 observation records changed. The 40 warnings were source or manifest changes in five families. The update checker still treats future mismatches as pending.

| Family | Archive file IDs | Review and scope |
| --- | --- | --- |
| Baganator 878 to 879 | 10537166 → 10692411 | Junk and sorting changes. The view and persistence fingerprint was unchanged. Repeated the live handoff, key and restart checks. |
| Books on Map Forever 2.5.3 to 3.0.0 | 10653628 → 10691951 | Reviewed the intro and window animation. Replayed intro, Skip, library and update panel live. |
| DungeonsForever 2.3.0 to 2.3.3 plus seven modules | 10673119 → 10705041 | Matched the complete installed 2.3.3 family, including modules with unchanged version labels. Reviewed the map opener, orb, hint list and settings. Tested the common windows live. |
| Manners including five modules | 10612302 → 10693531 | Reviewed 1.17.1 to 1.17.3, including saved offsets and scaled windows. Live checks covered options, ledger, mover and editor. No combat prompts. |
| EllesmereUI, 24 records | 10675455 → 10696506 | Reviewed 10.2.6 to 10.2.7. The literal anchor comparison showed no added or removed matches. The separate 10.2.5 inventory comparison found a removed Wisp and Ruin default. The Forever inventory now covers 22 applicable modules, 741 Lua files, 142 calls and 71 declarations. |

EllesmereUI 10.2.7 used the earlier live evidence and a local source replay in this run. The replay exercised 1,128 span configurations, 11,280 selections and 15,792 Edit Mode cases. There were 280 provider fallbacks. The bridge replay handled all 140 stock Healer Hub pet bar overflows, 30 custom and override checks and 16 recovery cases. No new live EllesmereUI certification or blanket coverage of individual modules is implied. See the [previous provider pass](qa9d-providers.md) and [EllesmereUI 10.2.7 report](qa9j-ellesmere.md).

## QA10c release checks

- The Blizzard combined backpack opened at 02:51:58 in session 39. After enabling Baganator 879 with Syndicator 296, the single view appeared before input at 02:52:08. The keep-open setting survived B. X closed the view. Both bag providers remained closed after reload and B reopened the identical rectangle. The original option was restored.
- Sessions 41 and 42 matched after the ordinary reload. At 02:53:07 a keyboard reload interrupted restoration with the map, backpack and Character closed. Session 44 restored all five rectangles at 02:53:17 and 02:53:27.
- A server disconnect (WOW51900319) occurred after that check. The relaunch recovered the panels. For the controlled test, session 45 exited normally from process 1600 at 02:56:09. Process 49424 launched through Battle.net and spanned at character selection. In session 46 the five rectangles matched before input at 02:57:40 and 02:57:49. Character remained above the map. Finder and Collections stayed closed. Sessions 47 and 48 confirmed explicit closes persisted, including after clearing the temporary Character assignment.
- All 252 QA10c observations recorded zero current-session BugGrabber errors, blocked or forbidden actions and resilience issues. In exploratory QA10b session 21 the temporary observer attempted a timer-driven reload that Forever blocked. Removed that code and repeated the interruption by keyboard. The blocked attempt is excluded from release evidence.
- Closed Forever and removed the temporary observer. All 412 backed-up state, layout, selection and preference files matched, including the original 22 enabled addons. Companion was reopened on the original right Mainhand with aim off. All 299 static files matched QA10c. Temporary game screenshots were moved to the private QA directory.

Real combat, physical controller input, merchant and bank interaction, detached chat tabs, individual module gameplay, other resolutions and character switches remain outside this pass.

## Automated and installed checks

The strict compatibility command matched both live scopes, the installed OpenMap source, the QA10c ZIP and the installed addon with no pending reviews across 145 installed provider sources.

```powershell
python scripts/check-compatibility.py --require-fresh-live --require-unchanged-providers --installed $offhandFolder --package $qa10cZip --candidate-id forever-qa10c
```

All 311 Lua suites, 18 compatibility checker tests, 11 bridge update tests, five bridge audit tests and five EllesmereUI inventory tests passed. The bridge audit initially identified its generated report as stale after the guarded DungeonsForever entry point was added. Regenerated the inventory, reviewed the one changed integration and reran the audit. The six manifests and 290 runtime Lua files passed validation. Ten reviewed OpenMap replays passed for the map change. Replay and source matching provide separate evidence from the live cases above.

The [backpack](../../../tests/compatibility/forever-backpack-release.json) and [restart](../../../tests/compatibility/forever-workspace-restart.json) receipts apply to this exact package. The archived QA10a receipts remain available alongside this report.
