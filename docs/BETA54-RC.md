# Beta 54 RC2 on Forever

The addon candidate is `Offhand-v2.1.5-beta.54.zip`, SHA-256 `ed94d9841ff18848fb88bb99d3bb388630036f53ff86230fe0526afd879e265d`. Tests ran on Forever 1.60.1.71542 with the unchanged Windows Companion 2.1.9-beta.9, SHA-256 `71abb17940c44bbee407bb6aa3b58f26e5b53b49272996d9ff936786bdf38329`. This is a local prerelease candidate. The scope below covers the [Forever release pass](COMPATIBILITY.md#forever-release-pass).

## Mainhand recovery

The test character was a level 26 druid in Stormwind, out of combat. The single-monitor baseline was maximized. Of three connected 2560 × 1440 landscape displays, the two in use formed a 5120 × 1440 span with Mainhand on the right. Automatic redirection was enabled. Coordinates below are physical pixels from the lower left of the client. The Mainhand boundary was x=2560.

- On RC2, disabling DPP with its saved layout selected and reloading reproduced the ownership change from the [reported failure](HUD-RECOVERY-97.md). With the refresh pending, through opening and closing Blizzard Edit Mode and selecting Modern, sampled player, primary chat, first action and personal resource frames stayed on Mainhand. The lower-left points were (3202, 300), (2602, 174), (3119, 2) and (3228, 456). The default UI was also checked visually without another HUD provider. The earlier pixel comparison and its limitations remain separate from these transition samples.
- In DefaultUI++ 0.8.7, settled chat, player, resource and first action x positions were 2602, 3236, 3228 and 3543. The spell effects in Move Frames were centered on the gameplay display. The small map showed map 1453, at (32, 627) 491 × 331 on single and (2594, 660) 516 × 348 on the span. With the full map restored, DPP deliberately hides its small map. With map keep-open disabled, cycling M returned the terrain and marker. The full map measured 1814 × 1210. No separate empty placeholder was observed in that sequence.
- RC1 reached 2.957 and 2.733 seconds during DPP spans. On RC2, the long frames measured 0.859 and 0.834 seconds. DPP's first unchanged chat read now waits for its scheduler to finish changing the size. The isolated ordering test went from 187 solver calls to 6. This is a simulation of work performed, separate from the two live timings. RC1 also had two disconnections. Neither recurred in the two RC2 release clients. Their cause is unknown.
- Some initial load samples preceded final placement. A spanned DPP reload still reached about 2.55 seconds. These samples do not rule out a one-frame flash, and they do not measure sustained frame rate. The temporary recorder captured 607 samples across RC1 and RC2, with no recorded Lua errors or detected changes to the five reference layout exports. The first 70 samples were RC1.

## Native and third-party panels

A temporary QA addon submitted placements through Offhand, toggled providers and captured frame bounds. These are real client placements and reopens, with programmatic drops. The Companion span and restore buttons and native keyboard bindings were exercised through the desktop. The run did not exercise manual mouse dragging of every panel.

| Panel | Mainhand x, y | Offhand x, y | Width × height |
| --- | --- | --- | --- |
| Character | 2752, 661 | 120, 709 | 757 × 581 |
| Spellbook | 2752, 378 | 120, 426 | 692 × 864 |
| Talents | 2752, 392 | 120, 440 | 1462 × 850 |
| Group Finder | 2752, 600 | 120, 648 | 550 × 642 |
| Social | 2752, 432 | 120, 480 | 492 × 810 |
| Collections | 2752, 515 | 120, 563 | 844 × 727 |
| Native map | 2579, 730 | 24, 14 | 1242 × 641 on Mainhand, 2521 × 1301 on Offhand |

OpenMap 0.8.19.2 with `widenForLog` disabled measured 1932 × 1361 at (2874, 50) on Mainhand and (314, 50) on Offhand. With widening enabled it measured 2531 × 1340 at (2574, 71) and (14, 71). Collapsing the log gave (329, 71) 1902 × 1340 on Offhand. Positions survived reload including the collapsed state. Re-expanding restored the wide bounds.

### Backpack handoff

At 16:27:15 the combined Blizzard backpack was open at 2030,14 516x416. After enabling Baganator and reloading, Baganator alone was visible at 2022,14 523x574 at 16:27:31 before the first bag key. With keep-open enabled the B key left the bag visible at 2022,14 523x574 at 16:27:33. The Baganator close button dismissed the bag at 16:27:35. It stayed closed through reload at 16:27:49. B reopened it on Offhand at 2037,26 523x574 at 16:27:50.

### Workspace restart

At 16:28:10 the expanded map was at 14,71 2531x1340, Baganator at 2022,26 523x574, detached chat at 1979,36 521x1380, Character at 120,709 757x581, Group Finder at 120,648 550x642 and Collections at 120,563 844x727. All six matched after reload at 16:28:27. C closed Character at 16:28:29. At 16:28:45 after another reload, Character stayed closed and the other five retained those bounds. After Restore Window, maximizing, exiting Forever and launching the same character in a new client, the first manual check after re-spanning at 16:31:58 found five matching windows and Character still closed. C restored Character at 16:31:59 and all six rectangles matched. This included Chattynator 250, Baganator 876 with Syndicator 296 and the expanded OpenMap window. The detached chat was intentionally placed on Offhand. The two clients were processes 26708 and 5392.

## Isolating the resize pause

On 20 December 2026 I used a temporary event observer on Forever 1.60.1.71542 and two 2560 × 1440 displays. Single-monitor HUD checks used the maximized 2560 × 1369 client. I briefly switched to the 2530 × 1353 restored window for resize timing. Durations are individual long frames observed in the client. They cannot measure sustained FPS.

| Condition | Observation |
| --- | --- |
| Beta 54 RC2 after the workspace pass | The second Restore Window took 0.209 s. A later maximize took 3.936–3.984 s across two launches. |
| Observer alone before using Collections | A span, restore and maximize ended at 0.123 s for maximize. |
| Offhand alone with previous placements | After spanning, single-window changes stalled for 3.851, 3.864 and 3.787 s. A second display notification followed the pause. |
| Same configuration with only spanned persistent panel restoration bypassed in the test helper | Span 0.177 s, restore 0.104 s, maximize 0.123 s. Viewport and mouse handling stayed enabled. |
| Same client after reload with normal panel restoration | Collections and Player Spells loaded during span. The later maximize took 4.029 s and emitted `GX_RESTARTED`. |
| Single monitor after reload, without spanning | Opening and closing the spellbook gave 0.143 and 0.131 s on resize. After opening and closing Collections the next maximize reached 4.016 s with a graphics restart. |
| Fresh client, Offhand and other third-party addons disabled except the observer | Resizing took 0.112 and 0.113 s. After Shift+P opened and closed Collections, three resizes produced graphics restarts at 3.879, 3.899 and 3.968 s. |

The last run's `Logs/gx.log` at 16:59:10, 16:59:25 and 16:59:38 recorded `AllocDescriptors Failed`, `RTV view create failed` and `Doing GxRestart. Reason:DeviceRecovery` on the D3D12 backend. The first memory report showed 3,044 MB in use against a 10,259 MB GPU budget. A descriptor allocation failed. The total does not establish VRAM exhaustion. No graphics settings were changed. This isolates a local client recovery path independently of Offhand, DPP and the Companion's span operation. It does not explain the separate community reports of crashes or sustained frame loss.

### Verified ways to avoid the pause on this machine

- Simply loading `Blizzard_Collections` without showing it left the journal hidden, protected, parented to UIParent and registered as a generic left panel. Four single-monitor resizes took 0.130, 0.129, 0.120 and 0.118 seconds. Keep the existing hidden preparation for placement before combat.
- With Collections still in the saved open list, pressing **Restore Window**, reloading the UI while restored, then maximizing produced 0.141, 0.130 and 0.132 second frames over three resizes. The UI reload itself takes time.
- Alternatively, explicitly close Collections with **X** and reload while still spanned. In the test helper, invoking the close button on the visible journal cleared the saved open flag. The journal was hidden after reload. Restore and maximize took 0.124 and 0.135 s. A second span without an intervening reload took 0.156 s, then restore and maximize each took 0.115 s. Neither sequence logged device recovery. Shift+P alone had left the journal marked for reopening in the saved workspace.

The test used the addon's reload function for these UI reloads. This is a workaround on the tested client. Do not force a reload, suppress saved-open restoration, change the graphics API or discard a user's saved panel position.

## Coverage and cleanup

The strict installed and packaged compatibility check passed with fresh live evidence for both required scopes. It matched OpenMap 0.8.19.2 and passed all 298 Lua suites across six manifests. All 79 Python tests passed, including the 18 compatibility checker tests. The bridge audit covered 184 Lua files across 147 integration folders and Shared. The reviewed OpenMap replays passed through 0.8.19.2.

The release checks used the installed 296-file addon archive and compared it with the candidate, allowing Companion-generated state. The [backpack](../tests/compatibility/forever-backpack-release.json) and [restart](../tests/compatibility/forever-workspace-restart.json) records cover those specific interactions. A fresh client exit and launch on the same character also exercised logout persistence. The two-page What's New notice was checked on RC1. RC2 changed the DPP chat ordering, with the same notice.

The separate simulations used 1,128 span configurations, including 128 narrow spans. Provider coverage included nine DPP layouts with stock and saved positions (20,304 cases), 2,256 DaylightUI 3.0.3 role copies and 11,280 EllesmereUI 10.2.2 selections. The EllesmereUI replay handled 140 stock Healer Hub pet bars outside Mainhand. The Modern stacked-display test covered another 84 mock spans. The preset matrix, portrait configurations, alternative Mainhand sides and replacement UIs beyond DPP were not live RC2 tests.

No controller, combat, vendor, bank, Retail bag item use, instance transition, MoveAny, character swap or live Decursive acceptance is implied. [Community review and outstanding checks](COMMUNITY-REVIEW-2026-12-20.md). The FrameXML and taint log timestamps predated the runs, so those files do not prove absence of errors.

The final client exited from a maximized single window. The test addon and its saved variables were removed from the installation. All 135 protected files matched the pre-test backups, including original addon selection, DPP enabled, character settings and layouts. The tested RC2 addon was left installed. The shared desktop reservation was released.
