# Next Companion release preparation

## Onboarding candidate for the next submission

The [local Beta 56 release rehearsal](audits/beta56-release.md) used the
exact portable Beta 11 executable. Staged links target the new pair.
Public downloads and Store distribution remain unchanged.

## Windows Companion 2.1.9-beta.11

Prepared an unsigned x64 Store package at 2.1.911.0. The installed Store identity already
uses 2.1.910.0. R6 retains its own private Beta 10 executable. Check the
new number against Partner Center including flights before submission.
See the [portable notes](COMPANION-BETA11-NOTES.md) and
[local submission draft](../Companion/Store/STORE-SUBMISSION-2.1.9-BETA11.md).
No submission or change to the public Beta 9 portable pairing is authorized.

### Proposed Store description

Use Offhand Companion to place World of Warcraft across your displays.
The optional Windows app works with the Offhand addon. Install the addon
in the WoW client you play, enable it, and enter the world. The CurseForge
button opens the addon listing. System Status lets you check the installed
files for the selected client. Open /offhand guide in game to check your
backup and start setup.

Choose Use Companion in WoW. When the guide asks, review your game screen
and workspace in Setup. Use Identify Displays or Swap screens where
available. Try a 20-second test or choose Span WoW Now. Return to WoW for
Reload UI, confirm your layout and follow any HUD prompts. Try the map on
your second screen. Restore Window returns WoW to one screen. Check the
offered HUD in game and restore separate addon profiles as needed.

Setup opens directly. The full tutorial is available in Help. Advanced
contains custom layouts, profiles and optional automatic spanning.

## Windows Companion 2.1.9-beta.10

The unpublished portable draft contains the verified Beta 10 build.
The restart watcher uses limited Windows process access to identify the
client and observe its exit. The quick-restart handoff passed on
WoW Forever 1.60.1.71619 with Auto-span on and off.

The public portable download and the current addon pairing use Beta 9.

## Update indicator checks for Beta 11

The update button gently pulses gold when a newer Companion is available.
Store builds use the existing Store check. Portable builds wait for a
manual GitHub check. No check frequency or download behavior changes.
With Windows animations off or high contrast on, the highlight stays still.

A WinForms fixture checks a full three-second cycle with local motion
enabled, static and cleared cues, hide and restore. The fixture simulates
availability. Before submission, check the live update and tray path with
a signed build and a real Windows accessibility configuration.

## Windows Companion 2.1.9-beta.9

Standalone Forever client selection fix for manual spanning. Keep the published addon and its original dependency metadata unchanged.

[Portable release notes](COMPANION-BETA9-NOTES.md) - [Store package](../Companion/Store/STORE-SUBMISSION-2.1.9-BETA9.md)

| Artifact | SHA-256 |
| --- | --- |
| Offhand.exe | 71abb17940c44bbee407bb6aa3b58f26e5b53b49272996d9ff936786bdf38329 |
| Offhand-Companion-v2.1.9-beta.9.zip | 6d277244a22c3772d3edceb2da6f778a194526557063538220582e8912369414 |
| Offhand-Companion_2_1_909_0_x64.msix | 95e4d99b387d496014d09e00e49df465d61c8d49b66434e0143da0220ededa83 |

## Windows Companion 2.1.9-beta.8

Submitted to Microsoft on 16 December as [Submission 18](../Companion/Store/STORE-SUBMISSION-2.1.9-BETA8.md).
Partner Center confirmed publication of 2.1.908.0 with five English gallery
images. On 17 December the local Store installation still reported
2.1.907.0 and winget offered no update. The
[portable Beta 8 release](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.8)
was downloaded and verified against the hashes below.
The portable release uses the submitted executable. Beta 51 retains its original Beta 7 pairing and bundle.

| Final portable artifact | SHA-256 |
| --- | --- |
| Offhand.exe | `2df1c0f59d726d29cc5f0451c017eb609d29d935562ab5cc07ffa0a9b538b79b` |
| Offhand-Companion-v2.1.9-beta.8.zip | `e00199ec84d4b0e3b5302c4a75175c90dc89da5231fb477780e4df16d4c5a743` |

### Dashboard changes after the live checks

The Windows dashboard in `Companion/Source/Program.cs` now has a 13-step
tour and a globe for language selection. The existing dismissal setting
still applies. Returning users can replay the tour from **?** →
**Start Companion tutorial**. The shared knowledge search for Offhand
Companion covered other platforms. The Windows implementation and
`tests/CompanionLayout.cs` and `tests/CompanionLocalization.cs` are the
sources for this dashboard change.

Automated WinForms checks covered all 13 steps in all 11 languages at
420 pixels high, plus English navigation and state restoration at
100–200% scale. The isolated preview showed the display map before
the first poll. The interaction boundary, display preview, update notices,
locale catalogs and compatibility checks passed.

The package hashes and live checks below predate these changes. The Store
submission record identifies the updated executable. The repackaged ZIP passed
publication checks and the executable matched the submitted MSIX.

### Local checks on 16 December 2026

[Portable release notes](COMPANION-BETA8-NOTES.md) ·
[Store submission record](../Companion/Store/STORE-SUBMISSION-2.1.9-BETA8.md)

**Result.** Manual span and restore passed on both clients. On Forever,
the native HUD fit the game monitor. The existing DefaultUI++ profile
left the minimap and top bar outside it even after applying a linked HUD.
No release, tag or Store submission was made.

| Artifact | SHA-256 |
| --- | --- |
| Offhand.exe 2.1.9.8 | `64124692207b0634a5de3e4ffcbb3b72ddedbc202d7398bf62048b24aa7a9300` |
| Offhand-Companion-v2.1.9-beta.8.zip | `62b82ee4f5a7cd93a710e4a6f6b991d814166e3385f4f13eaa288e0babba110a` |
| Offhand-v2.1.5-beta.51.zip, unchanged public addon | `fec366f43f34b17ab660797dfe703f8a8a36690418e4e5d50f372d589f0b46c0` |

**Live Windows checks.** English, keyboard and mouse, windowed, one
client at a time, outside combat. The QA executable used a distinct
filename to avoid launching another installed copy. Its hash matched
the packaged executable. Left workspace 1440 × 2560, right game area
2560 × 1440 at (1440, 6) on a 4000 × 2560 canvas, measured from the bottom.

- Forever 1.60.1.71427, level 26 druid in Raven Hill Cemetery. The final
  executable took over with the client already open. Cancel left the
  window unchanged. A retry offered confirmation again. After confirmation
  and `/reload`, the map, bags and chat were on the left and the game
  was on the right. BugSack showed zero. The linked HUD offer was left
  pending. The minimap and top bar were above the visible game area.
  Restore returned the original 2116 × 1385 window. A second confirmed
  span with **Don't ask again** saved `ConfirmBeforeSpan=False`.
- Retail 12.1.7.71423, level 58 monk in Stormwind Embassy, existing
  Beta 24 settings. Companion selected the new client. The saved opt-out
  suppressed the reminder. After `/reload`, the game and action bar were
  on the right. Map, bags, character sheet and chat were on the left with
  some overlap. The old HUD left the minimap, buffs and objectives above
  the right display. A second span without reload did not restore the
  minimap. The [previous Beta 7 test](BETA51-RETAIL-QA.md) saw this until
  Mainhand HUD creation. Both current BugGrabber sessions showed missing
  ElvUI and MerathilisUI dependency warnings only. Restore returned the
  original 2116 × 1385 window.
- Closed both clients, restored and hash-checked the original Retail
  addon and ten Offhand saved files. Returned to the previous private
  Companion, original INI, Forever display configuration and launcher
  selection. No linked HUD was applied or created in this pass.

### Mixed-height HUD retest on 16 December

Used the same Companion and addon builds, characters and displays as above.
A temporary helper recorded frame bounds in UIParent units five seconds
after entering the world or resizing. Screenshots covered the entire
canvas, including the area above the right monitor. For each repeat span,
restored the window and kept the two-screen layout available without
accepting a different one-screen copy.

- **Forever with DefaultUI++ 0.8.4.** Accepted the spanned Offhand Main
  offer with **Apply** and **Reload UI**. The working layout was active
  (ID 9, six custom layouts). WorldFrame matched the expected game area
  at (1181.5, 4.9), size 2100.5 × 1181.5. The minimap bottom measured
  1918.1 after reload and 1918.2 on repeat, above the visible top of
  1186.4. The top data bar also stayed off screen. The main buttons
  were visible in the span. No DefaultUI++ profile switch was tested.
- **Forever with DefaultUI++ disabled for this character.** On relaunch
  the client reported ID 5 and five custom layouts. The same viewport
  now contained the minimap (top 1128.9), buffs (top 1176.4) and main
  action bar (bottom 27.7). All three rectangles matched before reload,
  after reload and on repeat. The objective tracker was hidden. Both the
  active layout and addon selection differed between sessions, so this
  comparison cannot isolate a single cause. Restored the original addon
  selection and checked its hash.
- **Retail.** After the initial geometry reload, layout 7 left the
  minimap bottom at 1639.9 above a game area ending at 1101.7. The helper
  opened Beta 51's existing confirmation dialog. This bypassed discovery
  of the prompt. Clicked **Create Mainhand HUD Layout** and **Reload UI**.
  Layout 6 brought the minimap, buffs and objective tracker inside the
  game area (tops 993.7, 995.7 and 753.9). Restore selected layout 1.
  Repeating the span without a reload selected 6 with the same four
  custom layouts. All three rectangles, the main bar, map and combined
  backpack matched their post-reload measurements to 0.1 UI units. The
  saved workspace panels still overlapped. The last BugGrabber session
  recorded the existing ElvUI and MerathilisUI dependency warnings.

Neither helper log recorded blocked or forbidden actions. This was an
out-of-combat check. Closed the clients, removed both temporary helpers,
restored the original Retail installation, verified ten saved Offhand
files per client against backups and returned the prior private Companion
to the tray with its original settings. Native Edit Mode changes may
persist separately from these files.

**Automated evidence.** The 26 Companion PowerShell checks include
synthetic rollback, memory thresholds, recovery, language selection,
scaled dialogs and Store package validation. The packaged graphics
recovery pass covered 142 assertions. The generated Forever snapshot
ran against the published Beta 51 reader with two libraries in either
file order. A Beta 7 fixture pins the consumed snapshot ID. See the
[late identity limitation](ISSUES.md#windows-companion-beta-8-follow-up--forever-layout-recovery).
Both installed comparisons passed against the Beta 51 ZIP. The Forever
freshness check matched the existing release receipts. Its deferred
cases remain deferred. The bridge audit and 281 Lua suites passed.
Defender found no threats in the EXE, portable ZIP, local complete ZIP
or unsigned MSIX. The complete ZIP is a QA artifact only.

**Store version check on 16 December.** The [product overview](https://partner.microsoft.com/en-us/dashboard/products/9PL4PW84Q90W/overview)
showed submission 17 live and **Start update**, with no pending product
update displayed. [Current packages](https://partner.microsoft.com/en-us/dashboard/apps/9PL4PW84Q90W/managepackages)
listed 2.1.907.0 x64 for submission 17 and 2.1.500.0 x64 for the internal
QA flight. The locally installed Store package matched 2.1.907.0.
No update was started. Scheduling and certification remain untested.

**Before publication.** Keep the DefaultUI++ profile guidance in the
release notes. Critical memory pressure, automatic
startup, rollback and missing-library recovery were tested with fixtures.
No deliberate system exhaustion or deletion of live libraries was used.
Catalog and control checks do not establish translation quality in every
locale. Keep the Store submission and any public link changes separate.

## Windows Companion 2.1.9-beta.7

The [current local pair](BETA50-RELEASE-AUDIT.md) includes the rapid-relaunch
fix. The standalone executable matches the portable ZIP, complete ZIP and
unsigned 2.1.907.0 MSIX. The packaged EXE restored the workspace after
the PC restart with a manual span in world. Using an isolated preferences
file, separate processes loaded the packaged assembly and checked the
default, saved on and saved off states of Align Gamepad Aim. The enabled
state selected 5440×4225 for the local Forever fixture. Retail and remote
contexts stayed ineligible. This did not exercise live controller input.

### Forever restarts on December 12

**Original packaged Beta 7** passed the clean launch from **Waiting for a WoW
window…**. A quick relaunch previously left the closed PID in the picker.
The [earlier workspace record](COMPATIBILITY.md#december-12-beta-50-workspace-restart)
separates automatic placement from manual recovery. The
[replacement ZIP](COMPATIBILITY.md#december-12-replacement-beta-50)
passed a full Forever restart with the same portable Companion running
and a manual span after world entry.

**Test build now packaged locally** `dist/beta7-rapid-relaunch/Offhand.exe`, SHA-256
`26a1ba8c49717ef2e9591a1ef1af57b716fb1656f97aae4f0fcb55f340643614`.
The original ZIP, bundle and MSIX do not contain this change.

- With Auto-span and local monitoring enabled, a single spanned Forever
  window can be tracked across a restart. Companion checks the prior
  process's [exit time](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.process.exittime?view=netframework-4.8.1)
  against the next start time. If the processes overlap, Companion needs
  to have seen the old window disappear while it was the only client,
  before the new launch. It waits for the old process to finish.
- The replacement must be a fresh process and window in the same Windows
  session with the same executable path. A competing launch, ambiguous
  order, changed window, reused identity or incomplete discovery cancels
  the handoff. The new client gets its own delay. Companion checks the
  selection again before Auto-span. An explicit choice still takes priority.
  The check identifies the installation and window. It cannot distinguish
  Battle.net accounts using the same installation.
- On x64 and x86, 60 selector checks and 304 display checks passed per
  architecture. Fixture windows reproduced a process lingering after its
  window closed, a missed stop, a different installation and cancellation.
  Production graphics recovery passed 142 checks. The generated Forever
  bridge checks passed on the test executable. The interaction audit passed.
- During the live retry the old window disappeared at about 08:01:47,
  no client was running at 08:01:56, and the new client started at
  08:01:58. Companion recorded its stopped-client snapshot, detected
  PID 50248, spanned at 08:02:43 and confirmed 4000×2560 at 08:02:49.
  The player confirmed automatic placement and world entry. At 08:04:41,
  the map, quest pane, backpack and chat were in place with Character and
  Collections closed. Companion stayed on the test build with Auto-span
  back off and WoW still spanned. This exercised ordinary startup. A live
  overlap remains unconfirmed.

### Other Beta 7 checks

With a local Forever client selected, select **Setup → Align Gamepad Aim**. Review the ordinary and padded window sizes and percentage increase in window pixels. **OK** saves the preference and **Cancel** keeps it off. To apply it immediately, click **Span WoW Now** and type `/reload`. Companion remembers the choice for manual and automatic spans. **Test WoW Span** previews the same setting. Clear the checkbox and span again to return to ordinary placement. The checkbox is in Setup below Game side. It supports two full displays or one full Mainhand display plus a saved Secondary Area. Companion clips WoW to those selected rectangles and shows the window size for that specific arrangement before enabling alignment. Flexible Layout, multi-region plans and single-display splits retain their ordinary geometry. The saved preference applies again on the next eligible span. The aim height is 60% from the bottom of Mainhand. [Local controller test and display geometry](COMPATIBILITY.md#december-12-controller-world-targeting-on-forever)

On Forever, applying VSync can shrink a spanned window at the portrait monitor's origin. Companion restores that window to Mainhand once it recognizes the reset. Click **Span WoW Now** to span it again. The tested executable matches the newly packaged Beta 7. [VSync recovery observations](PERFORMANCE-FOREVER-RENDERING-20261211.md#vsync-window-recovery-on-mainhand)

The [December 12 follow-up](PERFORMANCE-FOREVER-RENDERING-20261211.md#in-game-recovery-on-december-12)
found that the window could recover while the Escape menu remained off
screen. The player confirmed menu, bag and map access on the menu build,
then the open backpack returned to its Offhand position in both directions
on the combined build. Its 278 files matched the earlier `c7a755d8` ZIP.
The [replacement addon](BETA50-RELEASE-AUDIT.md) contains 279 files.
The standalone Restore Window and Microsoft Store upgrade
checks were skipped by request.

**Copy Display Diagnostics** now lists each planned custom workspace in
physical pixels. Left and top match the editor offsets from the display's
top-left corner. Desktop X and Y locate that corner of the workspace across
all displays. Bottom margin measures the distance from the workspace's lower
edge to its own display's lower edge. A zero margin means the area reaches
the display bottom. Windows taskbar visibility still depends on window order.

Beta 7 includes build-12340 `Wow.exe` span and restore handling and the
reload-time window measurement fix from `88e754b8` and `63ee7a98`.
The Warmane reporter used the private Test 2 Companion based on beta 6.
Their Test 5 diagnostic confirmed a matched 3840×2160 backing window and the
two selected displays. Their Test 6 follow-up confirmed both bar addons.
The user confirmed the final Warmane smoke test. The local Beta 7 build
passed executable parity checks in the portable ZIP, Complete bundle
and unsigned test MSIX. [Warmane acceptance](WOTLK-335A-TESTING.md)

## Help update for the next build, 9 November 2026

Include the [revised Companion help](COMPANION-HELP-FLOW-20261109.md) in the next
candidate. It matches the current website and in-game placement checkpoints,
keeps one setup method throughout, and puts standard setup and calibration
before optional custom workspaces. This is source preparation; existing released
executables and packages are unchanged. Earlier candidate records below retain
their original scope and evidence.

The next custom-workspace build must include the
[5 November display identity hardening](COMPANION-DISPLAY-IDENTITY-HARDENING-20261105.md).
It is integrated into `codex/custom-workspace-regions`; existing candidate
artifacts and their native acceptance records do not include it retroactively.

Started 1 November 2026; status reconciled 2 November. Source is consolidated,
bounded production recovery is integrated, and revision 3 has targeted Retail
and Anniversary native passes. Full release acceptance remains open.

Subsequent custom-region work is isolated on `codex/custom-workspace-regions`,
retaining this prepared baseline. Its current prototype 5 has targeted Retail
schema 1 two-monitor/single-monitor transition and Restore evidence, and unsigned
MSIX structural parity with its exact portable executable. See
[the prototype record](CUSTOM-WORKSPACE-REGIONS-PROTOTYPE.md). The ordinary rc4
and earlier acceptance records below keep their original artifacts and scope.
Neither candidate has been promoted or published.

## Continuation: combined runtime candidate

Current candidate is **revision 4**, built from `44f1c16`. Source review found
that a failed Restore Window could discard the prior native clipping shape.
Restore now uses the same complete native snapshot rollback as span; 181
synthetic assertions passed on each architecture at build time. Follow-up
minimized/maximized failure tests raise coverage to 381 assertions per
architecture against unchanged production source. Portable ZIP and unsigned MSIX
parity checks pass. See [revision 4 evidence](COMPANION-RC4-RESTORE-EVIDENCE.md).
Its [targeted Retail run](COMPANION-RC4-RETAIL-LIVE-20261102.md) passed ordinary
restore, two reset recoveries and native restore priority. A server disconnect
preceded final restore by about 84 seconds. The user attributes the disconnects
to their poor Starlink connection and asked to ignore them; they are excluded
from release blockers. This is user disposition, not a proven root cause. Broader
live acceptance is pending. Revision 3 results below remain attached to
revision 3; neither its bytes nor public Beta 20 bytes were replaced.

Revision 4 also passed successful Restore from minimized/maximized ordinary
Retail windows at character selection, verified against exact native readbacks
of the remembered original geometry. This advances native show-state coverage
without accepting in-world layout, clipped-span minimization or failure rollback.

On 2 November, the same revision 3 also passed targeted Retail `12.1.5.70688`
manual span, two consecutive VSync reset recoveries and Restore priority. See
[the Retail live record](COMPANION-RC3-RETAIL-LIVE-20261102.md). Original settings
were restored and both test processes closed. A follow-up spanned reload and
viewport diagnostic passed under the existing FancyZones manual-canvas profile.
Subsequent temporary Companion selection confirmed direct schema 1 consumption
and viewport matching after cold relaunch. An unexplained disconnect interrupted
direct-mode reload. Full layout, persistence and remaining live matrix cases
are still open; all original profile/config files were restored exactly.

Revision 3 now has a targeted Anniversary `2.5.6.70577` live pass for native
spanning, repeated graphics-reset recovery, Restore/Pause/Resume priority,
manual re-arm and delayed auto-span. The exact artifact is unchanged. See
[the live acceptance record](COMPANION-RC3-ANNIVERSARY-LIVE-20261101.md) for scope
and remaining gates. The test client/candidate are closed, original preferences
and topology are restored, and no publication or Store change occurred.

Revision 3 artifact: `dist/companion-2.1.3-beta.1-rc3`, source build revision
`f7d33ae`. Settings writes are now staged, flushed and atomically published;
interrupted or locked-file saves retain the previous file. Unknown settings and
Unicode values round-trip. This supersedes rc2 for further candidate acceptance.

An unsigned MSIX structural test uses the separate identity
`N4UX.OffhandCompanion.Validation`, package `1.0.0.0`. Its executable exactly
matches the rc3 portable candidate, and file boundaries, desktop target,
capabilities and opt-in startup were verified. This package is neither a Store
submission nor an install/update candidate. Installed production Store version
was read as `2.1.20.0`; that does not establish the latest Partner Center state.
No production Store delivery version is reserved. See
[persistence and package evidence](COMPANION-PERSISTENCE-AND-PACKAGE-EVIDENCE.md).

Further continuation adds operation-level span rollback before generated-file
and native-window changes. Previous topology bytes, exact clipping, style,
bounds and placement are restored on failure; detected external file edits are
preserved and rollback failures are surfaced. x64/x86 synthetic failure tests
each pass 113 assertions. This is a shared stabilization prerequisite for
future custom sizing. It does not establish actual WoW rollback acceptance.
Rollback first shipped locally in rc2; rc3 is the current acceptance artifact.
Retain rc1 and rc2 as historical comparisons.

The new ordinary runtime is now `2.1.3-beta.1` (file/manifest `2.1.3.1`), with
bounded recovery integrated for Retail and Anniversary. Test-only settings,
titles and startup restrictions are separated from production recovery.
Manual and delayed automatic spans can arm after stable verification; adopted
spans after restart cannot. Restore, Pause and display edits cancel ownership.
Unaccepted clients retain normal span/restore without automatic graphics recovery.

See [production recovery QA](COMPANION-PRODUCTION-RECOVERY-QA.md) for the current
contract, automated checks and pending combined-artifact live procedure.
Build with `scripts/New-CompanionReleaseCandidate.ps1` into a fresh directory.
Earlier Beta 20 source-review builds below are historical comparison artifacts.
The historical version-selection and production-integration tasks below are now
implemented locally. Live acceptance, Store delivery version/acceptance and public
promotion remain pending. Custom-region schema 1 work subsequently proceeded on
the separate feature branch described above; schema 2 remains deferred.

## Source scope

Candidate branch: `codex/companion-next-candidate`, in
`C:/Users/NAUX/.codex/worktrees/classic-graphics-recovery/Offhand`.
The primary checkout remains on `codex/professions-quest-ui`.

| Input | Revision | Treatment |
| --- | --- | --- |
| Companion integration | `7ffeb063356a6e8ff64afd3b6e6a14664eea3bae` | Includes recovery, graininess comparisons, HDR/DPI diagnostics and compact dashboard source |
| Released addon baseline | `5a70ef641305c0a4b37cf2c7d3531746f96443cc` | Merged; current help guidance retained alongside experimental code |
| Preserved Wine fixes | `081356df05c15358a6d6fb631218cb26b72fa047` | Source, regression cases and Linux guidance transplanted without obsolete Beta 22 metadata |
| Historical recovery evidence | `docs/COMPANION-RECOVERY-SOURCE-HISTORY.md` | Retained separately from the released issue ledger |

The Companion, graininess and HDR worktrees were clean at inventory time.
The only Program.cs commit outside candidate ancestry was the Wine change above;
its behavior is now included by transplant. This is a Companion source inventory,
not promotion of all unreleased addon or website branches.

Conflict resolution keeps recovery client scopes, isolated experiment settings,
the graininess sampler and current independent-use guidance. CI retains both
addon and Companion integration branches. The candidate public identifier is now
`2.1.3-beta.1`; no Store delivery version is reserved. These newly compiled bytes
must never replace the canonical public Beta 20 bytes.

## Changes made during preparation

- Ordinary and recovery builds omit the one-pixel resize handshake. Only the
  explicit graininess comparison can enable it. Reporter improvement and the
  recovery candidate's initial-span failure remain conflicting live evidence.
- Wine process-path probing reaches the limited-access fallback after Mono
  exceptions and supplies diagnostics when neither probe works.
- Auto-span requires a valid display plan and stops after a failed operation
  until explicit retry or a new process. Explicit restore remains authoritative.
- Deferred display-selection callbacks use a generation guard and incomplete
  stable-identity settings fall back to legacy display settings.
- Added simulation cases for the plan's 4080x1440 schema 1 partial window.

## Historical source-review verification and artifacts

The counts and comparison builds in this section predate ordinary-runtime
integration. Current policy/color/rollback counts are recorded in
[production recovery QA](COMPANION-PRODUCTION-RECOVERY-QA.md); rc3 persistence and
MSIX checks are recorded in the evidence linked above.

All 63 Lua suites and six TOC manifests passed; Lua 5.1 syntax and XML/path
validation passed. Companion preferences, topology/bridge generation, restore,
update policy and layout checks passed. Recovery policy passed 105 assertions
for each of Classic, Retail and Forever. Color/DPI checks passed on x64 and x86:
216 assertions per ordinary build and 232 per diagnostics build. Release metadata
checks passed. Graininess mode checks include synthetic hidden native windows;
they do not establish WoW rendering correctness.

Review builds are under `dist/companion-preparation-20261101`:

- `baseline/Offhand.exe`: ordinary source build, recovery and resize nudge off.
- `final-diagnostics`: isolated HDR/DPI build and verified three-entry ZIP.
- `final-graininess`: explicit rendering comparisons and eight-entry ZIP.
- `final-classic`, `final-retail`, `final-forever`: scoped recovery builds and ZIPs.
- `preparation-manifest.json`: source hashes, artifact hashes and evidence limits.

These are comparison builds from one source baseline, not a combined production
executable. No WoW client was launched during that source-review stage. Later
revision 3 live runs are recorded above. Forever native acceptance
remains deferred until the user's November 4 milestone; record the actual build
then. Historical Retail and Anniversary acceptance applies to the named old
artifacts, not automatically to these rebuilds.

Canonical public executable SHA-256 remains
`81EECE9430885CEAC178A44A42429854524279072305F9F94EE62E7CCD620CCB`.
The checked-in public ZIP is also unchanged.

## Required next release work

1. Complete direct Companion-topology layout and persistence acceptance beyond
   the confirmed schema 1/viewport check. Complete direct-mode reload and audit
   fresh addon errors. Network disconnects themselves are excluded from blockers.
   Preserve and restore the
   existing manual profile when testing generated topology.
2. Keep the resize comparison experimental until matched logs and repeatable
   sharpness/stability evidence resolve its conflict with recovery.
3. Test the combined artifact across Retail, Anniversary, Era and the final
   Forever build, including cold launch, reload, disconnect, repeated graphics
   resets, cancellation and persistence. Keep unresolved hang/error reports open.
4. Review the already selected `2.1.3-beta.1` metadata, source scope and release
   notes before promotion. Protocol 1 and the addon minimum remain unchanged.
5. Preserve rc4 provenance and hashes, retaining rc3 as historical evidence. Local portable ZIP checks and unsigned
   MSIX executable parity passed. Verify Store delivery history, choose an unused
   increasing Store package version, then complete packaged and rollback QA.
   Follow COMPANION-RELEASE-RUNBOOK.md for publication gates.

## Workspace-regions implementation continuation

See [CUSTOM-WORKSPACE-REGIONS-INVESTIGATION.md](CUSTOM-WORKSPACE-REGIONS-INVESTIGATION.md).
The user subsequently authorized an initial implementation on the dedicated
feature branch. Schema 1 single-monitor partial windows, visual selectors and
two-monitor partial workspaces are implemented, with automated and exact-artifact
live evidence in [the prototype record](CUSTOM-WORKSPACE-REGIONS-PROTOTYPE.md).
The initial source-study fixtures remain historical evidence. General schema 2
and multiple independent regions retain the plan's stabilization/release gates.

## Research evidence

Shared knowledge status was consulted on 1 November. Pinned sources were within
their review windows, but full-text search reported a stale index and the broad
Companion question returned no routed evidence. Local engineering guidance and
the actual source above are the evidence used here. No WoW API/build behavior
is inferred from those retrieval gaps. A source-study gap record is also saved
in the shared knowledge project's docs folder.
