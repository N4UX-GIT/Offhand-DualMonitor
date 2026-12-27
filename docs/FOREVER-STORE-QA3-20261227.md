# Windows Companion Beta 10 and Forever retest, December 27, 2026

Private combined candidate store-next-qa3. Supersedes the [previous test](FOREVER-STORE-QA-20261227.md) for the following scenarios. No publication or Store submission.

| File | SHA-256 |
| --- | --- |
| Companion 2.1.9-beta.10 executable | e8fd89a01d7a80cd61e310678ae791556b757ab368610c088d071f8894c9f415 |
| Offhand-v2.1.5-beta.55-store-next-qa3.zip | d432d9ee55a3b08fe0d89f78bc9234b00318c6ad740898afbfa0022187a548ef |
| Offhand-Companion-v2.1.9-beta.10-store-qa.zip | f4c083454c74e6ccf7248f747131997716273a94a742608fd8c78c29f1022275 |
| Unsigned Store MSIX 2.1.910.0 x64 | 5e18471b57354216e97742f4415548fef119f02e4ed01e41a2288106c507b281 |

## Live setup

Forever 1.60.1.71619 on two 2560 × 1440 landscape displays at 100% scaling, with Mainhand on the right and a third portrait display excluded. The installation differed from the candidate before staging. A private copy of the account settings and a separate QA addon allowed observation without overwriting the installed addon or original settings. OpenMap v0.8.19.2, Chattynator 250, Baganator 878 with Syndicator 296 and native HUD. EllesmereUI was disabled. All times below are local.

The [bag checks](../tests/compatibility/forever-backpack-release.json) passed. B opened the Blizzard combined bag. A test button enabled Baganator for the character with the bag open. Its backpack appeared after reload before any bag input, survived a B toggle, then stayed closed through reload after invoking its visible close button. B reopened it on Offhand. The QA addon used the placement API for Character and a saved position fixture for Group Finder. Real panel keys opened both.

## Restart and manual restore

[Workspace check](../tests/compatibility/forever-workspace-restart.json). At 17:39:38 and after reload at 17:39:51 the five windows matched. Closing Group Finder with I kept it closed on reload and on both full client restarts. The other four positions matched before panel input at 17:41:46 and 17:47:15.

| Panel | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| OpenMap | 23 | 25 | 1946 | 1385 |
| Baganator | 1969 | 682 | 572 | 735 |
| Character | 131 | 654 | 828 | 635 |
| Chattynator | 1877 | 22 | 656 | 659 |
| Group Finder when open | 1116 | 587 | 601 | 702 |

- Auto-span on. Restored PID 19136 at 17:40:16, exited and launched Forever through Battle.net at 17:40:32. Companion verified PID 40012 at 17:41:03. Automatic span began at 17:41:19 after the 15-second delay. Graphics were stable at 17:41:27.
- Auto-span off. Restored PID 40012 at 17:45:35, exited and relaunched at 17:45:53. Companion selected PID 10220 at 17:46:25. It stayed windowed past the 15-second delay. Manual Span WoW Now at 17:46:52 produced a stable span at 17:47:03. Neither handoff needed picker input.

## Workspace profiles

Used Load selected, Save changes, Span WoW Now and a UI reload for each plan. The pre-reload geometry mismatch temporarily hides panels. The checks below concern the settled layout after the required reload.

- The active addon ID matched the selected Companion plan. At 17:42:45 the 7680 × 1440 aim-aligned plan restored all four bounds above. At 17:43:27 the 5120 × 1440 standard plan also restored all four. Both retained the original Chattynator BOTTOM anchor and scale. The temporary right clamp was released on the standard plan.
- At 17:43:37 M closed the map on Standard. Aim still opened its own map at 17:44:17. Standard kept it closed at 17:45:03. M reopened the map at its saved position at 17:45:14. No observation errors or blocked or forbidden actions were recorded. BugGrabber stayed at 117 message entries.

The local knowledge query lacked an event-order trace for this combination. Live client observations and Chattynator 250 Display/Main.lua informed the fix. The bridge regression also simulates a mirrored horizontal pair. The mirrored layout, physical controller aiming, other provider versions, combat and actual graphics driver resets were not tested live.

## Windows Beta 9 upgrade

The production-identity MSIX remains unsigned and unpublished. A Windows deployment under the separate N4UX.OffhandCompanion.UpgradeValidation910 identity installed 2.1.909.0 and upgraded it in place to 2.1.910.0. The private MSIX has SHA-256 41493d1653309f4debb9223ac1823e9a11407dd107261322cecb87a1b9b80842. Both Beta 10 packages contain the same app and asset bytes. The manifest differs only in package name and publisher. The installed Beta 9 executable matched the test baseline with SHA-256 71abb17940c44bbee407bb6aa3b58f26e5b53b49272996d9ff936786bdf38329.

| Check | Beta 9 | First Beta 10 launch | Beta 10 relaunch |
| --- | ---: | ---: | ---: |
| Isolated settings under the existing Store identity | 32 | 36 | 31 |
| Private in-place MSIX upgrade | 33 | 37 | 32 |

All checks passed. Windows retained the private preferences byte for byte across package replacement. The executable probes verified the one-time upgrade notice decision, preserved profiles and Unicode, unknown keys, locked writes and retries, Store routing and the update indicator using simulated availability. The private package was removed. The installed Store-signed Beta 9 and original preferences remained unchanged. No certificate was imported and Developer Mode was unchanged. Microsoft Store delivery, certification and a real update offer remain untested.

## Verification and cleanup

The compatibility check matched both live records against the actual staged Forever path and tested addon ZIP. All 298 Lua suites passed, along with 18 checker tests, 4 bridge audit tests, the bridge inventory, reviewed OpenMap provider replays and the Companion suites including both architectures for restart selection. The two new Lua regressions also reproduced the early panel restore and displaced chat against 45adcb39, then passed with the candidate. The Companion boundary check accepted the baseline and rejected all 14 negative cases.

The original installation had 44 differences from the candidate. After testing, all 300 original addon files and 661 original WTF files matched their saved hashes, both portable preference paths were checked and the QA addon was removed. The original Store dashboard was reopened and the shared desktop reservation released. No draft or Store submission was changed.
