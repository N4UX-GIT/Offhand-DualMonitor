# Beta 56 fresh setup, upgrade and Forever release pass

30 December 2026 · Private QA only · Forever 1.60.1.71619 · Windows

Use the [readiness checklist](../../BETA56-READINESS.md) for remaining work.
Runtime `c6af1850` is packaged as `visual-qa10e-upgrade`. The paired Windows
portable Companion is the unchanged 2.1.9-beta.10. The [workspace trace](visual-qa10e-upgrade.csv)
and [chat trace](visual-qa10e-upgrade-chat.csv) cover the final package.
The archived [backpack](forever-backpack-release-visual-qa10e-recovery.json)
and [workspace](forever-workspace-restart-visual-qa10e-recovery.json) records
apply to the previous ZIP.

## Setup, migration and the fix

The first clean run and initial upgrade used the [previous candidate](visual-qa10e-recovery.md)
with the same EXE. The machine had two 2560 by 1440 landscapes and a 1440 by
2560 portrait. The setup runs used one level 26 druid, enUS, keyboard and mouse
input, default Blizzard UI and Offhand with other third-party add-ons disabled.
The isolated runs backed up the installation, display settings, Companion
settings, account and character data. No Blizzard HUD was created or replaced.

- **Clean Companion route, previous ZIP.** Started with empty account and character
  settings in a 1920 by 1080 window. The backup notice opened first. Opened
  Export Backup, acknowledged the notice, replayed the illustration, paused and
  resumed with `/offhand guide`. Checked manual and FancyZones instructions,
  Windowed detection, clarity pattern and the locked placement button. Returned
  to Use Companion. Invoked Identify Displays. Label accuracy was not captured.
  Swap was unavailable with three physical displays. Selected Display 2 as
  left Mainhand through the selector. Cancel kept the original window. A timed
  test expired to the original size. Span WoW Now produced 5120 by 1440.
  Reload UI resumed placement. Confirmed the layout, replayed the HUD example,
  used Finish Without HUD Layout and opened the map on the right. The quest
  pane collapsed and reopened. Restore Window returned to 1920 by 1080.
  A separate 4000 by 2560 portrait-pair trial was undone during the countdown.
- **Motion, previous ZIP.** Used `/offhand` to enable Reduce Motion under
  Appearance. Swapped the sample and walked through all four static practice
  steps. Diagnostics showed no issues. Recover Missing UI had no eligible
  panels on the clean profile. `/reload` retained the preference, Companion
  method, completion and HUD deferral. This was a clean-profile check. The
  displaced-window cases are in the earlier report.
- **Real Beta 55 baseline.** Installed the [released add-on ZIP](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/v2.1.5-beta.55/Offhand-v2.1.5-beta.55.zip)
  with SHA-256 `892a7f7964271e189647800c1b24a1d94f26ab66edb682ddb5cf72c449ae2edf`.
  Verified 297 entries against `97b26185`. Completed setup through the old
  five-step flow, left the HUD deferred, kept Default and created Carry55.
  Chose Blizzard Slate, cyan trim, midnight navy and Keep Map Open for Carry55.
  Saved the map and exited normally. Preserved both SavedVariables files and
  the two generated Companion files byte for byte for both upgrades. Held the
  Windows executable constant to isolate add-on migration.
- **Failure on the previous ZIP.** A display refresh offered character setup
  while the delayed upgrade notice was opening. The HUD choice covered What's
  New. Dismissing it exposed the second dialog. The second map key kept the
  map open. Loading Default and then Carry55 restored the correct distinct colors.
- **Fix and live repeat.** A new regression in `tests/whats-new.lua` first failed
  on the stacked prompts. It covers display refresh both before and during the
  automatic notice. The dispatcher now hides an early HUD offer without
  declining it. Character setup waits through release notes or scale review.
  Closing the notice re-evaluates the current layout. With the same Beta 55
  snapshot the patched ZIP showed What's New alone. Close displayed only
  Carry55's HUD choice. Later cleared it. Neither repeated on reload.
  Recursive comparison found no changed profile settings or workspace
  positions. Changes outside the profiles were the seen version, persistence
  revision, original layout capture and the character's explicit Later choice.
- **Older scale state, patched ZIP.** The original Beta 55 profile did not
  qualify. In a disposable copy with 0.70 and automatic sizing, used
  `/run Offhand.db.reviewBeta54Scale=nil;ReloadUI()` to exercise an older
  missing flag. The review appeared alone. Preview counted down and returned
  to 64%. Preview again and Save 70% changed only Carry55's explicit scale flag.
  The new geometry prompted for HUD setup. After Later and reload the choice
  persisted and Default remained automatic. This was a constructed legacy
  state. Beta 54 itself was not installed.
- **Clean manual route, patched ZIP.** Cleared both saved databases, backups
  and generated add-on state. Kept Companion closed. The backup screen appeared
  alone. Chose Other setup methods, Configure Manually and Ultrawide in a
  2544 by 716 game canvas. Marked the window positioned, reloaded, checked
  Show WoW regions, used Back at confirmation, then saved the window.
  Stepped through calibration with Offhand left, equal split and 70% scale.
  Verified the seam and HUD replay. Finished with the HUD deferred. The map
  opened in the left half. Reload restored it and offered the expected HUD
  choice on the right. Saved settings confirmed MANUAL, completion, a 0.5 split
  and explicit 70% scale. The wide window simulated a single ultrawide.

## Exact-package release pass

The normal test profile was restored before staging a separate provider run.
The local knowledge plan covered 152 relationships and 11 scenarios. The
installed comparison reported 145 provider sources and zero requiring review.
The profile used right Mainhand, Modern keyboard UI, two 2560 by 1440 panels
and OpenMap 0.8.19.2. A temporary observer recorded rectangles, open flags,
provider versions, errors and ordering. Its two empty detached tabs carried
no messages. No combat, merchant, bank or controller event was exercised.

| Sessions | Observations from the final ZIP |
| --- | --- |
| 1 to 3 | Placed two test chats with Prat 3.9.117. B opened Blizzard combined bags. Enabled Baganator 879 with Syndicator 296 while the bag was open. Single view restored before input. Keep-open preserved the same rectangle after B. Clicked the close button. Both bags stayed closed across reload. B restored the same rectangle. Returned to ordinary toggle behavior. |
| 3 to 7 | The placement preview and C opened Character above OpenMap. Map, quest list, bag, Character and both chat rectangles matched through reload. Session 5 was too late for the interruption. Session 6 recorded Ctrl+Shift+F8 at 20:12:00 while restore was pending and the three panels were still hidden. All six matched in session 7. |
| 7 to 9 | Exited process 43168 and relaunched as 46820. With confirmation enabled the automatic attempt paused as documented. Chose Don't ask again, confirmed the manual span at character selection and logged in. All six rectangles and panel order matched before input. Finder and Collections stayed closed. C closed Character and reload preserved the closure. |
| 10 | Restarted again as 24204. With confirmation disabled and a 15-second delay, Companion spanned automatically to 5120 by 1440. Five remaining panes matched and Character stayed closed. Collapsing the quest log reduced map width from 1945.70 to 1355.07 pixels. Reopening gave 1945.33 pixels and a roughly 15-pixel height adjustment. The bag stayed fixed. After reload the original rectangle returned. |
| 10 and 11 | Used the native close handler on the empty east test pane. Its open flag and saved assignment cleared. West stayed at (537.60, 748.80) before and after reload. |
| 12 and 13 | Restored Chattynator 251 with Prat disabled. Chat appeared below the bag. Its command field accepted the reload command. Map and bag restored without provider errors. This check did not exercise dragging Chattynator windows. |

The observer used `/ohregqa` for enable, keep, kept, unkeep, plan, reload,
interrupt and questCollapsed, and `/ohchatqa` for place and closeeast. Restored
the character's original chat provider selection with the character-specific
add-on API and reloaded. Both traces contain 13 sessions with 189 workspace
and 125 interaction samples. Every recorded error, blocked action, resilience
issue and bridge error count was zero. The client was stationary and out of
combat. No inference about taint in combat follows from these observations.

## Companion and local site

The portable app retained display selection across launches. With the game
closed, changed language to German and restarted. Opened Help and replayed
all 13 tutorial steps including Back and keyboard advancement. Minimize to Tray
hid the dashboard. A second launch showed a German duplicate-instance warning
and closed on acknowledgement, leaving the first process. The computer-use
tool could not target the notification area. The private process was stopped
after the game closed. Tray-icon restore remains open.

The local Chromium suite covered ten menus, 50 viewport checks and 12 setup
examples. Nine new emulated touch tours exercised swapping, navigation, replay,
width and mobile menu state at 360 by 740, 844 by 390 and 768 by 1024. All
three manual-placement links reached their intended anchor. A real phone,
release destinations and public package installation remain separate checks.

## Verification and restoration

The earlier knowledge note on Forever onboarding describes a much older client.
The target evidence here is the installed 71619 build and observed client behavior.
The shared plan identified incomplete reviews for EllesmereUI, Spoken, Lore
Forever and Questie. The plan alone cannot verify an integration.

The full compatibility suite passed. The installed check then passed for both
active scopes with `--require-fresh-live`, the real Forever installation,
`--candidate-id visual-qa10e-upgrade` and the exact add-on ZIP. All 306 staged
entries matched before launch. The observer was removed. Both backups verified
all 713 original files by hash after restore. The four QA screenshots were
removed, the original 1,698-file inventory verified, the Store dashboard
restarted and the shared reservation released. No public action was taken.
