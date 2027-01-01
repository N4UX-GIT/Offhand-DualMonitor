# Visual onboarding on QA10e R2

## Current private candidate

Use `dist/paired-visual-qa10e-loop2`. See the [release checklist](BETA56-READINESS.md)
and [fresh Companion test](audits/forever-reload-1227/visual-qa10e-loop2.md).
On a recognized first span, check the temporary side switch, display clarity
and region labels before reload. The control disappears when WoW loads the
actual Companion layout.

Setup, Windowed Mode, HUD and workspace examples run for 1.25 seconds,
then hold the final frame for the rest of a four-second cycle. Real actions,
timers and notices do not repeat. The website honors reduced motion.
The game setting is under **Appearance → Window colors & motion**.
Verify both modes and that hidden illustrations stop updating. The Help
handbook keeps its setup and recovery actions. The separate Practice card
and replay icons have been removed.

## Earlier workspace feedback

The [follow-up report](audits/forever-reload-1227/visual-qa10e-recovery.md)
covers the recovery placement fix, live drag tests and repeated release checks.

The motion R2 build was `58fd6101` in `dist/visual-qa10e-motion-r2`.
See the [workspace motion report](audits/forever-reload-1227/visual-qa10e-motion-r2.md)
for the six changes, playback settings and regression coverage.

## Step headings and release checks

The previous private build was `aaf0129d` in `dist/visual-qa10e-release-check`.
The add-on now places step counters on their own line with short gold rules.
The [30 December report](audits/forever-reload-1227/visual-qa10e-release-check.md)
covers the guide, practice examples and wizard, both fresh release checks,
the 203 live measurements and SHA-256 hashes for the exact packages.
Cropped examples are in the local build's `qa` directory. Earlier test
results and their outstanding checks below describe the earlier ZIPs.

## Compact controls follow-up

The compact control build was `f38b9499` in `dist/visual-qa10e-compact`.
The original visual build and its results are preserved below. No Companion
code changed. The local complete ZIP uses the same tested Companion binary.

This earlier build used a replay icon and practice tour. The current build
retains the same account setting, `OffhandDB.onboarding.reduceMotion`.

### Checks on 30 December 2026

* The compatibility checker ran 314 Lua suites, six manifests and 291
  runtime files. All 112 Python tests passed, including a separate run of
  the 18 checker tests. Both textures have DXT5 and mipmap coverage.
  The bridge audit passed. Website integrity and 12 Chromium cases passed.
* The installed comparison before staging showed the existing differences
  in ExpandedMap, the 11 locales, Controls, Onboarding, Options, SetupVisuals
  and Wizard. The temporary package included the tour and replay textures.
  The combined installed and package check passed with the two previously
  recorded release scopes still requiring fresh live receipts.
* On Windows with Forever 1.60.1.71619, one isolated English character
  opened the welcome, replayed the example and paused setup. Checked the
  tooltip, checkbox, clickable label, settings search, static preview and
  persistence across a reload. The first search returned “Window colors”.
  Updated the heading and help text, checked that the changed ZIP entries
  were confined to Options and the 11 locales, then reloaded those files.
  The final search returned “Window colors & motion” in Appearance.
* Resumed with motion enabled. Spanned the two selected displays at
  5120 by 1440 with Mainhand on the right. After Reload UI, tested the
  comparison and HUD replay controls. Deferred permanent HUD creation.
  The completion action opened the map on the left. Checked all four Help
  exercises, swapping sides, Back and Done. Toggling reduced motion from
  Appearance retained step four and hid its replay button. M reopened the
  real map on the saved side. Restore Window returned to the original size.
* No visible Lua error occurred. Both test processes exited. Restored the
  original Store Companion, verified all 713 protected files by hash and
  confirmed the game screenshot inventory was unchanged. Released the
  desktop. Cropped UI evidence is in the local build's `qa` directory.
  The earlier release limits still apply. No publication or sign-off.

### Compact controls downloads

The local directory includes `checksums-sha256.txt` for all artifacts.

| File | SHA-256 |
| --- | --- |
| Offhand-v2.1.5-beta.56-visual-qa10e-compact.zip | `BB48D73FE87961D9FAD6B61844C67793C6C3EC1684DCE9D2480DE40D014209D4` |
| Offhand-Complete-v2.1.5-beta.56-visual-qa10e-compact.zip | `9413BB885B0727121928EE60F69BDC74B717B3202449DB43B8796E41CD87DB22` |

## Original visual build

Private candidate for Windows and WoW Forever, 30 December 2026. Started at
`54c0386e` on `codex/visual-onboarding-qa10e-r2`. Runtime code at `7764550a`.
[QA10e R2](ONBOARDING-QA10E.md) describes the existing placement, HUD and
first-map safeguards. Existing version numbers are retained for this private
test. Nothing was published.

## Six phases

| Phase | Change | Verification |
| --- | --- | --- |
| 1. Progress | After the backup notice, the short path keeps Start, Placement and the final calibration task on one three-stage rail. Detailed setup keeps its original checkpoints. | Guide and wizard simulations, including resume and clients with no HUD step. Live confirmation led to HUD on step 3 of 3. |
| 2. Welcome | A sample map moves from Mainhand to Offhand over 0.9 seconds. Replay is optional. Reduce motion saves an account preference and leaves a static illustration. | Tested stop on hide, display changes, repeat layout events and reduced motion. Checked both controls live, including persistence through Reload UI. |
| 3. Placement and HUD | Two views use the same measured screen positions. The crop shows the change from stretching to splitting. The HUD example animates an illustration only. | Tested offset and portrait geometry, invalidation, manual sides, HUD and UI scale paths. Verified the actual left workspace and right game in the live comparison. |
| 4. Guidance and completion | The next-action arrow appears once per change. A temporary teal cue marks the workspace. Map feedback follows successful owner and bounds verification. | Tested recommendation changes, reduced motion, provider changes, saved placements and off-workspace rejection. Verified deferral, first map and reopening with M live. |
| 5. Companion and website | The native preview uses the same atlas and role borders. Windows animation and high-contrast preferences gate the short highlight. The three setup pages share a keyboard-operable example that respects reduced motion. The existing dashboard tutorial and full website demonstration remain available. | 188 preview assertions, 305 selection checks, scaling from 100% to 200%, idle repaint checks, a synthetic two-display swap and 12 browser cases. Checked actual three-display selection and return instructions. |
| 6. Practice | In Help & recovery, choose Practice setup and Try the example. Swap sides, advance or go back, replay, finish or close at any point. The exercise uses sample rectangles. | Simulations assert stable setup method, progress and enabled state. Tested all four steps, Swap sides, Back, Done, replay and Close live. M still opened the map on the real workspace. |

## Reproduction

* Run `lua tests/ux-onboarding-audit.lua`, `lua tests/wizard-autoconfig.lua`
  and `lua tests/onboarding-first-map.lua` for focused checks.
* `python scripts/check-compatibility.py` passed 314 Lua suites, six
  manifests and 291 runtime files. The combined check used the installed
  Forever path, candidate `visual-qa10e` and the final ZIP. It reported 145
  installed providers with none requiring review. The two older package
  receipts still require retesting. The bridge audit checked 185 files in
  148 integration folders and Shared. No provider code changed.
* `python -m unittest discover -s tests -p 'test_*.py'` passed 111 tests
  including the 18 compatibility checker tests and the new atlas check.
* Ran 25 Companion PowerShell suites. These were all the
  `tests/companion-*.ps1` scripts except Store packaging. Forever aim used
  a fresh synthetic fixture directory. The interaction boundary retained
  56 reviewed declarations and rejected all 14 negative cases. The idle
  dashboard showed zero layout, paint, label or preview changes over six
  unchanged polls in each of four test cases.
* A separate disposable Companion build substituted two synthetic 1920 by
  1080 displays at enumeration with temporary preferences. Two real button
  clicks in that simulation changed the stored identity and preview in both
  directions. Disconnecting one disabled Swap and retained the saved identity.
* `node tests/website-integrity.mjs` passed ten pages and 594 local
  references. `python tests/website-setup-tour.py` used local Chromium via
  Playwright at widths 320, 390, 768 and 1440. Also checked the existing
  downloads, method chooser and in-page navigation. No website deployment.
* Rebuild the shared atlas from the repository root with
  `powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/build-setup-art.ps1`.
  This uses System.Drawing and Python with Pillow 12. The committed PNG is
  used by the website and embedded by `Companion/build.bat`. The add-on
  loads the committed BLP. Neither runtime needs Python or a network fetch.

## Live evidence and limits

Windows, Forever 1.60.1.71619, one existing character with a temporary
clean profile. The physical desk had three displays. Two 2560 by 1440
screens were selected, with Mainhand on the right. Swap was disabled as
expected on this desk. The earlier installed build differed in ExpandedMap,
the locale files, Controls, Onboarding, Options, SetupVisuals and Wizard.
The temporary installation also introduced Media/SetupTour.blp.

The first run exposed a noisy BGRA texture. Restored the fixture, encoded
DXT5 mipmaps like the Offhand logo and restarted. In the corrected run,
acknowledged the original layout backup, checked Replay and Reduce motion,
chose Use Companion, Span WoW Now and Confirm span. Verified the return
guidance, reloaded at 5120 by 1440, re-enabled motion, confirmed the
measured split and deferred creating a real HUD. Open map on Offhand
placed the entire stock map and its title bar on the left.

In Help the initial exercise hid its illustration. After showing it
explicitly, step two exposed a separate paragraph height issue. Verified
that only UI/SetupVisuals.lua differed between each successive test ZIP.
Reloaded each change in the same isolated session. Checked the deferred HUD
prompt, all four corrected example pages, map persistence and Restore Window
on the final code. The earlier welcome-to-completion sequence was run before
these Help and text measurement fixes. No visible Lua error in the exercised
flow. No separate Lua log was available.

Closed the test processes, restored the Store Companion and verified all
713 protected files by hash. Restored the original screenshot inventory and
released the desktop reservation. The local QA folder contains cropped
panels without chat. Those images are excluded from the archives.

This is an onboarding check. No HUD creation, provider import, OpenMap
interaction, physical two-screen swap, second character, combat, controller,
non-English live game, mixed-DPI desktop, manual or FancyZones completion,
or other live client was claimed. No usability conversion data was collected.
Before release, rerun the [Forever release pass](COMPATIBILITY.md#forever-release-pass),
including backpack and workspace restart, against the final package and
require fresh live receipts. Historical hashes were left unchanged.

## Local QA artifacts

Under `dist/visual-qa10e`, the add-on ZIP was produced by
`./package.ps1 -Version 2.1.5-beta.56 -AddonOnly -CandidateId visual-qa10e`.
The portable app was built with `Companion/build.bat` to a separate output
path. The Complete and portable archives were verified against their inputs.
Use `checksums-sha256.txt` for all four hashes.

| File | SHA-256 |
| --- | --- |
| Offhand-v2.1.5-beta.56-visual-qa10e.zip | `9DFC48B73D2F086E42A0C0E3509867632FC57D81AE8B3CED397C8886BF66A81B` |
| Offhand.exe | `C94144B4C7589963DA98AC64F26A20ADA904789AB360C097556AF4CD060CEEE4` |
| Offhand-Companion-v2.1.9-beta.10-visual-qa10e.zip | `A7B09F52F81314629F5AB0EC272106223AF3853690BBADC42BFFB1E33EC51055` |
| Offhand-Complete-v2.1.5-beta.56-visual-qa10e.zip | `E82E5D31FF388E1F18B4DA92F88FB7E5D28AFF4F03A1B2FFB63814A8AC4F55CA` |
