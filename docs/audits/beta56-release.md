# Beta 56 release rehearsal

31 December 2026 · Local packages only · No submission or publication

The [localized notice and repeat release checks](beta56-notice.md)
supersede this rehearsal's addon and Complete archives, generic notice
and both Forever receipts. The portable Companion bytes are unchanged.

Release source `0d4d0f577278006654d0083181668d0a8c2e30af` on
`codex/beta56-release-prep`. The subsequent tests and evidence do not
change the contents of the packages. The [release checklist](../BETA56-READINESS.md)
tracks remaining decisions.

The reviewed snapshot `a24ed5fa429c0a263621f045de59c34702f0b655`
adds the live receipts, tests and portable notes. All 305 addon entries
also matched this snapshot. The earlier package input revision remains
the reference for the original build.

| File | SHA-256 |
| --- | --- |
| Offhand-v2.1.5-beta.56.zip | `0bd382bc626c2d6ca95a73f17e73602cc4690d0d6aef3397fece0fba8c62b0c9` |
| Offhand-Complete-v2.1.5-beta.56.zip | `277be2ea9f5f2c8a3feafd6ea74b517dacfae743416e5578c95c71a1f5f70b49` |
| Offhand-Companion-v2.1.9-beta.11.zip | `67f65b0fdefff86a7aec3a1589dee36b9fe23e898bad71109bb05c36ad136eb1` |
| Offhand.exe | `0603d9d58b0e31a698e47c1b85f450a025824c6c038fd087039ff793df5f28aa` |
| Offhand-Companion_2_1_911_0_x64.msix | `db2256ecac914af60300a5fc3dba5c9d299975e3533c1e45bb1d119cf412d450` |

## Forever 1.60.1.71619

Windows, keyboard, two of three displays, 5120 × 1440, right Mainhand,
Align Gamepad Aim off. Used the exact addon ZIP and portable EXE above.
The original QA10i installation differed in setup, panel, map, integration,
locale and manifest files. Backed it up before temporary deployment.
The observer used two empty Blizzard chat slots with Prat 3.9.117,
local test text and the native drag-stop path. Chattynator was disabled.
OpenMap v0.8.19.2, Baganator 879 and Syndicator 296 were the active providers.

- [Backpack](../../tests/compatibility/forever-backpack-release.json).
  Opened native combined bags during session 2 and enabled Baganator with
  the bag open. The single view returned in 3 before input. With keep-open
  enabled, pressing B preserved its rectangle. The close button hid the bag
  through the next reload. B restored it to the same position and size in 4.
- [Workspace](../../tests/compatibility/forever-workspace-restart.json).
  The map, quest panel, bag, Character and two chat rectangles at exit in 4
  matched session 5. The guarded test key interrupted session 6 on update 1,
  820 ms after login, with restoration pending and all four panels closed.
  Session 7 recovered all six rectangles. Exited the process, relaunched
  through Battle.net and verified automatic span before logging in again.
  Session 8 matched all six before panel input to 0.1 physical pixel.
  After closing Character and east chat, both remained closed in 9 and the
  other four rectangles were unchanged at 5 and 10 seconds.
- No observed Lua errors, blocked or forbidden actions in the final run.
  [Windows](beta56-release/windows.csv), [bag](beta56-release/bag.csv) and
  [chat](beta56-release/chat.csv) contain event measurements. Coordinates
  use x and y from the lower left, width, height and effective alpha.
  A dash denotes no visible rectangle. Chat uses 11 for Offhand and Prat
  loaded, W for workspace and M for Mainhand. The chat CSV omits per-update
  rows from the 445 chat observations. There were 53 bag observations.
  The previous [fix3 optical test](review7-chat-draw.md) is separate.

The compatibility checker passed with the temporary Forever installation,
the exact addon ZIP, `--require-fresh-live` and `--require-unchanged-providers`.
Both active sources matched. Of 145 installed providers, none needed review.
After closing the clients, removed the observers and restored QA10i,
all 720 protected files and the original 22 enabled addon selections.

## Retail 12.1.7.71586

Compared Blizzard with a passive observer against the same setup plus
the final addon ZIP. Both used a 2114 × 1353 window, a previously saved
wide layout and no active span. Panel rectangles use UI units.

| Check | Blizzard | With Beta 56 |
| --- | --- | --- |
| Darkmoon Prize Ticket transfer preview, amount zero | x=16, width 460 | x=16, width 460 |
| Character sheet alongside preview | x=508, width 400 | x=508, width 400 |
| Escape dismissal | Both panels closed | Both panels closed |
| Raid preview width and height | Both moved and reverted | Both moved and reverted |
| Open combined bag and cancel empty Say field | 108 slots, chat closed | 108 slots, chat closed |

Used the All Warband Transferable filter, then restored it. Raid preview
growth was verified visually. The observer shortcut was unavailable in
Edit Mode. The two slider settings were 26 and 8 before and after Revert.
No layout was saved. No blocked or forbidden event or Lua warning was
observed. The verbosity 2 taint log recorded 12 reads associated with
Offhand, seven binding labels, four reads of `CloseWindows` and one of
`CloseAllWindows`. The close wrappers are in
[CanvasPanelLifecycle.lua](../../Core/CanvasPanelLifecycle.lua).
Those reads alone do not establish the cause of a blocked action.

No transfer, Battle.net message or item use was attempted. Those reports
and raid resizing with a live roster remain open. Restored 138 settings
files and all 78 original Retail addon files (Beta 24), with no extra
files in the addon directory. Returned the launcher to Forever and
released the shared QA reservation.

## Local checks and limits

- The public pairing test matched 305 addon files to the release source,
  all four checksums and both copies of the addon and executable. The
  reused Beta 11 portable executable has unchanged build inputs. The
  unsigned Store package passed the package check. Isolated persistence
  checks passed for portable and installed identity contexts (25 and 47).
- Passed 315 Lua suites, 18 compatibility checker tests and 32 Windows
  script runs after updating stale version assertions and rerunning the
  metadata test. The bridge inventory covered 148 integrations. Reviewed
  OpenMap, DefaultUI++, Baganator, Syndicator and Chattynator simulations
  are separate from live results.
- All 78 desk and 18 First Map browser tests passed across Chromium,
  Firefox and WebKit. Four Studio suites passed. The site integrity check
  examined 10 pages and 691 links. These checks cannot verify future
  public downloads or physical phone and screen reader behavior.
- The Linux candidate source check passed. No Linux build changed. Native
  Linux desktop tests remain open. Check Partner Center package and
  flight versions before signing or submission. A signed install and
  upgrade still need to be exercised. No release was created.

## Independent checks after staging

All 26 Windows script steps in `ci.yml` passed locally in a clean, depth-one
clone of `ffa6247b`, including the optional history and promotion checks.
The first Windows PowerShell launches failed on script policy and five
retries inherited an incompatible PowerShell module path. The affected
steps passed with process-local RemoteSigned for local scripts and the
native Windows PowerShell module path. No system policy changed. This
run used existing local tools and did not exercise hosted runner setup.

The addon-only CI archive matched the live archive SHA-256. The separate
full build produced different ZIP and EXE hashes. All 305 addon files
were byte-identical. The new executable passed the bundle, recovery and
validation MSIX tests and stayed out of the release folder. Both draft
simulations and all five staged file hashes passed again after the
[website correction](website-desk-release-readiness.md#desktop-handoff-and-zoom).
The corrected site passed 99 browser checks. Defender found no threats
in the updated staging directory.

On Windows, 36 Linux Companion tests ran successfully, covering 3
display coverage checks, 9 workspace and recovery checks and 24 updater
checks. The installer fixture used Git for Windows sh. Two monitoring
tests require the POSIX fcntl module. The subsequent Ubuntu job ran the full suite.

The Forever knowledge report contained 71 historical update alerts,
most recently on 29 December. The separate source comparison found
145 installed providers and zero changes requiring review. EllesmereUI
10.2.7 and Questie 12.23.0 match the reviewed files. Spoken and Lore
Forever were absent. This does not close gaps in historical source review
or establish support for untested versions.

The installed Store package reports 2.1.910.0. Partner Center requested
identity verification before showing submissions or flights, so there
is no confirmation yet that 2.1.911.0 is available.

## Staged files

The local folder `dist/beta56-release` holds the verified copies.
All five SHA-256 values above matched every staged copy. Windows Defender
reported no threats in the folder. This scan does not confer signing,
Store certification or SmartScreen reputation.

| Destination | Local files | Status |
| --- | --- | --- |
| GitHub addon | `GitHub/v2.1.5-beta.56` | Addon and Complete ZIPs, checksums and JSON verification report passed the simulated draft check. |
| GitHub portable | `GitHub/v2.1.9-beta.11` | ZIP and checksums passed the simulated draft check. Extract the executable to check its hash. |
| CurseForge | `CurseForge` | Only the verified addon ZIP. Changelog outside the folder. Listing description untouched. |
| Microsoft Store | `Store` | Unsigned x64 validation file. Check Partner Center and signed delivery before release. |
| Website | `Website-private-preview.zip` | Unlisted preview at `2b96e0ec`. The site root and desk remain separate. |
| Internal checks | `Verification` | Local checksum set and comparison files, including the unsigned executable. Keep private. |

The two GitHub Markdown files sit beside the asset folders. Both include
the Beta 11 marker used for Companion updates. Local preflight passed
for both tags. The draft checks used file-backed test data. That local
staging run created no remote drafts, tags, pushes or uploads.

The [review helper](../../scripts/prepare_beta56.py) reads the pinned
release inputs. Run these commands from the release checkout with the
tested packages still in `dist` and a new destination for staging.

```powershell
python scripts/prepare_beta56.py preflight v2.1.5-beta.56
python scripts/prepare_beta56.py preflight v2.1.9-beta.11
python scripts/prepare_beta56.py stage dist dist/beta56-review-copy
```

All 124 Python tests passed, including 12 Beta 56 review tests. The
[read-only workflow](../../.github/workflows/beta56-review.yml) supports
source review and optional verification of an existing prerelease draft.
It has not run on GitHub.

## Hosted CI and notice review

[Manual CI 53046165022](https://github.com/N4UX-GIT/Offhand-DualMonitor/actions/runs/53046165022)
passed on `codex/beta56-release-prep` at `3fb6dc6f80f579efdce661f3359a0f8dda320aca`.
The branch is public. Main and the release tags were unchanged.

- Windows ran all 315 Lua suites, the OpenMap replays, Companion checks,
  historical publication checks and unsigned MSIX validation. The compiler
  setup action ran under Node 24 with a Node 20 deprecation warning.
- Ubuntu ran 5 Linux candidate tests and 162 Companion tests.
- The owner skipped further website and attended WoW testing. The manual
  run used `skip_website=true`. Push and pull request coverage is unchanged.
  The three pull request checks for Linux source comparison, Forever panel
  replay and promotion evidence did not run in this dispatch.
- Rechecked the staged ZIPs, portable executable and unsigned MSIX against
  the recorded hashes. Signed Store delivery is still outstanding.

The packaged English notice says “See the full release notes for changes in
this version.” Its Release notes button provides the planned GitHub address.
A local English proposal was simulated separately using the packaged Lua
dialog. Both versions passed 12 cases each across Forever, Retail and the
generic client path with current, older, absent and Linux Companion data.
These checks used a mock UI. The proposal requires review, localization,
repackaging and fresh evidence if adopted. No release bytes were changed.
