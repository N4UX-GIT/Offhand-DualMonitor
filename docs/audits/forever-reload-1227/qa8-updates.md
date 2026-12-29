# Forever QA8f · chat placement and addon updates

Private test on Forever 1.60.1.71619, 29 December 2026. [Design and implementation plan](../../BRIDGE_UPDATES.md) · [Combined changes from QA7d](qa8.patch) · [Client measurements](qa8-chat.csv)

## What changed

* Chattynator checks the handler, frame and owned children before using the approved reversible Gamepad fit on a newer build. Keyboard workspace placement and save operations require reviewed versions. A saved zone now replays on first world entry when live dimensions match the Companion plan. The ordinary panel checks still run. A drag, combat, a changed window or a later transition prevents early placement.
* EllesmereUI checks the relevant module pair and profile state for each operation. Unrecognized releases get a limited path for identifiable visual defaults. Private writes, transfers and linked positions keep separate reviews. A precise custom screen point takes precedence over an otherwise identical wizard default. The chat fix only projects verified independent wizard chat. It uses current geometry, reads the planned HUD scale, anticipates the linked stance bar and asks the provider to synchronize the primary backdrop. A short startup check stops after two updates. Existing provider notifications can recover the same owned projection after a settings replay.
* The compatibility command now compares provider sources by affected feature. The scan does not execute vendor code. A changed file is a reason to inspect and retest. It cannot grant permission to change an anchor. Publisher checks now test verified archives independently and return failure on unreviewed drift even if all reviewed versions pass.
* Baganator 878 and 879 are reviewed with Syndicator 296. Version 879 changed junk handling and pet sorting. The local game retained Baganator 878. No third-party addon was upgraded.

## Live method

Two 2560 × 1440 monitors with Align Gamepad Aim produced a 7680 × 1440 window. Mainhand occupied x 2560–5120 with the workspace starting at 0 or 5120. Run the same profile and compare keyboard, Gamepad, a return from Gamepad and ordinary reloads. Gamepad here means the native UI mode. Physical controller input and combat are outside this test.

The temporary addon recorded world entry, loading screen dismissal and the first five UI updates, then changed values through 120 updates or 6.5 seconds. Coordinates are physical window pixels measured from the lower left. Elapsed times come from the client profiler. No chat text was captured. A reported position is not proof a frame reached the display.

## Before

QA8b used the new provider reviews with the old chat timing. The normal keyboard reload still showed Chattynator at x 3156.6 on update 1 and x 1963.7 on update 2, about 225 ms apart. Returning from the Gamepad interface reproduced the jump about 210 ms apart. EllesmereUI 10.2.6 moved from x 2566 to 2445.8 before reaching Mainhand. Gamepad y went from 193 through 144.2 to 881.2. Around 1.6 seconds after entry a delayed provider replay briefly put chat back at its original point.

QA8c eliminated the late replay in the tested cases. QA8d removed the earlier reset. QA8e stabilized Gamepad but left a roughly 90 pixel rise in keyboard mode. Measuring the background separately exposed the deferred insets and the old vertical origin of the stance chain. QA8f accounts for both.

## After

QA8f sessions 30–44 cover 15 world entries including login, reload and input mode changes. The table shows the largest change within one entry from loading screen dismissal through subsequent samples. The baseline used right Mainhand. QA8f covered both sides. Values are rounded to one decimal pixel.

| Provider and mode | Baseline x / y travel | QA8f x / y travel | QA8f right / left entries |
| --- | ---: | ---: | ---: |
| Chattynator 251 keyboard | 1192.9 / 43.5 | 0 / 0 | 3 / 2 |
| Chattynator 251 Gamepad | 0 / 0 | 0 / 0 | 1 / 2 |
| EllesmereUI 10.2.6 keyboard | 192.6 / 157.0 | 0 / 0.2 | 2 / 2 |
| EllesmereUI 10.2.6 Gamepad | 192.9 / 737.0 | 0 / 0 | 2 / 1 |

Chattynator used the normal 22 addons plus the temporary observer. Its approved Gamepad fit left a 15.75 px gap before the player frame. In keyboard mode chat began at x 1963.7 on the left workspace and x 7083.7 on the right workspace. The initial world entry event still reported the provider point behind the loading screen. The zone was in place by dismissal in each case.

The separate EllesmereUI set used Offhand, the core, Chat, Unit Frames, Action Bars, Forever Essentials and QoL, plus the observer and client modules. Chat was at x 2639.1 in keyboard and x 2638.7 in Gamepad. Its numeric backdrop could still lag at the loading screen event. By update 1 it followed the message frame with the expected −20, −48 UI-unit insets in all seven entries. The two background columns in the CSV show relative offsets in UI units where measured. EllesmereUI can still change size as UIParent steps from 0.64 to 0.70. The keyboard message width went from 516 to 564.4 px. The projection only corrects position. Chat remained visible at effective alpha 1 in all 90 recorded QA8f rows from loading screen dismissal onward.

## Verification and limits

* The QA8f combined candidate passed 308 Lua suites, 18 compatibility checker tests, five anchor scanner tests, four bridge audit tests, five update scanner tests and two publisher check tests. Six manifests passed path, XML and Lua syntax checks. The older root passed 268 Lua suites and the two integration checkouts passed 302 and 303.
* The installed EllesmereUI 10.2.6 source passed 11,280 replay cases and 16 span-created layout recoveries. The larger optional full-suite anchor baseline remains at 10.2.5. No claim of full 10.2.6 coverage is made. Both Chattynator save implementations were replayed from pinned publisher files. Baganator 878, Syndicator 296 and Chattynator 251 installed runtime files matched the corresponding archives. The local change scanner checked 15 modules with no unexpected differences.
* The addon-only private package is Offhand-v2.1.5-beta.55-zones-border-layout-qa8f.zip. Its SHA-256 is `DC1D271781EAAF5A4147C2DAAAEB6ECCD5435B42171919F8C571AFCA8E5416D2`. The combined patch applies to the private QA7d source. The root checkout predates those integrations. Its update tooling and documentation are in place, with the runtime changes in the corresponding provider checkouts and the combined candidate.
* The observer recorded 364 timed and manual snapshots across the investigation without probe faults or reported bridge errors. The observer and its live data were removed after closing the client. The original addon list, Offhand, Chattynator and EllesmereUI settings, edit layouts, game config and Companion INI matched their backups. The three generated runtime files are excluded from the source comparison.
* The backpack and workspace restart release checks still need new evidence for this package. The earlier QA7d receipts remain unchanged. No publication, vendor update, physical controller test, combat test or external reporter confirmation is included.
