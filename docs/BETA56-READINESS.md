# Offhand Beta 56 release readiness

30 December 2026 · **Hold public release. Ready for attended QA.**

Use `dist/paired-visual-qa10e-recovery` for the Windows checks below. Keep the
earlier `dist/visual-qa10e-recovery` as the live evidence archive. The paired
folder has corrected documentation and the same add-on ZIP and EXE. No release,
upload, tag, Store submission or site deployment was made.

The tested build pairs add-on **2.1.5-beta.56** with a private Windows
**2.1.9-beta.10**. The public manifests and portable links still specify Beta 9.
The private EXE reuses a version from an earlier candidate. The public packaging
check rejects it. Assign fresh Windows portable and Store versions before
promotion and repeat the release checks on those exact files. Keep the site
changes local until visitors can download the versions its instructions describe.

## Manual checklist

Record the build, client, input device, monitor layout, UI scale and enabled
providers for each run. Use a disposable character and backed-up profiles.
Record any new Lua error, blocked action, unexpected prompt or lost position.
Restore the original settings after each test. An unrun item stays open.

### Attend these checks before sign-off

- [ ] **First run and upgrade.** Start once with clean settings and once from a
  backed-up Beta 55 profile. Follow the site through `/offhand guide`, backup,
  Use Companion, Identify Displays, Swap screens, the timed test and Span WoW Now.
  Cancel once, resume, reload and confirm. Check that the intended HUD and map are
  on the correct screens. Restore Window and verify the original HUD and saved
  profiles. Check the 70% prompt separately on an eligible older profile.
- [ ] **Motion and accessibility.** Replay each illustration, pause setup,
  resume after reload and turn on Appearance → Reduce Motion. Confirm that
  placement, missing-window, zone, profile, display and settings feedback
  remains readable without movement. Check keyboard focus, large text, one
  non-English locale and high contrast. Repeat with Windows animations disabled.
- [ ] **Mouse and detached chat.** Drag a native tab continuously through the
  drag threshold, across the seam and back. Include a real Guild tab and drag a
  normal window and map title. Repeat with Prat and with Chattynator separately.
  Check tab anchors, Escape, docking and saved positions after reload and restart.
  Explicitly closed panes must stay closed.
- [ ] **Missing UI.** Place two similar windows beyond the usable area by
  changing display layout. Preview, cancel and verify no movement. Recover just
  the missing panels, check both title bars and confirm a visible control does
  not move. Try a crowded screen. Full separation requires enough space.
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
- [ ] **Roster, quests and profiles.** Observe a real raid member joining and
  leaving, expand and resize the OpenMap quest pane, switch characters and
  profiles, then reload. Check panel bounds, ordering and ownership. Verify that
  resetting one character's layout leaves the other profile intact.
- [ ] **Display changes and restart.** Try the opposite Mainhand, another pair
  with mixed scaling or a portrait monitor and a disconnect/reconnect. Check
  cancel, timeout, span, Restore Window and rapid client restart with automatic
  spanning both on and off. Verify saved display identity and that no unrelated
  game window moves.

### Check each distribution path you intend to ship

- [ ] **Windows.** On a clean machine and an upgrade, try the final portable
  and signed Store builds separately. Verify single-instance handling, settings
  migration, tutorial replay, tray restore, update availability and dismissal.
  Watch one full three-second update highlight, minimize and restore. A current
  result clears the highlight. Check the static alternative with animations off.
- [ ] **Website.** On a real phone and desktop, follow the local preview from
  download to the first map. Test touch, keyboard, browser zoom, reduced motion,
  help links and uninstall instructions. Check the Store, CurseForge and portable
  destinations against the versions that will actually be available.
- [ ] **Alternate paths.** Complete manual and FancyZones setup without
  Companion. For advertised coverage outside the tested Forever configuration,
  check each target client and display combination, including ultrawide and
  custom regions. Exercise MoveAny, replacement UIs and Edit Mode layout
  import and rollback where applicable. Record unsupported or deferred combinations.
- [ ] **Linux.** Run the Linux CI suite in its POSIX environment, then check
  native window selection, span, restore, disconnect and two-client ownership on
  a supported desktop if shipping Linux changes. No Linux binary was changed.

### Final artifact gates

- [ ] **Freeze versions and scope.** Follow the [Companion preparation record](COMPANION-NEXT-RELEASE-PREPARATION.md).
  Synchronize approved versions in the app, six manifests, pairing checks,
  changelog, notes, website, download URLs and submission copy. Do not publish
  the QA suffix, the reused Beta 10, the validation MSIX or a legacy bundle.
- [ ] **Verify exact files.** Rebuild from the approved commit, verify all
  archive contents, hashes and EXE parity, review signing and rescan. Run both
  CI platforms and the public pairing check. The add-on ZIP alone belongs on
  CurseForge. Keep the website and public links coordinated with release availability.
- [ ] **Repeat the [Forever release pass](COMPATIBILITY.md#forever-release-pass)**
  under the shared reservation on the exact final ZIP and EXE. Compare the
  installed folder first. Repeat native-to-Baganator handoff, keep-open key,
  explicit close, interrupted restore and a complete exit, login and re-span.
  Compare the map, quest pane, Character, backpack and two detached chats before
  further input. Run the fresh-live checker with both the actual installation
  and package. Save new observations for both scopes and restore the test setup.
- [ ] **Owner decision.** Review the manual results, release notes and any
  documented exceptions. Publication remains a separate decision.

## Evidence and fixes

| Area | Result |
| --- | --- |
| Add-on | 6 manifests, 292 runtime Lua files, 315 Lua suites and 112 Python tests passed. The 18 checker tests also passed in isolation. The bridge audit covered 185 Lua files across 148 integration folders and Shared. |
| Providers | Reviewed OpenMap through 0.8.19.2, Baganator 878 and 879, Syndicator 296 and Chattynator 250 and 251 checks passed. DefaultUI++ 0.8.8 passed its stock solver and 20,304 simulated sessions. These are replays, separate from live interactions. |
| Windows | All 22 core Companion scripts passed on retest. Additional production, Retail, Forever, diagnostics, update, persistence, exact-EXE recovery and unsigned MSIX checks passed. The isolated settings tests passed 25 portable and 47 installed-identity checks. Real Store preferences were unchanged. |
| Website | 10 pages and 594 local references passed. Chromium passed 12 setup exercises, 10 keyboard menus and 50 viewport checks from 320 to 1440 pixels. All four Background Studio scripts passed, including 96 Lua crop and fit comparisons. The language scan flagged no English prose in the ten translated setup catalogs. It cannot establish translation quality. |
| Distribution | Private CI packaging passed locally with a fresh compilation. The public gate rejected that private version. A separate temporary packaging test with the verified Beta 9 ZIP passed archive checks. As expected, its unlabelled add-on failed both live freshness checks. No receipt was changed. |
| Limits | Three Linux coverage tests and nine parity cases passed on Windows. Two monitoring cases require POSIX `fcntl` and could not run here. No native Linux, signed Store installation, remote CI or deployed website test is claimed. |

### What changed

- The public tag workflow could attach legacy Companion 2.1.2-beta.20 to
  Beta 56. It now excludes this tag. Local packaging refuses an unreviewed
  pairing. Development CI explicitly exercises a labelled private build.
  Promotion still requires the public pairing.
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

The [30 December live run](audits/forever-reload-1227/visual-qa10e-recovery.md)
on Forever 1.60.1.71619 used runtime `318797ff` with receipts in `25d0ecb9`.
The [backpack](../tests/compatibility/forever-backpack-release.json) and
[restart](../tests/compatibility/forever-workspace-restart.json) records match
the paired ZIP and EXE. All 306 installed files matched before launch. The
installed check covered 145 providers. The two traces cover the same 17 sessions
with 258 workspace and 318 interaction samples and no recorded blocked actions
or Lua errors. Recovery, native and Prat chat, reload and full restart passed.
The drag fixture invoked real callbacks without testing the physical threshold.

This audit verified those hashes and source fingerprints offline. The previous
run restored the original installation. No new game session was opened. The
shared knowledge project's Forever 71619 offline plan identified 152 relationships
and 11 scenarios. Its partial or missing source reviews for EllesmereUI, Spoken,
Lore Forever and Questie remain limits on coverage. The plan did not run tests.

### Local package identities

The PowerShell 7.6.9 build reproduced the exact tested ZIP. Windows PowerShell
5.1 produced the same 306 payload files with different ZIP bytes. Always use the
recorded archive for this pass. The two documentation-bearing ZIPs have new hashes.

| File in `dist/paired-visual-qa10e-recovery` | SHA-256 |
| --- | --- |
| `Offhand-v2.1.5-beta.56-visual-qa10e-recovery.zip` | `F8A750A03664D0FF78F9F0B02D7B9024511CF2C9BAE38D6B400CB74A182722A9` |
| `Offhand.exe` | `F73E945973A715158C8018942F73AEB8DC9D9A23A684C0E0592156C676697A1E` |
| `Offhand-Companion-v2.1.9-beta.10-visual-qa10e-recovery.zip` | `9A7A912AE709FFA7B3C2C54327AEF879EEDCA2D2EC701E0C4A6E38D2297AB3EE` |
| `Offhand-Complete-v2.1.5-beta.56-visual-qa10e-recovery.zip` | `EEE5CBD04A03E5753F80911A4EC642CED65AF5CBF682768BEFAC78A4347E9A34` |

The tested EXE is unsigned. The validation MSIX used identity
`N4UX.OffhandCompanion.Validation` and version `1.0.0.0`. Its SHA-256 was
`24BFDE9E96232C4A3B8B534DC1B272AE6699EB9B9890CB5BAC831283F25C520D`.
Defender 1.469.40.0 reported no threats in the exact four files and validation
MSIX on 30 December. This result applies only to these bytes.

The site links to [CurseForge Beta 55](https://www.curseforge.com/wow/addons/offhand/files/10521982),
[GitHub Beta 55](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.5-beta.55),
the [Microsoft Store](https://apps.microsoft.com/detail/9PL4PW84Q90W) and
[portable Beta 9](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.9).
The GitHub and Store pages responded. The downloaded portable ZIP and EXE matched
[the recorded digests](COMPANION-NEXT-RELEASE-PREPARATION.md). Direct scripted
requests to CurseForge returned 403. The browser-readable file page identified Beta 55.
