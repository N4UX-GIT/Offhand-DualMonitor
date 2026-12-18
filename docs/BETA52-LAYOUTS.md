# Offhand Layouts Beta 52 verification

## Stock DPP follow-up on Forever 1.60.1.71542

Local working tree, DPP 0.8.5, keyboard and mouse, no custom Edit Mode
rows. Used a private measurement addon on a druid out of combat. The
first pass exposed missing context for hidden units. DPP then reset the
band or grid after some immediate placements. Repeated with the corrected
context and a coalesced delayed check. Companion 2.1.9-beta.8 supplied a
4000 × 2560 canvas with a 2560 × 1440 Mainhand at (1440, 6) from bottom left.

The helper invoked DPP's TryPack and EndTry with discard for Classic,
Centered, Bottom, Side, Focused and Compact. With no extra corrective call
from the helper, each preview placed the main band center at x=2720 and
the lowest measured artwork edge at y=6 to within one pixel. The player
and raid rectangles stayed inside Mainhand. Centered stayed aligned after
reload. Restore Window returned the center to x=1057 within one pixel,
with zero bottom gap on a 2114 × 1353 client. All three characters showed
zero custom layouts. Removed the helper and reset the test settings.

This exercise covers the live preview API. It does not establish mouse
hover timing, committed profile reloads for each preset, combat behavior
or the complete release pass.

The public Beta 51 wizard already creates the Mainhand HUD when the player
chooses **Create Mainhand HUD Layout**. Its optional library is Forever only.
Beta 52 adds the library to Retail keyboard and mouse and supports automatic
pairing on Retail and Forever. Earlier private builds through `layouts52-07`
carried the Beta 51 version. The final package checks below use Beta 52.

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
  See the [backpack measurements](../tests/compatibility/forever-backpack-release-layouts52-05.json).
- **Full restart**. Closed the DefaultUI++ Character pane, quit Forever and
  relaunched the same character. Left the one-screen offer pending and
  spanned in game. OpenMap with its quest log and Baganator matched their
  pre-exit rectangles before choosing **Apply**. Detached Chattynator
  differed by less than 0.001 pixel. Applying the existing Mainhand link
  changed the active layout from 5 to 9. After reload it remained 9 and
  **C** reopened Character at its original position. See the
  [restart measurements](../tests/compatibility/forever-workspace-restart-layouts52-05-0819.json).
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

## Forever restart after provider updates, 17 December 2026

Retested the private `layouts52-05` ZIP on Forever 1.60.1.71427 with portable
Companion 2.1.9-beta.8, OpenMap 0.8.19.1, Baganator 874, Syndicator 295,
Chattynator 250 and DefaultUI++ 0.8.5. Companion warned on a manual attempt
with 2.74 GiB of remaining Windows commit capacity. We cancelled that attempt. After Opera exited,
the same check permitted the span. The first client had no loaded display
layout and showed a misplaced HUD until `/reload`. Both subsequent launches
recognized the saved layout after an in-world span without a reload.

The [new restart measurements](../tests/compatibility/forever-workspace-restart-layouts52-05.json)
cover the 1440 x 2560 left workspace and 2560 x 1440 right Mainhand.
A separate local probe recorded visible frame rectangles with the HUD offer
pending. On both fresh launches the map and backpack returned to the same
rectangles before any panel input. OpenMap kept 816 UI units for the map
and 333 for the quest pane. Character stayed closed until reopened with
**C** and then matched its original rectangle. Across the restarts, an
extra restore/span cycle and a spanned reload, the largest measured change
in any visible panel coordinate or dimension was under 0.001 physical pixel,
including the detached chat anchor. Character stayed closed on reload.
The installed package comparison and both live evidence checks passed.

The player unit frame crossed the left edge of Mainhand while the linked
HUD offer was pending. This run did not apply the link or import a fitted
DPP profile. Recheck that edge separately with the Centered profile on 0.8.5.
No new taint log was available.

In a separate one-screen control, the map body shrank from 1004 to 702 UI
units after toggling the quest pane with widening off, both with Offhand
installed and with its folder removed. The saved off-screen position and
1149-unit width had reset on opening. The cause of the 702-unit width
remains open. Repeat with a clean OpenMap profile and an on-screen anchor
before attributing the change to a particular addon.

## Retail first restore on 17 December 2026

On Retail 12.1.7.71423 with Companion 2.1.9-beta.8 and fresh Offhand
settings, we reproduced a missed first switch on `layouts52-05`. Leaving
**Offhand workspace ready** open during **Restore Window** blocked the
linked offer. Retail selected the original preset and showed a display
mismatch warning. Later restores worked once the message was gone.

The `layouts52-06` ZIP (SHA-256
`887b338058ca1bdab036a1b558e8e02f7c0cb3361ddfe3b82083e5e6338d7cc2`)
matched the installed candidate. Its display handler dismisses the obsolete
workspace tip when offering the linked one-screen layout. A Lua regression
failed before the change and passed afterward for both simulated clients.

In a second Retail session, a separate QA addon recorded the active
Blizzard export and invoked the guide and Apply controls on keypress.
Companion resized the actual game window. With the tip still open, the
first restore offered **One screen** and left the wizard HUD active until
confirmation. The first Apply created one character working slot. Returning
to **Two screens** reused it. Both exports matched after reload and a second
restore loaded **One screen** again. The spanned WorldFrame measured
2560 × 1440 at (1440, 6) on a 4000 × 2560 canvas, matching Companion.
The restored window measured 2114 × 1353.

All four existing account layouts retained their names, types and exports
across 54 samples. We selected the starting preset, removed only the two
test rows and verified the original addon and settings files by hash.
BugGrabber reported missing ElvUI and a dependent plugin in this setup.
This run covers the native HUD, outside combat. It does not test ElvUI.

## Windows commit headroom during Retail spans

On this PC with Opera open, 730 system samples at roughly one-second
intervals covered three manual spans on `layouts52-05`. The Windows
commit limit was 44,692 MiB. All three spans succeeded without a memory
warning. The minimum is the lowest sample in the first 16 readings after
the resize. Shorter spikes can fall between readings.

| Span | Immediately before (MiB) | Minimum (MiB) | Drop (MiB) |
| --- | ---: | ---: | ---: |
| First setup | 5,498 | 4,206 | 1,292 |
| Return to span | 4,975 | 3,595 | 1,380 |
| Linked HUD | 5,043 | 2,430 | 2,613 |

These are system-wide changes. They cannot isolate WoW's cost or predict
warning frequency across users. Browser playback and tab count were
uncontrolled. Keep the provisional manual warning below 4 GiB and automatic
pause below 2 GiB. A repeat of the largest drop from a 2.74 GiB starting
point would leave about 190 MiB. That is a risk estimate, not a failed test.

## Provider replays on 17 December 2026

The published OpenMap 0.8.19.1 check and all eight window replays passed.
The [0.8.19.1 window source](https://github.com/openmap-world/openmap/blob/1d70890763aa555546198888dfd4add5400a4cae/OpenMap/Map/Window.lua)
matched the 0.8.19 digest. The updated replay checks both width settings.
DaylightUI 3.0.2 passed four simulated spans. Compared with 3.0.1,
Profiles and the exercised Extra Abilities block are unchanged after
newline normalization. The [repeat driver](https://github.com/dayightt/DaylightUI/blob/c183343e6965be9ca9e8c519862bb9f362a9a168/Core.lua#L605-L645)
handles held controls in Movers and Pad. The simulation does not exercise
those controls or live preset switching. The separate DPP 0.8.5 and
ElvUI 16.04 import simulations passed.

## Forever combined retest on layouts52-06

On 17 December, the installed ZIP matched Forever 1.60.1.71427 and
passed the two required [compatibility checks](COMPATIBILITY.md#forever-release-pass).
The first span had no saved topology and needed a UI reload. Baganator
874 replaced Blizzard's visible combined bag before any bag input.
With keep-open enabled, B preserved its rectangle. Closing the bag with
its X persisted across reload. B reopened it on the portrait display.
See the [backpack measurements](../tests/compatibility/forever-backpack-release-layouts52-06.json).

After restoring the window, quitting completely and manually spanning
again, the map, Baganator and detached chat returned before panel input.
The DPP Character window stayed closed until reopened with C. It stayed
closed across a second reload. All four rectangles were within 0.001
physical pixel of their pre-restart measurements. The HUD offer remained
pending. This measures the Character window, not the player frame.
See the [restart results](../tests/compatibility/forever-workspace-restart-layouts52-06.json).

### Forever logout investigation

After restoring one screen with an Alternate HUD offer still pending,
BugGrabber recorded one blocked `CancelLogout()` attributed to Offhand.
The countdown reached character selection. The recorded dialog was
`StaticPopup1`, `CAMP`, `timeleft=0`. The [71427 timeout handler](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_StaticPopup/StaticPopup.lua#L481-L492)
invokes [CAMP's cancellation callback](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_StaticPopup_Game/GameDialogDefs.lua#L245-L258)
on timeout. The stack does not identify the first insecure write. No
current taint log was available. The earlier geometry checks still stand.

On 18 December Battle.net and the installed executable reported Forever
1.60.1.71542. The CurseForge inventory still listed 71427. Each trial
used a fresh client, matching copies of the original account files, the
installed addon mix, Companion Beta 8, keyboard input and level 2 taint
logging. At Raven Hill Cemetery, close the news panel, leave the linked
single-screen HUD offer pending on login and run `/logout`.

* **layouts52-06** reached selection after 20 seconds. Both the taint
  log and BugGrabber recorded the blocked CancelLogout. No span, reload
  or Restore Window was needed. The first relevant log line pointed at
  [the countdown check](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_StaticPopup/StaticPopup.lua#L481-L492).
* **logout52-owned** changed only the automatic display offer's host and
  candidate labels. It reached selection with no matching block in either
  log. Its Apply and Cancel buttons remained visible below the countdown.
  The comparison implicates the shared popup path. It does not identify
  the first insecure write or rule out interactions with other addons.
* **layouts52-07** uses Offhand's own card for this Forever offer. On
  71542, the timer expired normally. On the next login, starting logout
  dismissed the offer and left only Blizzard's Cancel button. Clicking
  Cancel kept the character in the world past the 20-second deadline.
  Escape then opened the game menu. Neither the level 2 log nor BugGrabber
  recorded a CancelLogout block. This covers the installed addon mix
  with a pending offer on one screen. Other prompts and Retail retain
  their previous routing.

## Forever combined retest on layouts52-07

On 18 December, the strict check matched the installed addon and both
live records to the private ZIP on Forever 1.60.1.71542. Its SHA-256 is
`d57edcdac5b9e6b0d2c03b0f1dc285b569209ec9e4da1ff2cdba8bde3a42a7ec`.
All 281 Lua suites and 63 Python tests passed.

* [Backpack](../tests/compatibility/forever-backpack-release-layouts52-07.json) passed
  the native handoff to Baganator 874, keep-open with B, closing across
  reload and reopening with B.
* [Workspace restart](../tests/compatibility/forever-workspace-restart-layouts52-07.json)
  used portable Companion Beta 8 with the portrait display on the left.
  The initial span needed a reload. After a full restart, the next manual
  span restored OpenMap 0.8.19.1 with its quest pane, Baganator and
  detached Chattynator without input. Character stayed closed until C
  reopened it. All four rectangles matched within 0.001 physical pixel.
  Character stayed closed after closing it again and reloading.
* After Restore Window, both `/quit` and `/logout` dismissed the pending
  single-screen offer. The first client exited and the second reached
  selection. Neither run added a BugGrabber message or a blocked action
  in the level 2 log.

With the linked HUD still pending, the DefaultUI++ 0.8.5 player frame
was clipped at the left edge of Mainhand and the action bar sat above
the bottom edge. The fitted profile comparison below isolates both symptoms.

## Forever paired HUD edits on 18 December 2026

Tested `layouts52-07` on Forever 1.60.1.71542 with portable Companion
Beta 8, a portrait monitor on the left and the shorter Mainhand on
the right. A temporary helper operated the guide, wizard and Apply
buttons outside combat. The character started on preset 1 with one
account layout and all five character slots free.

1. With packaged display files the guide captured the starting export.
   After spanning, reloading and confirming placement, **Create Mainhand
   HUD Layout** created character row 1 (ID 5). The two linked copies
   matched the starting and generated exports respectively.
2. **Restore Window** replaced the workspace tip with a one-screen offer.
   **Apply** created the working row (ID 6). A helper moved the player frame
   17 units right and clicked Blizzard's Edit Mode Save button. Only the
   one-screen export changed. After spanning and applying, the original
   two-screen export loaded in ID 6. A second edit of 33 units changed
   only the two-screen export.
3. Restoring and spanning again, applying and reloading each time, matched
   the corresponding edited exports byte for byte. The original account
   row was unchanged. Both switches reused ID 6. This exercises saving,
   not mouse dragging or controller input.

## Forever capacity check on 18 December 2026

Three full restarts brought back only two test rows even though five
were visible before exit. The cause is unresolved. For a separate
UI reload check the helper cleared the test character's staged library
before reloading on guide page 1 with all five slots already occupied.
Offhand captured a fresh starting HUD. After spanning, reloading and
confirming placement, **Create Mainhand HUD Layout** returned `maximum`.
The wizard stayed on step 5 with the staged export. No generated row,
pair or working slot appeared. All six custom names, types and exports
matched the pre-reload snapshot. After cleanup and reload the original
preset and sole account row remained, with zero character rows.

An earlier helper-only logout call was blocked and removed. The later
run used the game's own exit command. The helper is outside the ZIP.

## DefaultUI++ Centered on 18 December 2026

On the same Forever build and span with the usual addon mix, the existing
DefaultUI++ 0.8.5 Centered profile clipped the player frame and left roughly
28 pixels below the action bar. A temporary helper opened the fitted HUD
preview and exercised **Review profile import** and **Create and activate**
with 11 changes. After reload, the active profile was the new copy. The
player frame was fully inside the shorter display, the action bar was
centered against its bottom edge, the info bar was at the top center and
the minimap was at the upper right. The separate Blizzard HUD offer was
still pending. Changing Offhand Layouts alone does not switch this profile.

No DefaultUI++ files were patched. After normal logout and closing the
client, the original account and addon trees and both configuration files
matched their backups. The test helper was removed.

## Beta 52 RC2 on 18 December 2026

On Forever 1.60.1.71542, RC1 let a linked HUD prompt cover What's New.
RC2 defers the guide until the choice closes. On the 4000 × 2560 span,
Escape dismissed the offer and revealed page 1 of 5. Restoring the window
gave the single-screen offer priority again. With that offer pending,
`/quit` exited the first client and `/logout` left the second client's
countdown clear through character selection. The level 2 log recorded
Blizzard reading OffhandGamepadSafePopup during Escape. Neither session
logged a blocked action or added a BugGrabber message.

Tested the addon ZIP with SHA-256
`165ab850414d0503dc7dddf38701ad66ee664dd538e89b8db307e03958316244`
and portable Companion Beta 8. The first span needed a UI reload to
pick up the display information. The [backpack checks](../tests/compatibility/forever-backpack-release.json)
passed with Baganator 874. After a [full restart](../tests/compatibility/forever-workspace-restart.json),
selecting the new client and spanning again restored OpenMap 0.8.19.1
with its quest pane, Baganator and detached chat without another reload.
Character stayed closed until C and stayed closed across reload after
the second close. All four rectangles matched within 0.001 physical pixel.
These checks used the original DefaultUI++ profile. The fitted profile
and first-run checks above were on earlier builds.

The strict compatibility check matched both records, the ZIP and the
installed files. All 281 Lua suites, 63 Python tests and reviewed OpenMap
replays passed. After reselecting the original character and exiting the
test client, we removed the QA helper and restored 588 account files,
297 addon files and both configuration files. Their hashes matched the
backups. We reopened the original Store Companion Beta 7.

## Full restart control on 18 December 2026

On Forever 1.60.1.71542 a second character started with four persistent
character layouts and one account layout. We compared the names, types
and native exports from `C_EditMode.GetLayouts()` on one screen. The Store
Companion Beta 7 stayed open with automatic spanning off.

| Fifth character layout | At logout | After a full restart |
| --- | --- | --- |
| Native API via a temporary helper with RC2 enabled | 5/5 | 4/5 on guide page 1 |
| Blizzard New Layout with RC2 enabled | 5/5 | 4/5 on guide page 1 |
| Blizzard New Layout with Offhand and the writing helper disabled for both sessions | 5/5 | 4/5 after the character layouts loaded |

Both New Layout saves changed coordinates in the previously active
layout. All six custom exports matched across those two saves. After
each restart the original five exports and selection matched the baseline
again. In the disabled control, only the account row was available at
`PLAYER_ENTERING_WORLD`. Three seconds later the four character rows
were present and remained unchanged through logout.

The missing fifth row reproduced without the Offhand addon. The cause is
unknown. The first-run wizard still needs a character that independently
retains five character layouts across a full restart to test this case.

## Corrected Combat Text control and character login

The temporary addon filter disabled Blizzard_CombatText while the account
had floating combat text enabled. Both BugGrabber counters reached six,
including the runs without Offhand. Future reduced-addon runs must preserve
the original Blizzard module states and check for unlisted addons that WoW
can enable on first load.

Build 71542 registers floating combat text before spell alert opacity.
With no CombatText_LoadUI bootstrap, the settings watcher calls a missing
function. Registration stops before opacity is set up, so the overlay
receives nil when settings finish loading. This is a source-based diagnosis.
With the Blizzard modules preserved, RC2 reported a callable loader and
opacity 0.65 after entering the world. BugGrabber stayed at 125 records
with neither error across login, UI reload and another character login.

In that run a temporary helper added a fifth character layout. It survived
UI reload and was in the 13,312-byte character cache after normal logout.
Logging back into the same character in the same process moved that file
to the backup and restored the previous 10,636-byte cache. Both file
hashes matched their corresponding snapshots. After three seconds the
four original character exports and one account export matched, with the
original selected. This isolates the transition to character login. It
does not tell us why the client used older data or establish a server limit.
We removed both helpers, restored the original selection and verified
588 account files, 297 addon files and both configuration files.

## Additional capacity regression

The [Mainhand test](../tests/mainhand-placement.lua) starts Forever setup
with no Offhand ownership, one account layout and five character layouts,
with the last character layout active. Creation and a retry both returned
`maximum` without a native save, additional row or change to the active
selection. This simulation covers the list returned to the addon. It
cannot establish which rows Forever will return after a client restart.
The [live observations](#beta-52-rc2-on-18-december-2026) and the
earlier five-slot reload remain separate.

## Reported five-step wizard with DefaultUI++ 0.8.5

The post-test Forever installation had Offhand Beta 51, DefaultUI++ 0.8.5
and a Companion Beta 8 handoff for a 4000 × 2560 canvas. The game rectangle
started at x = 1440 with width 2560. Its center was x = 2720. The reported
raid frame was at x = 2000, the canvas center.

The installed Beta 51 provider required 0.8.2. Its version check in
`Bridges/Shared/HUDProfiles.lua` excluded the provider and `UI/Wizard.lua`
showed five steps with manual help. Stock 0.8.5 uses `UIParent:GetSize()`
in `Layout/Zones.lua` for its native preset preview. Offhand's profile fit
runs separately after leaving that preview.

The Beta 52 stock solver and provider replays passed against installed
0.8.5, as did the wizard simulation. The earlier live Centered result
used a helper to enter the preview. Still verify entry through the actual
wizard on the final build, from a saved Centered preset to Step 6, import,
reload and inspection of the player frame, action bars and raid grid.
The grid is outside the current fit adapter's coverage.

## Beta 52 manual restart report on 18 December 2026

Keep the Centered restart case open. The Forever 1.60.1.71542 installation
matched the local review ZIP outside the five runtime state files. The
shared compatibility inventory recorded the 0.8.4 to 0.8.5 update on
17 December. Stock 0.8.5 still solves setup against UIParent. The
[six-layout trial](COMPATIBILITY.md#december-14-defaultui-mainhand-trial-3)
used patched DPP files. The stock six-preset tests simulate an explicit
Fit of one active preset at a time. Neither establishes live stock setup
alignment across presets.

The reported span placed Mainhand at (1440, 6) from the canvas bottom
left with size 2560 × 1440. The Centered band was horizontally centered
but about 28 physical pixels high. The profile saved before the later
import and the newly imported copy both contain Screen offsets of 27.7
and 101.9231 UI units for the main and upper rows. The copy added a
player position. The screenshot predates that import.

The character record referenced Offhand Library as its source. That row
was present in the previous character cache and absent in the current
character and account caches. The generated layout retained a secondary
bar relative to MainActionBar. Without the source, HUDTransferLayout
cannot reconstruct default rows. DockCenteredCopy then skips the pair
to protect manual placements. Replaying that state in the HUD transfer
fixture retained both rows while offering player placement. Restoring
the matching projected defaults in the simulation docked both rows.
The cache is indirect evidence. The live API result during Fit and
the reason the row disappeared were not captured.

Retest with the source missing and present, including a deliberately
moved upper row, visible end caps, reload, a full restart and return to
the one-screen profile. Check the raid grid separately. In Companion
Beta 8, reproduce a quick restart with Auto-span off as well as a clean
stop. The reported picker retained the closed PID while offering a
client. The 60 offline selection checks passed on x64 and x86. They
cannot determine the process overlap in this session.

## Beta 52 RC4 on 18 December 2026

On Forever 1.60.1.71542, enabling Baganator with the combined Blizzard
backpack open in its original Offhand position left the bag closed after
reload on RC3. There was no saved drag position. The fix in
Core/CanvasBackpackState.lua records the visible rectangle for this
handoff without saving a manual position. The new Lua case reproduced
the failure before the fix and passed afterwards.

On the [reviewed ZIP](BETA52-STAGING.md), Baganator opened after reload
without another keypress. The keep-open setting, explicit close, reload
and reopen checks passed. See the [backpack results](../tests/compatibility/forever-backpack-release.json).

Companion 2.1.9 Beta 9 reselected the new client after a full exit.
Following a manual span, OpenMap, Baganator and detached chat returned
to the portrait display. Character stayed closed until C reopened it on
Mainhand. All four rectangles matched the pre-exit measurements within
0.001 physical pixel. Closing Character persisted across another reload.
The [restart results](../tests/compatibility/forever-workspace-restart.json)
record the measurements. The original bag setting and addon selection
were restored. BugGrabber recorded no new error messages.

The separate [Centered wizard run](DPP-WIZARD-LIVE-20261218.md) covers
activation and two UI reloads with stock DefaultUI++ 0.8.5 on the
earlier preview. It does not cover all presets or the missing-source
case above. These findings use the installed source and live measurements.
The shared knowledge search did not establish this combination of builds.

## Before release

Repeat the
[Forever release pass](COMPATIBILITY.md#forever-release-pass)
if the ZIP or relevant sources change.
Repeat the capacity check on a character with five persistent rows at
cold login. Test other DefaultUI++ layouts and versions
before extending the Centered result to them. Combat, controller, taint
and reporter acceptance remain separate.
