# Offhand 2.1.5 Beta 55 release review

22 December 2026 · WoW Forever 1.60.1.71542 · Windows Companion 2.1.9-beta.9

The release uses the tested addon unchanged. Only the Complete download includes the existing portable Companion. Keep the Beta 54 release archived. The [GitHub notes](../RELEASE_NOTES.md) and [CurseForge notes](CURSEFORGE-BETA55-NOTES.md) cover upgrades from both Beta 53 and Beta 54.

| File | SHA-256 |
| --- | --- |
| Offhand-v2.1.5-beta.55.zip | `892a7f7964271e189647800c1b24a1d94f26ab66edb682ddb5cf72c449ae2edf` |
| Offhand-Complete-v2.1.5-beta.55.zip | `c0aff3d52713a5d40969a8e6bb658503172bff80af8f37dca503fb5403392e57` |
| Existing Windows executable | `71abb17940c44bbee407bb6aa3b58f26e5b53b49272996d9ff936786bdf38329` |

## Evidence

- The [backpack](../tests/compatibility/forever-backpack-release.json) and [workspace](../tests/compatibility/forever-workspace-restart.json) checks on this ZIP cover the handoff, key behavior, reload and full client restart on two landscape displays. Both source fingerprints and the ZIP digest match. [ElvUI checks](BETA55-RECOVERY.md#tracker-spacing-and-elvui-layout) used a local comparison profile on single, landscape and portrait configurations. That profile is private to the test system.
- The tester reported completing battleground return, combat confirmation and raid roster checks. No new issue was reported. These checks do not have separate measurements of roster transitions, combat clicks or first-frame timing.
- The compatibility runner passed 298 Lua suites across six manifests. Historical scale replays covered 210 upgrade cases and an additional two-character shared-profile case. The latter retained separate HUD owners, shared a saved scale and discarded an unsaved preview.
- The reviewed OpenMap runs passed ten provider and quest-width combinations through 0.8.19.2. The mixed display replay used a 2560 × 1440 game area and a 1920 × 1080 workspace at (2560, 2), with a 62% native UI scale. The two-character test used 125% display metadata. These tests exercise Lua behavior without changing Windows display settings.
- The [DefaultUI++ website](https://www.defaultui.dev/) metadata check reported 0.8.2. [CurseForge project 1823748](https://www.curseforge.com/wow/addons/defaultui) listed 0.8.7 for Forever. The installed 0.8.7 source passed the reviewed stock solver checks across 20,304 simulated sessions. Leave the metadata warning visible until the sources agree.
- The party, battleground and leave-dialog replays passed 144, 30 and 32 cases per client revision on 71427 and 71542. The language scan flagged no English prose in the ten translated catalogs.

## Limits

The exact physical 125% Windows setup, manual dragging on that system and a live character swap remain unverified. The [OpenMap report](BETA54-OPENMAP.md#beta-55-live-resize-check) describes the earlier physical Shifter resize test and limits. Changing monitor pairs still requires a reload. Fitting a map or bag to a narrower workspace can change its saved horizontal position. See [remaining coverage](BETA55-RECOVERY.md#public-release-risks).

Use only the addon ZIP for CurseForge. The GitHub prerelease uses the two ZIPs, their checksum file and the addon verification report. The release review must keep the tested source commit reachable when merging. The generic tag workflow skips this version.
