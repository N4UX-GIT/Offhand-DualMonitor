# First Map R6 follow-up and Companion Beta 11

31 December 2026 · Private QA only · Forever 1.60.1.71619 on Windows

## Tested files

R6 at `52fd8ee7` passed the installed ZIP comparison, both existing live checks, the 305-file repository comparison and the paired archive checks before any code changes. The pre-test install was the distinct QA10i baseline. R6 remains intact. See the [original report](first-map-qa10i-r6.md), [backpack receipt](first-map-qa10i-r6-b11/forever-backpack-release-r6.json) and [restart receipt](first-map-qa10i-r6-b11/forever-workspace-restart-r6.json).

The final follow-up is `dist/paired-first-map-qa10i-r6-b11`, built from `5344bfb7`. Compared all 305 entries to R6. Only README, CHANGELOG and six private candidate labels differ. All runtime Lua, XML and media are identical. Compared the final installed folder to this ZIP before testing it. The Store package is separate. See the [submission draft](../../Companion/Store/STORE-SUBMISSION-2.1.9-BETA11.md).

## Three different input checks

1. Original R6 and private Companion Beta 10. Tested OpenMap and Character title drags, an empty Prat tab and an unlocked native tab. On native chat, a click and a two-pixel nudge produced mouse down and up. Longer moves produced drag start and stop, including a release across the seam. The first drag event already reported the destination coordinates, so no subsequent held movement followed. No displacement was demonstrated on the ordinary title bars. See [tab events](first-map-qa10i-r6-b11/pointer-chat.csv) and [panels](first-map-qa10i-r6-b11/pointer-run.csv).
2. R6 with the superseded first Beta 11 compilation, EXE prefix `29fa55a4`. A temporary test grip invoked the test tab's own drag handlers on mouse down and up. Empty Prat 3.9.117 and native panes moved in both directions across the seam. Prat returned from x 2777.60 to 797.60. Native returned from x 2697.60 to 1047.60. Both retained their returned coordinates after reload and the other native pane stayed closed. See [grip events](first-map-qa10i-r6-b11/grip-chat.csv) and [panels](first-map-qa10i-r6-b11/grip-run.csv). The grip bypasses the physical threshold. None of the temporary controls ship.
3. The final build uses normal keyboard input and native drag-stop callbacks for the two test tabs. Physical window dragging, real Guild chat, Chattynator hand dragging and docking remain open. No runtime drag policy was changed to accommodate synthetic input.

## Final installed pass

Right Mainhand, left workspace, 5120 × 1440 across two of three connected screens. Keyboard and mouse mode, Align Gamepad Aim off. OpenMap v0.8.19.2, Baganator 879, Syndicator 296 and Prat 3.9.117. Chattynator was disabled for this pass. [Panel samples](first-map-qa10i-r6-b11/release-run.csv) and [chat samples](first-map-qa10i-r6-b11/release-chat.csv) use local times and physical rectangles measured from bottom left. Session numbers restart for each test group.

- In session 1 a guarded enable request correctly did nothing with native bags closed. B opened the combined backpack. After enabling Baganator at 04:56:02 it reopened in single view without further input. B retained it with keep-open set. The close button hid it and session 3 still showed it closed. B brought back the same rectangle. Restored normal toggling.
- Session 3 recorded all six rectangles on exit. Session 4 restored them. Earlier timing attempts produced normal reloads or arrived too late. Only session 9 at 04:59:26 recorded the guarded interruption with restoration pending and map, bag and Character still closed. Session 10 matched the reference at 04:59:36 and exit.
- Exited the game completely. Companion followed the new process and auto-spanned. Restored the original window to verify character selection, then manually spanned and entered the same character. All six matched at 05:01:24 and 05:01:35 before further panel input. Explicitly closed Character and the eastern pane. At 05:02:00 in session 12 both were closed and the western pane remained.
- Compared all four coordinates per rectangle with a tolerance below 0.05 physical pixels. 167 panel and 106 chat samples reported zero Lua errors, blocked or forbidden actions, resilience issues and sampled bridge errors. This is out-of-combat evidence.

The shared WoW knowledge status and Forever drag query supplied context, without establishing how the input device delivered held movement. The live build, current provider source and observed events determined the result. No finding about combat safety follows from these checks.

## Accessibility and distribution

- The first Beta 11 compilation on R6 showed the duplicate-launch warning with one remaining process. The timed tryout restored the original window automatically. Tab and Space activated Restore Window, Enter advanced the optional tutorial and Escape returned to Setup. The final build corrected the embedded manifest version and wording in the dashboard, tutorial, translated Help and release notes. Opened the final Help, read the map and HUD alternatives, opened What's New and dismissed it with Got it. Confirmed the matching Forever process and actual restore and re-span on both launches.
- All 32 Windows script groups passed on the corrected source, including the executable-based recovery fixture, graphics variants, placement rollback, 11 languages, scaled layout through 200%, update timing and simulated Store results. The test samples the full three-second update pulse when the local preference permits motion. A static cue, hiding, showing and clearing are covered by fixtures. No system settings were changed. The App Certification Kit, signed upgrade, real Store update availability and the visible notification area need separate checks.
- Website checks covered 10 pages and 595 local references, 50 navigation sizes, 12 keyboard examples, 9 emulated touch examples and 3 manual links. The three setup pages retain readable instructions with scripts disabled and a static tour under forced colors with 200% text at 320 pixels. Switching to reduced motion disables the loop. Focus returns to Next when Back becomes disabled. Pause and resume are present only on the moving scene. The separate [planning example](../preview-first-map.html) passed comparison, layout swap, keyboard and reduced-motion checks at five sizes.
- The final ZIP and actual Forever installation passed the fresh-live comparison for both scopes, with OpenMap matched. 315 Lua suites and 112 Python tests passed, including 18 checker tests. The original QA10i installation was restored, every protected file matched (715 of 715), both QA processes were closed and the reservation was released. No package was installed through the Store or submitted. The Windows host has no installed WSL environment. Linux desktop and POSIX CI are still open if in scope.

## Private distribution hashes

| Artifact | SHA-256 |
| --- | --- |
| Beta 56 add-on ZIP | `c61fc74ad305684b6b8bcb1130761819da2d79a06346eb9a25e2d139339dbfc9` |
| Beta 11 portable ZIP | `1283eddf1b85b77fc070eaad518f72e17826fe361d4a78bcabd71204c2ee5b24` |
| Complete ZIP | `d956686a5c66fbc1dd649567f4a8d24a7acb40d95f1168d638d4c821fa635576` |
| EXE in both Windows packages | `0603d9d58b0e31a698e47c1b85f450a025824c6c038fd087039ff793df5f28aa` |
| Unsigned MSIX | `db2256ecac914af60300a5fc3dba5c9d299975e3533c1e45bb1d119cf412d450` |

See the [remaining checklist](../BETA56-READINESS.md). Approval and release are separate.
