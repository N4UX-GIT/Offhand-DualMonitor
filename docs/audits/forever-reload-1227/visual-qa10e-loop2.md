# Beta 56 · fresh setup and workspace verification

30 December 2026 · Forever 1.60.1.71619 · private `visual-qa10e-loop2`
from `6c70b1eb` with Windows Companion 2.1.9-beta.10. Nothing was published.

## Fresh Companion setup

- The original Forever add-on was `forever-qa10e`. The install comparison identified
  intentional differences in the manifests, locales, canvas, workspace and setup UI.
  Saved the installation and settings before staging each exact candidate.
- Used a clean add-on save, no third-party providers on the test character,
  empty portable settings and an authenticated client at 1920 × 1080. Two
  adjacent 2560 × 1440 displays formed the span. The third portrait display
  was left out. The physical two-display Swap shortcut was disabled as expected.
- On the first candidate `aefc9a32`, checked the alternate manual and Companion
  paths, the moving Windowed Mode title bar, Identify, cancellation and timed
  rollback. The guide centered on one side at 5120 × 1440 and moved to the
  other. Clarity and Show WoW regions still straddled the seam. Added failing
  coverage and made both use the guide position for the unconfirmed span.
- Repeated from clean state with the final 305-file ZIP. Opened and closed
  Export Backup, acknowledged, paused, resumed with `/offhand guide`, chose
  Use Companion and confirmed the span on the current game PID. The provisional
  guide centered at (3840, 720). Switched it to (1280, 720) using the header.
  Both clarity outcomes and the unconfirmed regions card stayed on that screen.
  Back to setup preserved its position and Reload UI worked there.
- After reload the actual left Mainhand won, the move control disappeared and
  the guide stayed centered. Confirmed, deferred HUD creation, selected Finish
  Anyway and opened the map from the completion prompt. The map and quest pane
  occupied the right screen. The game occupied the left.
- Help retained setup, recovery, backup and diagnostics without Practice.
  Enabled Reduce motion in Appearance. The save recorded the Companion method,
  setup complete, deferred HUD and reduced motion. Chose Later at the HUD
  reminder. After another reload the reminder stayed dismissed, the map was
  still on the right and the scale example held its final state. Restore Window
  returned to 1920 × 1080 with settings accessible.

The game cannot consume a newly written Companion topology until UI reload.
When the current window matches a reported pair, the guide uses the known
side or a provisional side and permits switching. No guide action commits
geometry. Unknown spans still need confirmation. Physical Identify labels,
mixed DPI, display changes and HUD creation require attended testing.

## Backpack, workspace and chat

The same ZIP was staged again after restoring the original 713 files. A
temporary observer outside the package recorded [workspace](visual-qa10e-loop2.csv)
and [chat](visual-qa10e-loop2-chat.csv) coordinates. Used a stationary character
out of combat, Modern keyboard controls, right Mainhand and left workspace.
Prat 3.9.117 was loaded without Chattynator. Used the native close function
on a disposable pane, not a hand drag or a real Guild tab.

| Sessions | Live observation |
| --- | --- |
| 1–3 | B opened Blizzard combined bags. Enabled Baganator 879 with Syndicator 296 while open. The bag transferred before further input. Keep-open held it at 1963.71, 687.94 with size 572.25 × 735.00. Clicked its close button. It stayed closed across reload. B reopened the same rectangle. Restored the original preference. |
| 3–4 | Opened Character above OpenMap 0.8.19.2. Recorded the map, quest pane, bag, Character and two detached Prat panes. All six rectangles and stacking order matched after reload. |
| 5–6 | A temporary binding interrupted reload at 22:34:38 with restoration pending and map, bag and Character still closed. All six returned before further input at both the 5- and 16-second samples. |
| 7 | Exited PID 26432 and re-spanned PID 37912 at character selection. Both timed samples matched the original six rectangles. Finder and Collections stayed closed. C closed Character. The quest toggle contracted and expanded the map. Its expanded height was temporarily 15 pixels shorter, consistent with the previous provider run. |
| 8–9 | Original map and quest geometry returned on reload. Character remained closed. Closing only the east test pane left west undocked at 537.60, 748.80 with the same size through reload. |
| 10–11 | Restored the original chat provider selection in the isolated character settings. Auto-span waited for readiness on PID 33484, then spanned PID 41448 at 22:42:07 after opt-in. Chattynator 251 loaded without Prat and accepted the reload command. The map, quest pane and bag matched the original positions on both loads. Character remained closed. |

The observer collected geometry and flags only. Each run used the same Companion
binary. Earlier manual placement, Beta 55 upgrade and legacy scale coverage
is recorded in the [previous report](visual-qa10e-upgrade.md). The
[checklist](../../BETA56-READINESS.md) separates remaining physical input,
gameplay, distribution and accessibility checks.

All 160 workspace and 107 chat samples from 11 sessions had zero recorded
errors, blocked actions and resilience issues. Both monitored bridge error
flags stayed clear. This evidence does not cover combat or hardware input.
