# Onboarding QA10e R2

The private build on branch `codex/onboarding-qa10e` is ready for wider QA.
The [audit](ONBOARDING-AUDIT-20261230.md) describes the Beta 55 baseline.
Implementation started from completed QA10e (`be551f16`) after the test and
cleanup. The addon is 2.1.5 Beta 56. Windows source and desktop tests were
aligned with the 2.1.9 Beta 10 Companion used for QA10e (`bb2f838d`).
Runtime and website changes end at `d854744d`. No public release, Store
submission, website deployment or live receipt update was made.

## What a player sees

1. The website puts the required addon and optional Windows app together.
   The Complete ZIP instructions separate the two installation locations.
   Other methods, portable downloads, update and nested-folder help remain
   available. Existing public download versions are unchanged.
2. The addon keeps the backup acknowledgement, export and retry. The short
   Windows path through placement takes **Use Companion → Reload UI →
   Confirm and use this layout** when Windowed is known and settings are
   closed. The audit counted six in-game actions on the released route.
   Both counts exclude backup acknowledgement, changes in Companion, any
   HUD approvals and opening the map. This is an action count, not a
   measurement of time saved or completion rates.
3. The guide retains its saved page numbers, display checks and checkpoint
   readback. Unknown mode, alternate methods, legacy flows and adjustments
   still use the detailed guide. A valid Blizzard backup shows its name.
   That backup is separate from automatic one-screen layout linking.
4. Companion opens on Setup. Preview the proposed layout, identify displays
   and use Swap screens on a verified pair. Complex configurations retain
   the selector and editors. System Status > Check again reads the selected
   client's addon files. It cannot establish that WoW loaded the addon.
   Help retains the full 13-step tour. Automatic span, trial expiry and
   window restoration retain their existing controls.
5. HUD setup keeps the existing named layout, provider, profile, scale and
   deferral paths. First completion can open the eligible compact map on
   Forever with explicit consent. It checks the owner, active profile,
   position, preset and workspace again, then verifies visibility and bounds.
   A saved placement or named preset offers review. Discovery and dismissal
   remain available. Help & recovery includes Return to one screen.

## Private candidate files

All paths are relative to `dist/onboarding-qa10e-r2/`. These QA files use
local version numbers. Assign new release versions before distribution.
The app is a locally compiled, unsigned Windows build.

| File | SHA-256 |
| --- | --- |
| Offhand-v2.1.5-beta.56-onboarding-qa10e-r2.zip | `CF309F4E3B40CBB8F2CBE57BF6B5371E15CC06ECD3F4E6F92E53D561140955E0` |
| Offhand.exe | `5E1DAF7D36CFDF23292756661711FD1D8A3A8F08D96858D8DD53F10098376D4A` |
| Offhand-Companion-v2.1.9-beta.10-onboarding-qa10e-r2.zip | `F448921DAFEF90C3129835C0D94FAC6D38216E59B1C80511BD86FE50C9D6BEC0` |
| Offhand-Complete-v2.1.5-beta.56-onboarding-qa10e-r2.zip | `4B8206FB2BFFB3350A4C32A59DC8668B9208D2D70693EA9161814E200F454AE1` |

The addon was packaged with `package.ps1 -Version 2.1.5-beta.56 -AddonOnly -CandidateId onboarding-qa10e-r2`.
Companion came from `Companion/build.bat` with an explicit output path.
The packaging script restricts CandidateId to addon builds. The two extra
QA ZIPs were assembled locally from the same files with documentation and
license, then read back to compare every byte. The executable and addon
contents were exercised live. No installer or Store package was tested.

## Automated checks

| Surface | Result |
| --- | --- |
| Addon | `python scripts/check-compatibility.py` passed 6 manifests, 291 runtime Lua files and 314 Lua suites. Includes quick route, settings-open, display transition, other methods, download return, checkpoint capture, stale owner, saved placement, named preset, profile, bounds and combat cases. |
| Python | `python -m unittest discover -s tests -p 'test_*.py'` passed 110 tests. The compatibility checker also passed its 18 tests separately. |
| Providers | `python scripts/audit-addon-bridges.py --check` passed. `python scripts/test-openmap-providers.py` passed 10 reviewed provider variants from 0.8.15 through 0.8.19.2. These use upstream code in simulated frames. |
| Desktop | 22 standard Companion PowerShell suites passed, including UI at 100%, 125%, 150%, 175% and 200%, locales, picker, update notices, trial and rollback, remote sessions, custom workspaces, display identity, persistence and interaction boundaries. |
| Additional desktop checks | Packaged executable passed Forever recovery using generated bridge data and Lua. Forever aim passed the synthetic seven-layout fixture. Graphics recovery passed Production, Classic, Retail and Forever variants. |
| Two-screen simulation | A disposable build substituted two 1920×1080 display records at enumeration, used empty temporary preferences and stopped the monitor timer. Exercising the real Swap button twice switched the preview and saved display identity both ways without enabling auto-span. Removing the second record before the click blocked the stale swap and retained its saved identity. |
| Version mix | The Forever recovery fixture passed with the released Beta 9 desktop source and new addon config, and with the R2 executable and Beta 55 config from `55d9e454`. This exercises the persistence bridge only. |
| Website | `node tests/website-integrity.mjs` passed 10 pages and 588 local references, including new action order and destination assertions. Headless Chromium checked home, Companion and setup at 390, 768 and 1440 px. Downloads, disclosure and jump link worked locally and no page overflowed horizontally. External downloads were not followed. |

## Live checks on 30 December 2026

WoW Forever 1.60.1.71619 on Windows, one existing character with a clean
Offhand profile, keyboard and mouse, other third-party addons disabled.
Three physical displays were connected. The span used two 2560×1440
landscape displays with the game on the right and workspace on the left.
The portrait display was excluded. Auto-span stayed off.

* Reserved the shared desktop for each run. Compared the installed QA10e
  copy first. The 15 runtime differences were the eleven catalogs,
  Onboarding, Options, Wizard and ExpandedMap. The isolated installation
  matched the candidate using `--installed` and `--candidate-id`.
* The first run exercised fresh Companion setup and the full addon path.
  Some spanned controls were exercised with named in-game button handlers
  through `/run`. M reopened the stock map after a UI reload. Verified
  Help & recovery > Return to one screen and the original HUD backup.
  Restore Window returned the initial 1920×1080 client area. The review
  prompted changes to progress text, post-span instructions and review
  fallbacks.
* R2 used actual mouse clicks on the setup controls. The app launcher
  initially resolved an installed Beta 7. It was closed before spanning.
  The exact R2 executable was then started by absolute path, verified by
  process path and exercised with the temporary upgrade state. The earlier
  run and automated launch tests cover the fresh desktop state.
* Check again showed the selected Forever installation and left the window
  in place. Acknowledged the backup, verified the named original, opened
  Other setup methods and went back. Use Companion went to Placement,
  step 2 of 3. Pause setup and `/offhand guide` returned to that step.
* Approved Span WoW Now. Verified the return guidance and clicked Reload UI.
  The placement diagram correctly showed left workspace and right game.
  Confirm and use this layout went directly to the HUD decision. Explicitly
  deferred HUD creation to avoid changing the account's real layouts.
  The completion dialog retained that warning and offered the map,
  discovery and Done. Open map on Offhand put the map entirely on the left
  with its title bar accessible. Clicked its close button and reopened it
  with M.
* Closed the map, exited Forever and waited for process exit. Relaunched the
  same client with Companion active. It selected the new process and waited
  for manual span. The addon gave the deferred character HUD prompt after
  spanning and `/reload`. Selected Later. M restored the map to the left
  without a repeated welcome or completion prompt. Restore Window returned
  the game to its pre-span window for that launch. The saved checkpoint
  recorded a confirmed 5120×1440 canvas and both expected rectangles.
* Used `/run Screenshot()` for full-window visual checks. No visible Lua
  error appeared. The local taint log predated the sessions. No fresh
  instrumented taint or protected-action result is claimed.
* Each time, closed the test game and Companion, restored the prior addon,
  settings and SavedVariables, reopened the original Store Companion and
  verified all 713 protected file hashes. Released the shared desktop.

The shared WoW knowledge project was consulted. Its indexed Forever
[platform declaration](https://github.com/Gethe/wow-ui-source/blob/bebcb6bf309cf41b41bd74f8ca651e6a105b2676/Interface/AddOns/Blizzard_APIDocumentationGenerated/BuildDocumentation.lua#L106-L112)
is from 70938. The exact-build lookup for 71619 was inconclusive. The
[upstream branch](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/BuildDocumentation.lua#L106-L112)
and the observed Windows flow are distinct evidence. The remaining gap is
recorded in the shared project.

## Remaining release work

The combined package check against the installed R2 files reported
**RETEST REQUIRED** for the backpack and workspace restart receipts because
the ZIP differs from the earlier candidate. No receipt was edited. Run the
[Forever release pass](COMPATIBILITY.md#forever-release-pass) and
`--require-fresh-live` against the final installed release package.

The live work did not exercise HUD creation or provider import, a second
character, OpenMap running in-game, combat, controller focus, opposite
Mainhand, physical two-monitor Swap, stacked or mixed DPI desktops,
alternate operating systems or other game clients. Manual and FancyZones
were visible in the chooser but were not completed live. The usability
pilot and release sign-off remain separate from engineering QA.
