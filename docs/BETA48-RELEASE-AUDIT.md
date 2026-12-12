# Beta 48 inclusion audit

Reviewed December 5, 2026 against Beta 47 and the Beta 48 tag at `96e09aef6a4bc4b8374d5cd30ece1856dd3c523e`. All identified post–Beta 47 Offhand runtime fixes are accounted for. The standalone and complete Windows ZIPs in `dist/beta48-release` match the assets on the [published GitHub release](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.5-beta.48).

| Source checked | Result |
| --- | --- |
| 19 commits from Beta 47 to Beta 48, local and remote branches, fork PRs and reflogs | The dungeon gameplay and DaylightUI cooldown tray branches are merged. Localization PR #173 is included. PRs [#174](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/174), [#175](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/175) and [#176](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/176) remain open, but their Baganator detection, bag persistence, Last Light scene and Guild window changes are present. The CoA documentation and gamepad Back fixes are included through cherry-picks. |
| 10 registered worktrees and both stashes | Seven worktrees were clean at the start of the review. The compact What’s New changes, locales, tests and gamepad hardware observations from two dirty worktrees are present. The remaining dirty CoA work and both stashes predate Beta 47. |
| 27 private Beta 48 addon ZIPs | Compared candidate Lua/XML with Beta 47 and the release. The release retains the chat tab, window placement, chat settings, dungeon bubble, map recovery and clarity fixes. The owner confirmed the deliberate replacement of the earlier manual size dialog and its apply, save and restore controls with the drag guide. The combined-size estimate still appears for a two-monitor layout. |
| Addon work in other projects | Moonweaver’s HUD position handling and DeSync’s warning placement live in their respective addons. Offhand supplies the Mainhand geometry API they use. |
| Release files | All 252 standalone addon files passed source verification. The complete ZIP contains the identical addon payload and the published Windows Companion 2.1.9 Beta 6. All four public asset hashes matched the local files. |

## Verification

The six manifests, 240 runtime Lua files, 236 Lua suites and 24 Python tests passed. The reviewed OpenMap 0.8.15 and 0.8.16 provider replays passed. The checker found no differences in the installed Forever source files it compares.

The exact-ZIP live check still reports stale evidence for both the backpack and workspace-restart scopes. The backpack receipt identifies a previous ZIP and changed bag paths. The restart receipt predates changes to the map, canvas and viewport. [PR #177](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/177) is open. Its [promotion check](https://github.com/N4UX-GIT/Offhand-DualMonitor/actions/runs/47466021690/job/145502904195) failed on the missing fresh quit/login/span run. The [Forever release pass](COMPATIBILITY.md#forever-release-pass) defines the required observations.

The public addon ZIP has SHA-256 `96243232be45ceeff3e79b929bb1abdcecf25753faa3f48a9b04098fc6a19faf`. The complete ZIP has SHA-256 `36ce423ac7c44d096a1d0ce419cd93acd6288c068d2bace8f2014f4de3d93a57`. Both contain the tagged README, which describes the retired sizing dialog. The [corrected manual setup instructions](../README.md#manual-setup-no-companion-app) describe the drag guide.
