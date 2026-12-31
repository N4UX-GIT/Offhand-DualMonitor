# Offhand Beta 56 release readiness

1 January 2027 · **Local release files tested. Public release on hold.**

**[Beta 56 with the localized notice and Windows Companion Beta 11](audits/beta56-notice.md).**
The rebuilt ZIP and unchanged portable executable passed both live Forever checks.
In the [earlier rehearsal](audits/beta56-release.md), Retail matched Blizzard on the currency preview and raid slider tests.
The owner skipped attended WoW and further website testing for this review.
Signed Store checks remain open. The earlier
[chat reload](audits/review7-chat-draw.md) and [guide and map](audits/website-desk-release-readiness.md#follow-up-on-the-guide-and-map)
tests identify the private packages used for those checks.

**Earlier private distribution check with First Map R6 and Companion Beta 11.**
Use `dist/paired-first-map-qa10i-r6-b11` on `codex/first-map-qa10i`.
The [follow-up report](audits/first-map-qa10i-r6-b11.md) includes controlled
drag checks and a full repeat of both live release scopes on the new ZIP
and EXE. The [original R6 report](audits/first-map-qa10i-r6.md) covers HUD
creation, provider import and rollback and workspace profile isolation.
Earlier R6 archives and receipts remain intact. Those checks apply to the
files named in each report.

The [Store draft](../Companion/Store/STORE-SUBMISSION-2.1.9-BETA11.md) is
a local unsigned x64 MSIX at 2.1.911.0. The staged manifests and portable
links use Beta 11. The installed Store app was 2.1.910.0.
Check Partner Center version availability and complete signed distribution
checks before approval. Keep the site and [CurseForge notes](CURSEFORGE-BETA56-NOTES.md)
local until their instructions match the available downloads. See the
[interactive desk checklist](audits/website-desk-release-readiness.md) and
the [original website and listing review](audits/first-map-website.md).

## Manual checklist

Record the build, client, input device, monitor layout, UI scale and enabled
providers for each run. Use a disposable character and backed-up profiles.
Record any new Lua error, blocked action, unexpected prompt or lost position.
Restore the original settings after each test. An unrun item stays open.

### Completed in private QA

- [x] **Detached chat during startup.** Empty panes and local text were
  checked with and without Prat and Offhand. Early chat positions did not
  appear in the sampled frames. Fix3 prevented the brief view through
  OpenMap during reload with Background Studio active. On fresh login
  chat remained visible at its saved position for about half a second
  before the map opened. See the [capture results](audits/review7-chat-draw.md).

- [x] **Review 7 backpack and workspace restart.** Verified handoff from
  Blizzard to Baganator, keep-open, explicit closure, reload and reopening.
  With right Mainhand all six saved rectangles matched after ordinary
  reload, interrupted restoration and a full auto-spanned restart.
  Closing Character and the eastern Prat test pane kept both closed
  through reload. See the [fix1 results](audits/review7-forever.md) and
  [fix3 repeat](audits/review7-chat-draw.md).
- [x] **Guide placement before reload.** With two identical displays out
  of three connected, preselecting the game side in the WoW guide put it
  on the correct display for each screen order. Verified the timed rollback
  and the left Mainhand after reload on Windows Forever 1.60.1.71619.
  Upper and lower selections passed in simulation.
- [x] **Physical map dragging.** On left Mainhand the tester completed
  two round trips with the native map title, first with settings closed
  and then open. The right workspace placement survived reopening and
  reload. Explicit closure also survived reload. Verified all 720 original
  files after restoring QA10i.
- [x] **Retail currency panel preview.** On 12.1.7.71586 at 2114 × 1353
  with prior workspace state, opened the transfer menu at zero. Its left
  edge was x=16 and width 460 in UI units. The character sheet started at
  x=508 with Blizzard alone and x=24 with [Beta 55](https://www.curseforge.com/wow/addons/offhand/files/10521982).
  Keeping the sheet in Blizzard's panel manager and skipping Offhand's
  generic recovery anchor restored x=508 and normal Escape dismissal.
  The passive observer reported zero blocked or forbidden events and
  zero Lua warnings during the UI tests. Restored 138 settings files and
  all 78 original addon files. No currency or messages were sent and
  no items were used. The [final ZIP comparison](audits/beta56-release.md#retail-121771586)
  repeated the native preview, both raid sliders and empty chat checks.
  The taint log contains binding and window-close reads. Keep the attended
  protected-action checks open.

- [x] **Review 7, Windows Forever.** Fresh Beta 56 with portable Companion
  Beta 11, timed rollback, a live Beta 55 to 56 upgrade, Studio artwork
  and map placement without dragging passed. See the [live checklist](audits/website-desk-release-readiness.md#windows-live-checks-completed-on-31-december)
  for display order, limitations and cleanup.

- [x] **R6 with final Beta 11.** Verified the EXE, three private ZIPs,
  305 add-on files and unsigned Store package. Repeated the installed
  Forever backpack handoff, keep-open key, closure and reopen, interrupted
  restoration and full process restart. The six rectangles matched before
  panel input. Reload retained explicit closes. Both live gates passed and
  715 protected files were restored.
- [x] **Pointer coverage.** R6 detected the native threshold difference.
  With the first Beta 11 compilation, an isolated press grip took native
  and Prat test panes across the seam and back. Both persisted on reload.
  The grip bypassed normal drag initiation. Physical drag remains open.
- [x] **Accessibility and distribution.** Keyboard and touch playback,
  no-script instructions, reduced motion, forced colors and enlarged
  website text passed. Windows fixtures covered 11 languages, scaling
  through 200%, a full timed update cycle when motion is enabled, static
  cue, hide, show and clear. Verified the final portable Help and news.
  Preliminary Beta 11 also exercised duplicate launch, tutorial replay,
  keyboard return to one window and 20-second trial timeout.


- [x] **First Map R6 HUD and rollback.** Selected left Mainhand and used
  the header switch before reload. Created a separate HUD, exported
  EllesmereUI 10.2.7 and imported Unit Frames into a copy. Opened the
  stock map on Offhand. Without the optional minimap, the tracker stayed
  77.6 pixels inside Mainhand. Restored the source and Modern. Both
  Blizzard layout files matched the originals before restoring backups.
- [x] **First Map R6 release checks.** Repeated the bag handoff, B keep-open,
  X close, reload and reopen. Recovered all six windows after an interrupted
  reload and full restart with two Prat panes. Verified intentional closures.
- [x] **First Map R6 workspace isolation.** Fixed a copied Character position
  returning in the original workspace on reload. Verified switching back,
  deleting the copy and reloading on the affected large account, both with
  Prat 3.9.117 and separately with two Chattynator 251 panes. C opened
  Character on Mainhand in the original and on Offhand in the copy.
- [x] **First Map R5 automatic span and Chattynator restart.** The
  reminder paused automatic span. With it dismissed, Companion spanned
  the next launch to 5120 × 1440 and verified it stable. Separately, two
  Chattynator windows survived a full restart. Restored the original
  provider profile and verified its geometry after Restore Window and re-span.
- [x] **First Map R4 setup.** Verified fresh EllesmereUI 10.2.7 guidance,
  scanner, HUD preview and deferral. Spanned three physical displays with
  two side workspaces and a portrait screen. Checked the map and quests on
  the left and Character on the right after reload, Restore Window and re-span.
- [x] **First Map R4 release checks.** Verified Blizzard-to-Baganator handoff,
  B keep-open, explicit close, reload and reopening. Compared saved windows
  across full exits and re-spans with one detached Prat pane and separately
  two native panes. Interrupted restore recovered all six rectangles. The
  [release records](audits/first-map-qa10i-r4.md#backpack-and-workspace-release-checks)
  include closed-window controls and the installed-package check.

See the [QA10i run](audits/forever-reload-1227/qa10i-recovery.md),
the [QA10g run](audits/forever-reload-1227/qa10g-map-scale.md),
the [QA10f run](audits/forever-reload-1227/qa10f-onboarding.md) and
the [earlier loop2 run](audits/forever-reload-1227/visual-qa10e-loop2.md).
The [upgrade ZIP](audits/forever-reload-1227/visual-qa10e-upgrade.md) covers
the separate manual setup, upgrade and legacy scale tests below.

- [x] **QA10i recovery and restart.** Escape and Cancel dismissed the preview.
  Two displaced windows recovered clear of both visible test windows.
  Verified the backpack handoff, six rectangles through interrupted reload
  and relaunch, Prat docking and closure, two Chattynator panes across profile
  changes and another restart, and the saved Reduce Motion preference.
  A separate native chat run confirmed all six rectangles after a full
  restart and repeated recovery after removing and reapplying the span.
- [x] **QA10g map and restart.** Verified the native map controls with
  both Mainhand orientations using controlled drops. Repeated the backpack
  and primary chat workspace checks, including a full restart.
- [ ] **Coverage follow-up.** The Review 7 physical map drag passed with
  settings open and closed. If the window coverage load warning returns,
  capture the failed read and timing alongside the write notifications.
- [x] **QA10f setup and restart.** Checked Companion setup with left Mainhand,
  native map sizing and the deferred HUD reminder. On right Mainhand, verified
  the backpack handoff, keep-open, explicit close, interrupted reload and
  full client restart with OpenMap, Baganator and primary Chattynator.
  Detached Prat panes remain pending for QA10f.
- [x] **Fresh setup with Companion on loop2.** Checked backup,
  pause and resume, direct setup, span, pre-reload side switch, both clarity
  results and Show WoW regions. Reload placed the guide on left Mainhand.
  Confirmed, deferred HUD creation, opened the first map and dismissed the
  reminder with Later. Checked map persistence, absence of repeated prompts
  and Restore Window. The alternate path, Identify, cancellation and timed
  rollback ran on the first looping build before the secondary dialog fix.
- [x] **Fresh setup without Companion.** On the upgrade ZIP, completed a
  wide-window split with manual placement, reload, confirmation, Back,
  calibration, 70% scale and map restoration. Both routes deferred HUD creation.
- [x] **Beta 55 upgrade on the upgrade ZIP.** Built a real Beta 55 save
  with two distinct profiles. Verified the saved map policy, colors, selection,
  setup and deferred HUD. Repeated from the identical save after fixing the
  stacked prompts. What's New closed before the HUD choice and neither
  repeated on reload. The Companion executable stayed fixed throughout.
- [x] **Legacy scale recovery.** A disposable older-state fixture offered a
  70% preview, timed out to 64% and preserved a deliberate 70% save on just
  the selected profile. An ordinary Beta 55 upgrade skipped the review.
- [x] **Motion and Help.** Verified the revised artwork, Windowed Mode
  highlight, uncluttered Help handbook, Reduce motion persistence and the
  static scale example. The prior German Companion tutorial and duplicate
  launch tests used the same Windows executable.
- [x] **Displays.** Verified both Mainhand orientations, the readiness guard,
  manual re-span and automatic span after opt-in. The earlier run also covered
  a portrait test and Undo.
- [x] **Backpack and workspace.** Blizzard to Baganator, B keep-open, close,
  reload and reopen. All six rectangles matched after interruption and a full
  restart. Character stayed closed through another restart. OpenMap collapsed
  and reopened beside the bag. Closing one detached Prat pane left the other
  in place. Chattynator loaded separately, accepted a reload command and left
  the bag, map and quest pane in place.
- [x] **Local site.** Desktop keyboard and reduced motion, nine emulated touch
  tours and three manual-placement links across phone and tablet viewports.
- [x] **Private files.** Validated archives and the two current live receipts
  against the exact ZIP and installed files. Restored the original files and
  Store Companion and released the QA reservation.

<a id="attend-these-checks-before-sign-off"></a>

### Attended WoW checks skipped for Beta 56

The owner chose to skip the remaining attended checks in this section.
Unchecked items document coverage gaps for follow-up. The Retail action
reports remain unresolved. The earlier UI previews only cover the controls
that were exercised.

- [ ] **Retail reports.** Compare an attended transfer, Battle.net whisper
  and the reported item action against a native control with the first
  blocked event and a sanitized taint trace. Preview width and height
  changed in all three runs and were reverted without saving. A saved
  wide HUD on one screen can clip a growing raid preview at the bottom.
  Check the reported resize control with a real roster and test persistence.
  Opening bags and an empty chat field leaves the action reports open.
- [ ] **Physical setup and HUD.** R6 used two of three connected displays.
  On a machine with exactly two connected displays, follow the site through
  the Companion route. Verify the physical Identify labels and Swap screens.
  Check the guide and dialogs before and after reload. Exercise the
  guide screen choice and its fallback when skipped, including stacked
  monitors. Check action bars and unit frames. Restore the HUD
  and single-display window.
- [ ] **Motion and accessibility.** Check the pacing of repeat previews,
  the Windowed Mode title bar and the static alternatives. Check feedback for
  placement, missing windows, zones, profiles, display and settings with
  Reduce Motion on and off. Check screen reader output, physical high contrast and large text, a
  non-English game client, and Windows animations disabled on a real desktop.
- [ ] **Mouse and detached chat.** Hand-drag a native tab across the seam and
  back, including the drag threshold. Try a real Guild tab, a normal window
  and a provider-owned map. Repeat chat with Prat and Chattynator separately. Check
  Escape, docking, tab anchors, reload, restart and explicit closure.
- [ ] **Missing UI after a physical display change.** Preview and cancel
  two similar missing windows. Recover only those two and check both title
  bars and a stationary visible control. Include a crowded screen. See the
  [earlier displaced-window fixture](audits/forever-reload-1227/visual-qa10e-recovery.md).
- [ ] **Combat.** Enter and leave combat with setup or recovery pending and
  bags and map open. Verify controls remain usable, protected changes wait,
  prompts resume once and no blocked action, taint or Lua error appears.
- [ ] **Physical controller.** With a real controller, use the stick and
  reticle over a map pin, unit and bag item. Verify the expected tooltips on
  each side. Try B with the map, bags and an NPC dialog separately. Compare
  ambiguous behavior with Offhand disabled under the same conditions.
- [ ] **Merchant, bank and items.** With native bags and Baganator separately,
  open and leave both services. Check bag-key and Escape behavior, item tooltips,
  a reversible move and return, then reload with bags explicitly closed. Avoid
  valuable items, purchases and sales.
- [ ] **Roster, quests and profiles.** Observe a raid member joining and
  leaving, resize the OpenMap quest pane by hand, switch characters and
  profiles, then reload. Check panel bounds, ordering and ownership. Verify
  resetting one character's layout leaves the other profile intact.
- [ ] **Display changes and restart.** R4 covered three displays including
  portrait at 100% scaling. Check mixed DPI and four displays, assess frame
  rate and mixed HDR appearance, then disconnect and reconnect a monitor.
  R5 exercised normal restarts with auto-span off and on. Check rapid
  relaunch during shutdown, saved display identity and that no unrelated
  game window moves.

### Check each distribution path you intend to ship

- [ ] **Windows.** On a clean machine and an upgrade, try the approved portable
  and signed Store builds separately. Verify single-instance handling, settings
  migration, tutorial replay, tray restore, update availability and dismissal.
  Watch one full three-second update highlight, minimize and restore. A current
  result clears the highlight. Check the static alternative with animations off.
- [x] **Desktop website follow-up.** [Clipboard, keyboard and browser zoom](audits/website-desk-release-readiness.md#desktop-handoff-and-zoom)
  passed in the local review. The corrected website passed 99 browser checks.
- **Further website testing skipped.** The [interactive desk](../Website/desk/index.html),
  [fallback instructions](../Website/index.html#setup) and
  [CurseForge copy](CURSEFORGE_DESCRIPTION.md) have automated coverage.
  [Phone and screen reader checks](audits/website-desk-release-readiness.md#remaining-manual-checks)
  remain unverified.
- [ ] **Publication and listing.** Check the pending release destinations
  and review the actual CurseForge editor preview separately. Hold both
  surfaces until the linked downloads match the instructions.
- [ ] **Alternate paths.** Complete FancyZones and physical manual placement without
  Companion. For advertised coverage outside the tested Forever configuration,
  check each target client and display combination, including ultrawide and
  custom regions. Exercise MoveAny, replacement UIs and Edit Mode layout
  import and rollback where applicable. Record unsupported or deferred combinations.
- [ ] **Linux desktop.** The Ubuntu CI suite passed. Check
  native window selection, span, restore, disconnect and two-client ownership on
  a supported desktop if shipping Linux changes. No Linux binary was changed.

### Final artifact gates

- [x] **Prepare local release files.** The [reviewed package inputs](audits/beta56-release.md)
  pair the six Beta 56 manifests with Beta 11. The public pairing,
  archives, hashes and executable parity passed. Keep the addon ZIP alone
  for CurseForge and review the description separately.
- [x] **Local Windows CI rehearsal.** All [26 script steps](audits/beta56-release.md#independent-checks-after-staging)
  passed in the clean clone. The staged ZIP and EXE still match both live receipts.
- [x] **Hosted Windows and Linux CI.** [Run 53046165022](https://github.com/N4UX-GIT/Offhand-DualMonitor/actions/runs/53046165022)
  passed at `3fb6dc6f` with website and Studio checks skipped. The [job summary](audits/beta56-release.md#hosted-ci-and-notice-review)
  distinguishes manual run coverage from promotion checks.
- [ ] **Distribution checks.** Follow the [Companion preparation record](COMPANION-NEXT-RELEASE-PREPARATION.md).
  Check 2.1.911.0 across Partner Center packages and flights. Complete
  signed installation, upgrade, final scans
  and public destination checks. Keep the validation MSIX local.
- [x] **Repeat the [Forever release pass](COMPATIBILITY.md#forever-release-pass)**
  under the shared reservation on the exact final ZIP and EXE. Compare the
  installed folder first. Repeat native-to-Baganator handoff, keep-open key,
  explicit close, interrupted restore and a complete exit, login and re-span.
  Compare the map, quest pane, Character, backpack and two detached chats before
  further input. Run the fresh-live checker with both the actual installation
  and package. Save new observations for both scopes and restore the test setup.
- [x] **In-game What's New.** The [updated package](audits/beta56-notice.md)
  contains client-specific pages in all 11 locales. Forever showed the
  English pages on Mainhand and remembered dismissal. Use
  `/offhand whatsnew` to replay them after acknowledging an earlier Beta 56.
- [ ] **Owner decision.** Review the manual results, release notes and any
  documented exceptions. Publication remains a separate decision.

## Evidence and fixes

The [local release rehearsal](audits/beta56-release.md) is the current
record for the exact pair. The [Review 7 private follow-up](audits/review7-chat-draw.md) repeated both
live checks on the revised ZIP with Beta 11. The remaining results include
prior checks for unchanged components. QA10i repeated
the add-on suites, private packaging, installed checks and Companion
localization test. QA10g repeated
the add-on suites, bridge audit, reviewed OpenMap replays, private packaging,
paired archive checks and installed compatibility checks. The browser,
site integrity and Windows component results below come from earlier runs.

| Area | Result |
| --- | --- |
| Add-on | 6 manifests, 292 runtime Lua files, 315 Lua suites and 112 Python tests passed. The 18 checker tests also passed in isolation. The bridge audit covered 185 Lua files across 148 integration folders and Shared. |
| Providers | Reviewed OpenMap through 0.8.19.2, Baganator 878 and 879, Syndicator 296 and Chattynator 250 and 251 checks passed. DefaultUI++ 0.8.8 passed its stock solver and 20,304 simulated sessions. These are replays, separate from live interactions. |
| Windows | All 22 core Companion scripts passed on retest. Additional production, Retail, Forever, diagnostics, update, persistence, exact-EXE recovery and unsigned MSIX checks passed. The isolated settings tests passed 25 portable and 47 installed-identity checks. Real Store preferences were unchanged. |
| Website | 10 pages and 594 local references passed. Chromium passed 12 setup exercises, 10 keyboard menus and 50 viewport checks from 320 to 1440 pixels, plus nine emulated touch tours and three manual links. All four Background Studio scripts passed, including 96 Lua crop and fit comparisons. The language scan flagged no English prose in the ten translated setup catalogs. It cannot establish translation quality. |
| Distribution | Private CI packaging passed locally with a fresh compilation. The public gate rejected that private version. A separate temporary packaging test with the verified Beta 9 ZIP passed archive checks. As expected, its unlabelled add-on failed both live freshness checks. Those older audit checks did not renew the receipts. |
| Limits | Three Linux coverage tests and nine parity cases passed on Windows. Two monitoring cases require POSIX `fcntl` and could not run here. No native Linux, signed Store installation, remote CI or deployed website test is claimed. |

### What changed

- A display refresh could open the deferred character HUD prompt over the
  upgrade notice. Closing the notice now resumes the pending HUD choice.
  A regression test checks both display event orders. The repeated live
  upgrade passed from the same Beta 55 files.

- The public tag workflow could attach legacy Companion 2.1.2-beta.20 to
  Beta 56. It now excludes this tag. Local packaging refuses an unreviewed
  pairing. The local public pairing check now passes on the staged files.
- The previous Complete ZIP carried Beta 55 notes. The packager now checks
  the heading and labels private documents and archives in a fresh directory.
  The paired archive test compares all four checksums, inventories, add-on
  entries, EXE copies and documentation. Ten deliberate mutations were rejected.
- A real monitor poll replaced two simulated displays with three during a
  layout test. A delayed message pump reproduced the failure. The synthetic
  fixture now suspends polling. Both the delayed and ordinary runs passed at
  100–200% scaling. Independent idle polling checks remained enabled.
- A malformed percent escape in a shared URL raised an exception on every
  page. Menu navigation now ignores malformed fragments and still expands
  valid encoded anchors. CI also exercises local links and Background Studio.

### What was observed live

The [QA10i Forever run](audits/forever-reload-1227/qa10i-recovery.md)
covers 1.60.1.71619 with the private build from `a0babeec`. The archived
[backpack](audits/first-map-qa10i-r4/forever-backpack-release-qa10i.json) and
[restart](audits/first-map-qa10i-r4/forever-workspace-restart-qa10i.json) records
reference this ZIP. All 302 static installed files matched. Across 15
sessions, 267 samples showed valid window measurements and no recorded
Lua errors, blocked or forbidden actions, resilience issues or monitored
bridge errors. The [QA10g warning](audits/forever-reload-1227/qa10g-map-scale.md)
remains unexplained. It did not recur across 29 watched sessions or
the three additional sessions with Blizzard chat alone.

**First-span limitation.** Until reload, WoW cannot read a new Companion
layout. When a monitor pair matches, the guide starts on the known side
or a provisional side. Use the header arrows if it guessed the wrong side.
Clarity and regions follow the guide. The actual Mainhand takes over on
reload. Unrecognized spans, unusual offsets and mixed display scaling
still need physical checks.

The [preceding upgrade](audits/forever-reload-1227/visual-qa10e-upgrade.md)
and [earlier recovery and drag checks](audits/forever-reload-1227/visual-qa10e-recovery.md)
remain separate evidence.

### Historical QA10i package identities

These archives reproduce the earlier QA10i run. Use the [Beta 56 and Beta 11
files](audits/beta56-release.md) for current checks. A byte change requires
a new package check.

| File in `dist/paired-forever-qa10i` | SHA-256 |
| --- | --- |
| `Offhand-v2.1.5-beta.56-forever-qa10i.zip` | `A92CA148FE64DF15E01FCC7C7C57F01A6424A1D468409BCE0C350A19EAFEF7C8` |
| `Offhand.exe` | `F73E945973A715158C8018942F73AEB8DC9D9A23A684C0E0592156C676697A1E` |
| `Offhand-Companion-v2.1.9-beta.10-forever-qa10i.zip` | `5F4875352280BFD1817F622128E8A8C200AD80C6E0DFF3FE260A8804C43532AF` |
| `Offhand-Complete-v2.1.5-beta.56-forever-qa10i.zip` | `BE286A99510FCBA107B3F375C814BD048A7EF4934D5B518186D9AFFD33F73CC6` |

Defender reported no threats in the QA10i package directory on 31 December.
The portable EXE is unsigned. The earlier MSIX check used only the validation
identity `N4UX.OffhandCompanion.Validation`, version `1.0.0.0` and SHA-256
`24BFDE9E96232C4A3B8B534DC1B272AE6699EB9B9890CB5BAC831283F25C520D`.
The final signed package needs its own verification.

At the prior distribution check, the site linked to [CurseForge Beta 55](https://www.curseforge.com/wow/addons/offhand/files/10521982),
[GitHub Beta 55](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.5-beta.55),
the [Microsoft Store](https://apps.microsoft.com/detail/9PL4PW84Q90W) and
[portable Beta 9](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.9).
The GitHub and Store pages responded. The downloaded portable ZIP and EXE matched
[the recorded digests](COMPANION-NEXT-RELEASE-PREPARATION.md). Direct scripted
requests to CurseForge returned 403. The browser-readable file page identified Beta 55.
