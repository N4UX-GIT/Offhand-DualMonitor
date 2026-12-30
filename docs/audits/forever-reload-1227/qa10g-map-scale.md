# QA10g native map settings and workspace recovery

30 December 2026 · Windows · Forever 1.60.1 build 71619 · private Beta 56
onboarding candidate `forever-qa10g` from `ef2af6c4`. The private Windows
Companion binary is unchanged from [QA10f](qa10f-onboarding.md).
[Package identities](../../BETA56-READINESS.md#local-package-identities)
and [selected measurements](qa10g-workspace.csv) are recorded separately.

## What changed

The Beta 55 report described the stock map filling the workspace after a
move. The reporter confirmed that adjusting the map on each side saved two
different sizes. This is expected for the spanned keyboard map. Mainhand
defaults to 100% and Offhand to Auto-Fit. The diagnostic workspace scale
is a separate setting and cannot tell us the map preference.

The defect was in the open settings card. In the QA10f replay the title
handle committed a drop without a Blizzard map event. The map resized
and the current state changed, but the controls still showed the previous
side. The regression failed before the fix. QA10g queues one refresh on a
successful world map drop using the existing visible-card queue. It skips
hidden cards and coalesces duplicate notifications. The setting now reads
**Mainhand Map Scale** or **Offhand Map Scale** and explains how to edit
each side. The change leaves saved sizes and provider ownership intact.
The two titles and help text are present in all 11 locale files.

## Live map results

Two 2560 × 1440 displays, 5120 × 1440 span, third portrait display
excluded. Keyboard input, Align Gamepad Aim off, Blizzard Modern.
With an isolated profile and no external map owner, acknowledged the
backup step, chose Companion setup, confirmed the span and finished with
HUD setup deferred. Opened the native map and its settings together.

| Session | Mainhand | Observed after drops |
| --- | --- | --- |
| 1 | Right | Five checks. Offhand Auto-Fit read 204% and measured 2531.2 × 1305.95. Mainhand 100% measured 1242 × 640.8. Changed Offhand to 150% and confirmed Mainhand stayed at 100%. |
| 2 | Right | Two checks after reload. The 100% and 150% preferences and titles followed the destination. |
| 3 | Left | Six checks after swapping screens in Companion and reloading. At 150% on both sides the title still changed. Restoring Offhand Auto-Fit left Mainhand at 150%. |

Two attempted desktop drags did not transfer the map. For the 13 checks
a temporary observer invoked the live title handle's drag scripts with a
controlled destination. It did not set scale or refresh the card. At
300 ms each time, the actual map fit the destination, width matched the
chosen size, and the title, percentage, slider, Auto-Fit state and active
preference agreed. The preset controls were clicked in the live UI. This
tests drop handling, not an uninterrupted physical drag. The reporter's
manual canvas was covered by a separate Lua replay. Their exact display
hardware, performance and physical interaction remain unverified.

Session 4 returned to the usual 22 addons plus the observer with Mainhand
on the right. OpenMap 0.8.19.2 showed the current zone. The zone control
still read **Map size in zone** with 145% Auto-Fit. Gamepad and other map
owners were not exercised live in this run.

## Backpack and workspace

- Sessions 5–7 transferred the open native backpack to Baganator 879 with
  Syndicator 296. The rectangle was correct and explicit close persisted.
  There was one file load warning during this first handoff, detailed below.
- Session 7 at 23:44:48 established the reference positions. Session 8
  matched after reload. Session 9 reloaded again at 23:45:10 with restore
  pending and the map, Character and backpack still closed. Session 10
  matched at 23:45:19 and 23:45:29.
- Exited Forever at 23:45:40. Relaunched via Battle.net and spanned at
  character selection. Session 11 matched the five reference rectangles
  before panel input at 23:47:11 and again at 23:47:21. Character appeared
  above the map. Finder and Collections stayed closed. Closing Character
  with C persisted after reload in session 12.
- Sessions 13–15 repeated the handoff without warnings. Enabled Baganator
  at 23:48:11 with Blizzard combined bags open. Single view appeared before
  bag input at 23:48:21. Keep-open survived B, explicit close persisted
  through reload, and B reopened the same rectangle. Reset keep-open.

| Panel | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| OpenMap | 15.75 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 1328.72 | 43.74 | 627.03 | 1331.97 |
| Baganator | 1963.71 | 687.94 | 572.25 | 735 |
| Character | 118.13 | 651 | 828.19 | 635.25 |
| Chattynator 251 primary | 1963.71 | 40.69 | 579.23 | 581.91 |

## Warning and limits

Across 301 samples from 15 sessions there were no recorded blocked or
forbidden actions, resilience issues or monitored Baganator or Chattynator
bridge errors. The CSV retains 120 selected samples. In session 6 at
23:42:57 BugGrabber recorded one Lua warning loading
`Core/CompanionWindowCoverage.lua` from `Offhand_Forever.toc` line 28.
Later samples in that session count the same warning. The generated file
was valid when checked afterward. No file trace exists for that load.
On the clean repeat, observed file updates at 23:48:08 and 23:48:24
bracketed the handoff. This does not establish why the first read failed.
Keep the incident open for a traced reproduction. No Companion change
was made on this evidence.

Detached Prat panes, combat, controller input, merchants, banks and item
interactions remain outside this pass. The [earlier separate Prat run](visual-qa10e-loop2.md)
used a different candidate. The observer was removed after closing Forever.
All 413 backed-up files matched after restoration. The original Store
Companion was restarted and both preference files matched their backups.
The installed addon matched the tested ZIP across 302 static files.

## Package and regression checks

The strict package and installed check passed with fresh live evidence
for both scopes and 145 installed provider sources requiring no review.
It ran 315 Lua suites and checked 292 runtime Lua files and six manifests.
All 112 Python tests passed. The separate bridge audit covered 185 files.
The ten reviewed OpenMap replays, source archive verification, paired
archive checks and private directory scan passed. These are private QA
results. Public Windows versioning and the remaining live checklist are
still pending.
