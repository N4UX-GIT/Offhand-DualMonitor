# Beta 53 release checks on Forever

On 18 December 2026, Forever 1.60.1.71542 loaded the addon from
`Offhand-v2.1.5-beta.53.zip` with portable Companion 2.1.9 Beta 9.
The addon SHA-256 was `f8a0e69d2ea2d60555361a881b09c1b288f77cd7f95fee432ddc01defb37c485`.
The QA helper was a separate local addon. It sampled visible frame rectangles
and ran guarded actions out of combat. The client used keyboard layout 4
and the existing DefaultUI++ 0.8.5 profile Offhand HUD 2.

## Live two-display restart

The span was 4000 × 2560 with a 1440 × 2560 portrait workspace on the left
and a 2560 × 1440 Mainhand on the right. Positions below are physical pixels
from the bottom left of the span. Each frame rectangle was multiplied by
its effective scale and converted using the physical width divided by
UIParent width and UIParent scale.

| Frame | Baseline x, y | Width × height | After restart |
| --- | --- | --- | --- |
| OpenMap with quest log open | 15.75, 589.96 | 1330.66 × 1815.91 | Restored on span |
| Baganator | 646.46, 28.61 | 572.25 × 627.38 | Restored on span |
| Detached Chattynator edit box host | 11.85, 29.89 | 934.09 × 664.73 | Restored on span |
| DefaultUI++ Character | 1440.00, 756.04 | 414.72 × 552.96 | Stayed closed until opened on Mainhand |

The first set lacked an open map. The repeat included all four panels at
19:17:44 (sample 62). Character was closed with C and remained closed on
reload. The window was restored and the client exited before relaunch.
After world entry and a manual span, sample 85 at 19:22:15 showed all
three open panels restored before panel input or reload. The keyboard
driver lost foreground access. After another restore and span, the Character
microbutton opened the pane. Sample 92 at 19:24:08 included all four.
The maximum absolute difference across the compared coordinates and
dimensions in samples 85 and 92 was below 0.000161 pixel. Closing Character
with its X and reloading kept it closed at 19:24:36.
[Workspace receipt](../tests/compatibility/forever-workspace-restart-beta53.json)

[OpenMap 0.8.19.2](https://github.com/openmap-world/openmap/releases/tag/v0.8.19.2)
replaced 0.8.19.1 between sessions. The Forever archive matched the
published SHA-256 `c92e6148282f5e78794d8a0c396f19d0c2732885e881b68f962d50c4f5a6fe17`.
The [upstream changes](https://github.com/openmap-world/openmap/compare/v0.8.19.1...v0.8.19.2)
affected icon handling and changelogs. The five tracked Lua files were identical.
Both width preferences passed the 0.8.19.2 simulated provider replay.
The live run used widenForLog off and scale 0.882365476.

## Live backpack checks

With the merchant closed, enabling Baganator 874 and reloading while the
combined Blizzard bag was open restored only the Baganator backpack on
Offhand. With keep-open enabled, B left it in place. The test helper clicked
its visible close button. Both bags stayed closed on reload and B reopened
Baganator on Offhand. [Backpack receipt](../tests/compatibility/forever-backpack-release-beta53.json)

BugGrabber's 112 existing error records showed no new messages or increased
counts. No fresh taint log was available. Combat and controller remain deferred.

## Scope of the workspace fix

The [label regression](../tests/display-identify.lua) and
[workspace regression](../tests/workspace-region-lifecycle.lua) use simulated
regions. With Mainhand between two workspaces and the right workspace primary,
the left drop at x 510 had a center of 710. Reserving 50 units for tabs
moved the computed center to 735 across the seam at 720. Recalculating
the destination could then select the right workspace. The fix retains
the region chosen at drop and clamps the full width within that region.

A physical three-display setup, the reporter's exact layout and native
Character without DefaultUI++ remain unverified. The [nine-preset checks](DPP-PRESET-LIVE.md)
used the earlier placement build. This ZIP reused the saved profile.
The five-slot cold startup limitation from [Beta 52](BETA52-STAGING.md) remains open.
