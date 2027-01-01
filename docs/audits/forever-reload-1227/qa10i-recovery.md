# Forever QA10i recovery and workspace restart

31 December 2026 · Windows · Forever 1.60.1.71619 · Beta 56 onboarding

Private addon `a0babeec`, [package identities](../../BETA56-READINESS.md#local-package-identities).
The private Companion 2.1.9-beta.10 executable was unchanged across the three
builds. Keyboard, Modern, right Mainhand, left workspace, two 2560 × 1440
displays, Align Gamepad Aim off. The third portrait display was excluded.

## What changed for users

- On QA10g, Escape opened the game menu behind the keyboard recovery
  confirmation. Commit `42492260` registers the existing keyboard popup with
  Blizzard's Escape handling. The Gamepad path stays separate.
- On QA10h, the first recovered window at (3687.75, 651.75) almost perfectly
  covered a visible movable window at (3688, 652). Both measured 304.5 × 136.5.
  The visible window had no saved Mainhand position. Commit `a0babeec` also
  reserves space for visible named movable UIParent children on Mainhand
  during explicit recovery. Offhand leaves those windows in place and
  creates no placement record for them.

## Live recovery checks

A temporary observer created two offscreen test windows and two visible
controls. The keyboard Escape key dismissed the preview without opening
the menu. Escape and the dialog's Cancel action left both missing windows
outside the span. The observer exercised the confirmation buttons using
their UI callbacks. After confirmation at 00:30:01, the two windows sat
at (3687.75, 804.25) and (3687.75, 499.75), each 15.75 pixels clear of
the stationary center window. The second visible control stayed at
(2980, 125). The next preview found zero missing windows.

The regression suites exercise keyboard dismissal and occupancy, including
a scaled window. This live test used controlled positions on a real span.
A physical display disconnect and recovery on a crowded desktop remain open.

## Workspace measurements

[QA10i samples](qa10i-workspace.csv) contain 97 selected observations from
267 samples across 15 UI sessions. Coordinates are left, bottom, width and
height in physical window pixels. Times are local. The CSV omits chat text
and filters intermediate events. Sessions 1–7, 8–13 and 14–15 ran in three
different Forever processes. Each relaunch used Battle.net and a fresh
Companion span at character selection.

| Panel | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| OpenMap 0.8.19.2 | 15.75 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 1328.72 | 43.74 | 627.03 | 1331.97 |
| Baganator 879 | 1963.71 | 687.94 | 572.25 | 735 |
| Character | 118.13 | 651 | 828.19 | 635.25 |
| Western Prat pane | 537.60 | 748.80 | 465.94 | 157.50 |
| Eastern Prat pane | 1356.80 | 748.80 | 465.94 | 157.50 |

1. Sessions 2–4 passed the Blizzard combined backpack handoff to Baganator
   with Syndicator 296. B respected keep-open. Explicit close survived
   reload. B reopened the original rectangle and keep-open was reset.
2. Session 4 established the table above at 00:31:28. Session 5 matched
   after reload. Session 6 interrupted restoration with the map, bags and
   Character still closed. All six rectangles matched in session 7, then
   again in session 8 at 00:34:04 and 00:34:13 before panel input. Character
   appeared above the map. Finder and Collections remained closed.
3. C closed Character. The eastern tab docked, lost its saved detached
   position on reload and then closed. Sessions 9 and 10 preserved the
   western pane. The preceding QA10g run also checked the two native
   Blizzard panes before enabling Prat 3.9.117. The observer used empty
   test tabs, native chat functions and controlled drag endpoints.
4. Sessions 11–15 returned to Chattynator 251. A disposable profile added
   a second pane. The primary (1963.71, 40.69, 579.23, 581.91) and secondary
   (3084.38, 479.06, 448.88, 225.75) matched across the Offhand profile
   copy, reload, return and second full restart. The copied Offhand profile
   isolated its workspace tables and bag preference. Session 15 confirmed
   the original single pane and original motion preference.
5. The English guide appeared on Mainhand. Escape closed it. Reduce Motion
   was switched through the setup API and persisted after relaunch. This
   covers the saved preference and guide display. Non-English client
   rendering, visual timing, high contrast and physical cross-screen
   drags still require attended checks.

## Separate native chat control

The [native chat samples](qa10i-native.csv) restart the session counter.
This second QA10i run disabled both Prat and Chattynator and used the
same right Mainhand. All six rectangles in the table matched at 00:49:27,
after reload at 00:49:36 and after a full restart at 00:51:21 and 00:51:31.
The two tab anchors stayed at (537.60, 910.24) and (1356.80, 910.24).
Their widths changed by +0.06 and −0.50 pixel after reload and held there
on restart. Both empty test tabs were then closed.

Escape dismissed a fresh recovery preview. Companion restored the game
window to 2544 × 716 and then spanned it again. All four test windows
returned to their pre-transition coordinates. The preview again listed
only the two missing windows. Recovery at 00:52:32 reproduced the exact
positions above. The next scan was empty. This second run added 69 samples
in three sessions with no monitored errors. The CSV coverage field is the
measurement loaded at UI startup. The width and height fields reflect the
live game window, including the single-window sample at 00:52:06.

## Window coverage warning and cleanup

The earlier [QA10g warning](qa10g-map-scale.md) did not recur. All 508 samples
in the watched runs (179 on QA10g, 62 on QA10h, 267 on QA10i) reported a
loaded 5120 × 1440 measurement. The observer recorded zero current-session
BugGrabber errors, blocked or forbidden actions, resilience issues or
monitored Baganator and Chattynator bridge errors.

A passive file watcher recorded 84 rename notifications for the coverage
file and no watcher errors. A replacement at 00:30:32.079 occurred in
the same second as the QA10i bag handoff. Forever left that UI at 00:30:33
and the next session loaded the measurement. Notifications do not expose
file reads or prove why the original warning occurred. No writer change was made.

Removed the observer and verified 413 backed-up files, including layouts,
profiles, selections and generated files. All 302 installed static files
match QA10i. Restored the original Store Companion and checked the portable
and Store preferences. Forever is closed. Combat, controller, service
windows and publication are outside this run.

The installed and packaged compatibility check passed both current live
scopes, 315 Lua suites and 145 installed provider source comparisons. The
112 Python tests passed, including 18 checker tests also run independently.
The addon locale suite validated 11 dictionaries. The Windows Companion
test passed language selection, embedded catalogs and scaled dashboards
and prompts. These automated tests complement the English guide check.
