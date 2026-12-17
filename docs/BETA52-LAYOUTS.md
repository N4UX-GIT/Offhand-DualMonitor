# Offhand Layouts private test

The public Beta 51 wizard already creates the Mainhand HUD when the player
chooses **Create Mainhand HUD Layout**. Its optional library is Forever only.
The private `layouts52-05` package uses the Beta 51 version for testing.
It adds the library to Retail keyboard and mouse and tests automatic pairing
on Retail and Forever.

## Expected behavior

1. Begin with a clean, saved Blizzard HUD on one screen. The first-run guide
   captures its export before calibration, even while the viewport is disabled.
   It retains that first measurement across placement pages and UI reloads.
2. Span the game and confirm placement. Choose **Create Mainhand HUD Layout**.
   After successful wizard creation, check **Edit Mode → Layout → Offhand Layouts**
   for **One screen** and **Two screens**. Each copy is linked to the corresponding
   display mode for this character, input style and Offhand settings profile.
   Pairing itself uses no additional Blizzard slot.
3. Restore the window. Confirm **Apply** and reload if prompted. The first
   library load needs a free character slot. Save a distinctive HUD edit.
   Span again, confirm the other copy and check that edit stayed on one screen.
   Repeat with a reload immediately after each resize. Check the working slot
   is reused and the original Blizzard layouts remain available.
4. Check cancellation and a full character slot list. Verify no native slot
   is overwritten. Repeat on an existing profile with manual links, and with
   setup skipped or started already spanned. No automatic migration is expected.

Automatic pairing requires both validated exports and an empty library.
An ambiguous Companion window measurement can prevent capture. Existing
setups retain the manual save and link controls. The library does not switch
third-party addon profiles.

## Evidence on 16 December 2026

- The local knowledge project lacked a build-pinned API result. The
  [Retail 12.1.7 Edit Mode source](https://github.com/Gethe/wow-ui-source/blob/12.1.7/Interface/AddOns/Blizzard_EditMode/Shared/EditModeManager.lua#L1018-L1020)
  places presets ahead of the custom rows. The library reads the Retail preset
  count at runtime. Forever retains its existing three-preset check.
- During a partial live test on Retail 12.1.7.71423, Companion Beta 7,
  the initial private build skipped capture because the viewport was disabled.
  After a local correction the staged export persisted through reload.
  Retail reported three presets, four custom layouts and active ID 1.
  The requested 4000 × 2560 span reported 2100 × 1339 and a topology
  mismatch. Placement did not complete. The original installation and saved
  settings were restored. The final capture guards were added after this run.
- On Retail 12.1.7.71423 with Companion Beta 7 and `layouts52-02`, the
  first-run guide captured Modern at 2114 × 1353. A local QA helper invoked
  the guide and wizard controls in game. With a stable 4000 × 2560 span,
  the wizard created an account layout and linked **One screen** and
  **Two screens** without consuming a character slot. The active export
  matched **Two screens** after reload. The wizard recorded a partial fit
  with 13 systems skipped. Visual placement still needs review.
- **Restore Window** offered **One screen** again after a reload. Clicking
  **Apply** used one character slot and the resulting export matched the
  original Modern HUD. A second warning about the old span competed with
  the offer. Candidate `layouts52-03` suppresses that warning for an active
  or offered single-screen link. Both cases passed in the repeat below.
- Repeated attempts to span again briefly reported 4000 × 2560 in Companion
  before Retail returned to 2114 × 1353. Companion reported that the span
  did not remain valid. Offhand retained **One screen** during those failures.
- After backing up both test exports, the QA helper selected Modern and
  removed only the two matching test rows. The other four custom exports
  were unchanged. Reload confirmed Modern and zero character slots in use.
  The previous addon and saved settings were restored and the helper removed.
- Candidate `layouts52-03` matched the temporary Retail installation and
  passed 281 Lua suites and 18 checker tests. ZIP SHA-256
  `1F850B7E36E5AED7A5A081C4417F2D714C8BDF0A049614B58F89312874835176`.
  Simulations do not establish live combat or protected UI behavior.

## Retail span investigation and repeat

On 16 December, the 10:34 to 10:58 Retail session recorded ten failed
Direct3D 12 texture allocations (`0x8007000E`) in `Logs/gx.log`. Each led
to a graphics restart for `DeviceRecovery`. Within 502 to 909 ms of each
failure, Windows recorded System event 2004 from
`Microsoft-Windows-Resource-Exhaustion-Detector`. Remaining system commit
at those events was only 160 to 251 MiB. The immediate failure was consistent
with Windows running out of committed memory. The log did not establish
that the GPU had exhausted its dedicated memory.

After closing accumulated background capture processes, we launched the
same Retail 12.1.7.71423 client with the same graphics settings and Companion
Beta 7. From 11:06 to 11:18, all three spans and restores succeeded without
a graphics restart or low-memory event. The lowest sampled commit headroom
was 5,990 MiB across 666 samples. This was a fresh process, so the test
cannot isolate the contribution of any single background application.

### Observed on layouts52-03

- From Modern, a separate test addon sampled the UI and activated the
  first-run guide and wizard controls. The wizard created both links.
  Before calibration the entire canvas rendered the world. After confirmation
  the world occupied the right monitor. The first span held for over six minutes.
- On the 4000 × 2560 canvas, measured from the bottom left, WorldFrame
  started at (1440, 6) and measured 2560 × 1440. The 6 px offset matches
  the monitors' bottom edges. The main action bar centered at x = 2720.
  The World Map covered x = 258 to 1331 inside the 1440 px portrait display.
- After each resize the prior HUD stayed visible until **Apply**. Reloading
  before accepting offered the matching copy in both directions without a
  second topology warning. The helper clicked the visible **Apply** button.
  Both copies used character row 9 after the first load. Each export matched
  after reload. The restored window measured 2114 × 1353.
- In Blizzard Edit Mode we changed the single-screen minimap from 100% to
  90% and saved. The two-screen export remained byte-for-byte identical.
  Applying it restored its 260 px minimap. Returning to one screen restored
  the edited 201 px minimap, down from 223 px, including after reload.
- The original Modern preset and four custom layouts were restored. Both
  test exports were backed up and only matching test rows removed. The
  client closed normally, the QA helper was removed and the original addon
  and four saved settings files were restored. No blocked addon action was
  recorded. BugSack showed an unrelated missing ElvUI dependency for
  MerathilisUI. The wizard reported 13 skipped systems, so this verifies
  the measured frames only.

For a similar report, preserve the affected session's `Logs/gx.log` before
relaunch. Compare failures with event 2004 and its `SystemCommitLimit`
minus `SystemCommitCharge`. Check the settled in-game dimensions separately.
On this build the graphics log printed the preceding size during a resize.

## Private candidate layouts52-04

A reload before the resize callback can offer the linked HUD on Forever
as well as Retail. The switch still requires confirmation. If loading needs
a free character slot, the first observation or a change of screen mode
reports a full list once. An active generated HUD can stay in use without
a spare slot. Existing links are preserved.

Automated tests cover both clients, reload and cancellation, full slots,
skipped setup and links created during setup. DefaultUI++ fitting now
recognizes three reviewed versions and offers a top info bar adjustment
when Mainhand is shorter. See [the DPP notes](DPP-UPDATES.md). Source
replays and simulated geometry alone do not establish live compatibility.

## Forever mixed-height check on 16–17 December 2026

On Forever 1.60.1.71427, Companion Beta 8 portable and stock DefaultUI++
0.8.4, the left workspace was 1440 × 2560. The right Mainhand was
2560 × 1440 at (1440, 6) in bottom-left canvas coordinates. Companion
confirmed the span. The gameplay area and HUD preview were on Mainhand.
The linked Blizzard layout was offered on span, reload and return to one
screen. These offers were cancelled to isolate DefaultUI++.

1. With the existing Centered profile, the minimap and info bar were
   outside Mainhand. On `layouts52-04`, open `/oh dpp preview`, choose
   **Fit HUD to Mainhand**, review and activate the copy. The player frame,
   bottom action bars and top info bar were visible after reload. The
   preview omitted the minimap.
2. Temporary Offhand diagnostics measured the map's centered parent at
   1.000109 × 1.000109 UI units. The exact size check rejected it. The
   diagnostic was removed before retesting.
3. Checked the installed files against `layouts52-05` (commit `09a842c5`,
   ZIP SHA-256 `34fcb0c5eb6cb6901239abbd7739f825fb23b98d8d9b51f4a05e77c61b68c32f`).
   After reload the new preview proposed just the minimap. Review and
   activate a second copy. The minimap, zone label and clock appeared
   at the upper right and remained there after another reload. BugSack
   displayed zero. No current taint log was available.
4. **Restore Window** returned WoW to the original window size. The
   two-screen DPP copy left frames outside that window. Select the original
   one-screen profile in DPP when switching back. Offhand does not change
   it automatically. After normal exit the original addon, DPP profile,
   Offhand settings, layout files and Companion preferences were restored
   from verified backups. No DPP source changes were made.

## Combined Forever run on 17 December 2026

Used the same `layouts52-05` ZIP and displays listed above with the
portable Companion Beta 8. A separate local test addon measured visible
frame rectangles, invoked the Baganator close button and recorded layout
IDs at reload. It is outside the release ZIP.

- **Backpack**. Enabled Baganator 874 for the test character while the
  combined Blizzard bag was open on Offhand with the merchant closed.
  After reload only Baganator was visible there before any bag input.
  Pressing **B** with keep-open enabled preserved its rectangle. Closing
  via its X and reloading kept it closed. **B** opened it again on Offhand.
  See the [backpack measurements](../tests/compatibility/forever-backpack-release.json).
- **Full restart**. Closed the DefaultUI++ Character pane, quit Forever and
  relaunched the same character. Left the one-screen offer pending and
  spanned in game. OpenMap with its quest log and Baganator matched their
  pre-exit rectangles before choosing **Apply**. Detached Chattynator
  differed by less than 0.001 pixel. Applying the existing Mainhand link
  changed the active layout from 5 to 9. After reload it remained 9 and
  **C** reopened Character at its original position. See the
  [restart measurements](../tests/compatibility/forever-workspace-restart.json).
- **Single import**. On stock DefaultUI++ 0.8.4, `/oh dpp preview` proposed
  11 changes to the original Centered profile, including the minimap and
  estimated info bar. Created one new copy. After reload, the minimap
  was at the upper right, info bar at the top, player frame fully in view
  and main bar at the bottom edge of Mainhand. BugSack showed zero.
  Hidden frames were included in the proposal but not visually verified.
- **One screen**. After **Restore Window**, the two-screen copy left the
  minimap and info bar outside the window and clipped the player frame.
  Cancelled the linked Blizzard layout offer. In `/dpp` → **Profiles** →
  **Current profile**, selecting the original profile brought all three
  back immediately. This did not establish that the original profile
  places every action bar inside the window. The two-screen copy and
  Blizzard layout are separate choices.

After normal exit, removed the temporary helper and its data from the
client. Verified the original 297 Offhand files, 65 saved settings files
and Companion preferences against the backups. The installed candidate
and ZIP passed `--require-fresh-live` before restoration.

## Forever first-run pairing and full slots on 17 December 2026

Used `layouts52-05`, Forever 1.60.1.71427 and Companion Beta 8 with the
same portrait-left and landscape-right monitors. We isolated Offhand's
saved settings and disabled DefaultUI++ for the character. A temporary
test addon operated the guide and wizard buttons and compared exports
from Blizzard's layout API. It started with three presets, one account
layout and four character layouts. A custom character HUD was active.

1. An old Companion span on disk produced `MISMATCH` on one screen.
   Loading the packaged empty bridge and resuming at placement still
   required exact geometry. Neither case captured a starting HUD.
   With the packaged bridge still in place, `/oh guide restart` on one
   screen captured the original export. Restarting alone with the old
   bridge still present was not tested.
2. After **Span WoW Now**, a UI reload and placement confirmation, the
   wizard used the last character slot for Mainhand. **One screen**
   matched the initial export and **Two screens** matched the new HUD
   exactly. Both keyboard links survived reload. The right monitor showed
   the minimap at the upper right and the main bar at the bottom.
3. **Restore Window** reported the need for a free character slot in
   chat. The popup offered Modern, reload or keeping the current HUD.
   **Keep Current Layout** left both copies intact. After reload the
   fallback appeared again. All five original custom exports still
   matched and the library had allocated no working slot.

**Cleanup precaution.** Selecting the original HUD preserved all exports.
Calling Blizzard's `EditModeManagerFrame:DeleteLayout` on the inactive
test row then changed the active HUD's exported coordinates on one
screen. Back up the active HUD before native cleanup. We restored the
affected systems from the verified original export. After reload and
at exit the active ID, five names, types and exports matched the baseline.
We removed the helper, restored the addon and settings from the verified
backups and confirmed DefaultUI++ was enabled again.

## Forever linked HUD round trip on 17 December 2026

Retested `layouts52-05` on Forever 1.60.1.71427 with Companion Beta 8,
DefaultUI++ enabled and existing keyboard links to two different HUDs
and panel presets. A temporary test addon compared Blizzard exports and
clicked the visible **Apply** button only for the matching linked copy.
The client returned three presets, one account row and four character
rows. The remembered library row was missing. Active ID 5 already
matched the two-screen export.

1. At 2114 × 1353 the old span data reported `MISMATCH`. The existing
   one-screen link was offered. ID 5 stayed active until **Apply** created
   the working row at ID 9. Its export matched the one-screen copy after
   `/reload`.
2. **Span WoW Now** settled at 4000 × 2560 with `READY`. The one-screen
   copy stayed active until **Apply**. ID 9 then matched the two-screen
   copy, including after reload.
3. **Restore Window** returned to 2114 × 1353. Reloading before **Apply**
   offered the one-screen copy again and kept the two-screen export.
   Accepting and reloading restored the one-screen export in ID 9.
   The requests named the respective panel presets. This check compared
   HUD exports only, without measuring individual addon frames.

All 41 samples matched the five original names, types and exports and both
linked copies. For cleanup the helper selected ID 5 and verified the
inactive test row against the saved export. It removed only that row from
a copy of the native list using `C_EditMode.SaveLayouts` followed by
`C_EditMode.OnLayoutDeleted(9)`. After reload and at exit, ID 5 and
all originals still matched. This was a test procedure outside Offhand.
We closed the client and Companion, removed the helper and verified the
original 297 addon files, 65 settings files and Companion preferences.
The graphics log showed no allocation failure with code `0x8007000E`
or device recovery during the test. No current taint log was available.

## Forever HUD deferral at capacity on 17 December 2026

On Forever 1.60.1.71427 we used `layouts52-05`, Companion Beta 8 and
isolated Offhand settings with DefaultUI++ disabled. The guide captured
the original HUD at 2114 × 1353. A temporary helper filled the fifth
character slot with a verified duplicate before advancing the guide.
A client restart interrupted placement. The guide resumed with the same
export, but the duplicate was absent. We recreated it and verified five
occupied character slots after spanning to 4000 × 2560 and reloading.

**Create Mainhand HUD Layout** showed **Make room in Blizzard Edit Mode**.
**Back to HUD setup** retained the staged HUD. Choosing to skip kept setup
incomplete until **Finish Anyway**. The wizard then cleared the staged
export, completed workspace setup and left HUD setup pending. The character
HUD reminder appeared after reload. No generated HUD, paired copies,
display links or working slot appeared.

**Restore Window** returned to 2114 × 1353 and offered the one-screen
fallback. We removed only the matching duplicate. After reload, four
character slots were occupied again. All 45 samples matched the original
active ID and all five original custom layout names, types and exports.
We removed the helper and verified the 297 original addon files,
65 settings files and Companion preferences against the backups.

The automated tests also cover backing out of the capacity warning and
confirming deferral. In the Retail and Forever simulations we saved
distinct edits to both copies, reloaded before each switch and checked
that both edits survived reuse of the same slot.

## Before release

The combined backpack and restart checks above cover this private ZIP.
Repeat the [Forever release pass](COMPATIBILITY.md#forever-release-pass)
if the ZIP or relevant sources change. On Forever, repeat first-run setup
with at least two character slots free to check the first load of an
automatically paired HUD and independent edits in both directions.
The capacity run filled the last slot after capture. A first login
with all slots already occupied remains untested. Test other DefaultUI++ layouts and versions
before extending the Centered result to them. Combat, controller, taint
and reporter acceptance remain separate. There was no current taint log.
