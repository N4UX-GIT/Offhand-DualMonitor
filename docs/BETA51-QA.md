# Beta 51 candidate | Forever QA

See the [Retail test and follow-up fix](BETA51-RETAIL-QA.md) for the separate December 16 run.

## December 16 | Final addon ZIP

Tested `d67da008` on Forever 1.60.1.71427 after the Retail bag fix and
the expanded guide. Addon ZIP SHA-256
`fec366f43f34b17ab660797dfe703f8a8a36690418e4e5d50f372d589f0b46c0`.
Used keyboard and mouse, a portrait workspace on the left, Mainhand on the
right and the installed Windows Companion Beta 7 (PID 46576). Complete
still bundles the published Beta 7 binary tested separately on December 15.

* The [backpack check](../tests/compatibility/forever-backpack-beta51-d67da008.json)
  passed on PID 39316. Baganator opened before bag input and B kept it in
  place. Closing it persisted across reload. Reopening moved it eight
  pixels left and twelve up, as in the previous run.
* The [restart check](../tests/compatibility/forever-workspace-restart-beta51-d67da008.json)
  passed on PID 32436. OpenMap with quests and Baganator matched before
  Apply and after reload. Chat differed by less than 0.001 pixel. Character
  stayed closed and reopened at its original Mainhand position. This
  tested the DefaultUI++ 0.8.3 Character pane. HUD transfer retains its
  version check for 0.8.2.
* The client saved 13,504 bytes of character Edit Mode data and loaded
  10,636 on restart. Login selected layout 5. Confirming the linked
  Offhand Main layout with the Test preset restored layout 9 through reload.

A preliminary run exposed a timer error in the local screenshot helper.
Corrected the helper and restarted before measuring. Neither measured
session added a BugGrabber error or showed a blocked action. The helper
invoked the visible Apply and bag close buttons on manual key presses.
Archived it outside AddOns and verified the original character addon list
byte for byte. These runs did not exercise combat or the reported timeout.

## December 15 | Published Windows Companion Beta 7 display switching

**Passed for the linked HUD and panel switch on Forever 1.60.1.71427.**
Used the same Beta 51 addon ZIP as the release checks below, stock DPP
0.8.2, OpenMap, Chattynator and Baganator, keyboard and mouse, one druid,
portrait left and landscape right. Verified the running test executable
(PID 22124) against the published Beta 7 SHA-256
`26a1ba8c49717ef2e9591a1ef1af57b716fb1656f97aae4f0fcb55f340643614`.
Used a distinct filename because launching by the original name opened
the installed build. Closed that instance before starting the game.

* Login selected layout 5 and offered Alternate HUD with Default.
  Span WoW Now replaced that offer with Offhand Main and Test.
  Apply and Reload UI activated working slot 9.
* Restore Window offered Alternate HUD with Default. Apply and Reload UI
  reused slot 9. Only the working slot's entry and layout text changed in
  the saved library. The map closed on restore. The backpack was visible
  until reload. DPP's main bar remained outside the one-screen window as
  it was at login. DPP controls its own profile.
* Span WoW Now offered Offhand Main with Test again. After Apply and
  Reload UI, the map, backpack, chat anchor and first DPP main button
  matched the first span's post-reload rectangles exactly (samples 20 and
  43). All 43 samples retained the disk library and matching player ID.
  Five entries, two links and one working slot matched the backup field
  for field after exit. EditMode.log again recorded 10,636 bytes loaded
  and 13,504 saved. The login selection remains unexplained.

No visible error dialog or new BugGrabber entry. Closed the game, archived
the temporary probe and its data outside AddOns, verified unchanged character
addon selection and Companion config, then reopened the original local build.
This additional check covers display switching on the published executable.
The backpack and restart checks below retain their original executable hashes.

## December 15 | Beta 51 release archive

Tested the 296-file addon ZIP from `be805bde` on Forever 1.60.1.71427.
Its SHA-256 is `e9cdc786d0014bb38c96e04ea8e5a06b99bc28fa4ee25555a4980f426b1b0c63`.
The installation retained both generated Companion files. The changes from
Forever-24 covered the release label, guide, translations and documentation.

* [Backpack](../tests/compatibility/forever-backpack-beta51-be805bde.json). The native
  combined bag handed off to Baganator before keyboard input. B kept it
  open at the same position. The helper invoked the visible close button.
  The bag stayed closed through reload. B reopened it on Offhand, eight
  pixels left and twelve pixels higher than at handoff.
* [Workspace restart](../tests/compatibility/forever-workspace-restart-beta51-be805bde.json).
  Exited PID 47348 and started PID 34132. Before Apply, the map with quest
  log and backpack matched their pre-exit rectangles and the detached chat
  anchor differed by less than 0.001 pixel. All three matched exactly after
  reload. Character stayed closed until reopened with C at its original position.
* EditMode.log recorded a 13,504-byte save at 17:17:35, a 10,636-byte load
  at 17:19:12 and a 13,504-byte save at 17:21:31. Login selected ID 5.
  Spanning replaced the pending Alternate HUD and Default offer with Offhand
  Main and Test. Apply restored ID 9 through reload. The differing native
  save and load sizes remain unexplained. All 62 measurements saw the same
  character's disk library. The five entries, two links and one working slot
  matched field for field before and after the run.

Keyboard and mouse, portrait left and landscape right, stock DPP 0.8.2,
OpenMap 0.8.19, Chattynator 249, Baganator 874 and Syndicator 295.
No new BugGrabber errors or visible blocked actions. Restored the character
addon selection byte for byte and archived the QA helper outside AddOns.
The running local Companion Beta 7 differs from the published Beta 7
executable used for the Complete ZIP. The latter received archive checks
only in this pass. The guide navigation and all 11 locales were tested
offline. Combat and controller behavior, live cross-character recovery,
ElvUI profile transfer and reporter acceptance remain unverified here.

## December 15 | forever-24 character library and full restart

Private build `28e0e23c`, Forever 1.60.1.71427 with Companion 2.1.9-beta.7.
All 296 archive files matched the commit. ZIP SHA-256
`d97f3f0ec549bd4b8aa2db3f6869ad82b157970ef3bb5c77a0a34946b90ac423`.
The installation retained both Companion-generated files.

The generated ForeverState.lua contained global OffhandLayoutDB assignments
from embedded character files. A Lua regression reproduced a second
character's snapshot replacing the first character's library. This build
preserves the per-character library across bridge loading. Recovery from
a fresh eligible snapshot requires a missing character file and matching
player GUID. All 62 live samples on one druid showed the original disk
table and matching owner. The conflicting character case was simulated.
The saved library matched field for field before and after the two launches,
including five entries, two display links and one working slot.

### Live keyboard checks

* [Backpack](../tests/compatibility/forever-backpack-beta51-28e0e23c.json).
  The native combined bag handed off to Baganator before bag input. B kept
  the same rectangle. After the helper invoked the visible close button,
  the bag stayed closed through reload. B reopened it on Offhand.
* [Workspace restart](../tests/compatibility/forever-workspace-restart-beta51-28e0e23c.json).
  Exited PID 44040 normally and relaunched as PID 47812. The map with
  quest log and the bag returned to identical rectangles on manual span,
  before Apply. The detached chat host differed by less than 0.001 pixel.
  DPP Character stayed closed. Reopening it after Apply and Reload UI
  returned it to the same rectangle. The helper compared frame positions
  and sizes. It did not inspect chat messages.
* EditMode.log recorded a 13,504-byte save at 16:47:04. At 16:48:51
  AccountData.log requested type 14 (server 1797344920, local 1797349266).
  WoW loaded 10,636 bytes at 16:48:53 and selected ID 5. On both logins, leaving the
  Alternate HUD and Default offer open while spanning replaced it with
  Offhand Main and Test. Apply restored ID 9 and the link stayed active
  across Reload UI. The second exit saved 13,504 bytes at 16:51:06.
  The reason for the older native layout at login remains unknown.

Stock DPP 0.8.2, OpenMap 0.8.19, Chattynator 249, Baganator 874 and
Syndicator 295 were used on a portrait left and landscape right setup.
No new BugGrabber entries or visible blocked actions. Restored the original
character addon list byte for byte and archived the helper outside AddOns.
Combat, controller, live cross-character recovery and reporter confirmation
remain open. The earlier Modern failure remains unexplained.

The installed ZIP passed `--require-fresh-live` for both recorded scopes.
All six manifests, 281 Lua suites, 56 Python tests and the OpenMap replays
through v0.8.19 passed.

## December 15 | forever-23 display recovery and action bar providers

Tested `63d19786` on Forever 1.60.1.71427 with Companion 2.1.9-beta.7,
keyboard and mouse, PID 28260. ZIP SHA-256
`194398a26aeb4e03f1af3754a34928f9e6e2eddaab0d2d55d21d63e054dc683f`.

* With stock DPP 0.8.2 the client loaded 10,636 bytes and selected ID 5.
  The working row was missing again. After the startup grace period,
  Offhand offered Alternate HUD with Default. Leaving that prompt open and
  spanning replaced it with Offhand Main and Test. Apply restored ID 9
  at 16:22:01 and the link remained active after reload at 16:22:10.
  Restoring the window offered Alternate HUD again. Cancel left ID 9 active.
  A separate selection of Modern at 16:22:55 gave right bar limits 907 and
  110. The earlier Modern and negative scale errors did not recur. Their
  original trigger remains unresolved.
* DPP's first main button remained near x 1984 UI units, beyond the
  restored window's width of 1875. DPP controls that position.
  With DPP disabled, tested separate saved copies through the real offers.
  Native single-screen bars returned near (336.5, 2) and spanned bars near
  (1630.8, 27.7). Both read back ID 9 after Apply and Reload UI.
* With ElvUI 16.04 and DPP disabled, the spanned, single and spanned
  links read back on ID 9 at 16:29:29, 16:30:16 and 16:30:52. ElvUI
  kept Bar 1 centered on the whole canvas. Its saved minimap offset
  placed the minimap halfway down the right edge on one screen. A chat
  conflict warning overlapped the prompt title and a bag provider warning
  appeared. Offhand did not switch third-party profiles.

Restored the normal addon selection, settings and original library after
the comparison. The temporary helper collected 234 samples. BugGrabber
recorded no new errors. This provider comparison ran on forever-23.

## December 15 | forever-22 display links and restart

Private build `88c34904` for Forever 1.60.1.71427, interface 16001. All 296
files matched the commit. The ZIP SHA-256 was
`a96949cb323012716f1a6e5db38d6e4e08f06e0381e269059b05d022a81bd626`.
The installation retained CompanionTopology.lua and ForeverState.lua.
The installed ZIP check with `--require-fresh-live` passed both scopes and
281 Lua suites. The OpenMap replays passed through v0.8.19. These scopes
cover bags and workspace restart. Hold promotion for the HUD findings below.

### Live keyboard results

Companion 2.1.9-beta.7, 1440 × 2560 portrait left and 2560 × 1440 right,
stock DPP 0.8.2, Chattynator 249, OpenMap 0.8.19, Baganator 874 and
Syndicator 295. ElvUI and DaylightUI were disabled. A temporary addon
recorded 16 samples and game captures. The original character addon list
was restored and the helper archived outside AddOns after normal exit.

* [Backpack](../tests/compatibility/forever-backpack-beta51-88c34904.json).
  The Blizzard combined backpack handed off to Baganator before any bag
  input. B kept it open. Invoking the visible close button from the helper
  kept it closed across reload. B reopened it on Offhand.
* [Restart](../tests/compatibility/forever-workspace-restart-beta51-88c34904.json).
  Exited PID 30428 and relaunched as PID 53064. After manual in-world span,
  map and bag rectangles matched exactly and Character stayed closed.
  Pressing C returned DPP Character to its previous rectangle. Chat controls
  changed brightness and matched at zero displacement.
* On restored-window login, the original character layout was active (ID 5).
  Left the Modern recovery prompt untouched. No fresh link prompt was seen
  on the first span. At 15:57:31 the panel preset was Test and the working
  row was inactive. After **Restore Window**, **Apply** and **Reload UI**,
  the selected copy was Alternate HUD with Default at 15:59:03. After
  **Span WoW Now**, **Apply** and **Reload UI**, it was Offhand Main with
  Test at 16:02:28. Both used ID 9 and passed active-link readback. The
  external bar warning appeared and the redundant setup reminder stayed
  hidden. The map and bag rectangles returned unchanged. Some bag header
  pixels differed after this second span.

### Open HUD findings

* EditMode.log saved 13,504 bytes including Offhand Library at 15:54:45.
  AccountData.log requested type 14 at 15:56:42 (server 1797344920,
  local 1797346024). At 15:56:44 the game loaded 10,636 bytes without the
  working row. Offhand's copies and links survived. The slot returned on
  explicit application. The second exit saved 13,504 bytes again. This
  repeats the [earlier relog limitation](EDIT-MODE-LIBRARY.md). The logs
  do not establish why the older data was loaded.
* DPP's main button was at x 1984.05 in a 1874.94-wide single UI after
  applying Alternate HUD. The spanned main bar sat about 28 pixels above
  the bottom and part of the player frame crossed the seam. The active
  DPP profile had its own screen-relative anchors. The test copies also
  originated from spanned layouts. Verify a separately fitted one-screen
  layout with native bars and then with each provider before claiming
  one-click visual parity.
* On the first launch only, choosing **Use Modern** at 15:49:25 recorded
  one `EDIT_MODE_LAYOUTS_UPDATED` failure through HUDRecovery.lua:112,614.
  The active ID became 1. At 15:49:58 resizing recorded two
  `MultiBarRight:SetScale(): Scale must be > 0` errors in Blizzard's
  [right-bar placement](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_EditMode/Shared/EditModeManager.lua#L607-L627).
  The [layout event handler](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_EditMode/Shared/EditModeManager.lua#L192-L211)
  reports a generic update failure. No transient limits were captured.
  Later settled top/bottom limits were 1200/110 and 2100.51/110 with
  the right bar outside its default position. Repeat Modern with DPP
  disabled and enabled to isolate the failure. No additional errors or
  visible blocked actions occurred during bag, restart or linked checks.

Remaining display checks include a fresh native pair, Save and Revert,
single-screen drag and reopen, cancel and resize during confirmation,
unlink, full or changed slots, missing presets, controller, combat,
ElvUI and reporter acceptance.

## December 15 | forever-21 display links

Private test candidate `453dabaa` for Forever 1.60.1.71427, interface 16001.
All 296 archive files matched the commit. The ZIP SHA-256 was
`a2e9c8e9393fbd62f55a68b9cb799344758eeafe12ead3a35c1be52d7f300157`.
The local installation matched the ZIP with CompanionTopology.lua and
ForeverState.lua preserved. All 281 Lua suites, 56 Python tests, six manifests,
Lua 5.1 syntax and the bridge audit passed. The simulated layout library suite
also passed against the installed files. OpenMap matched v0.8.19.

Follow [the two-copy setup](EDIT-MODE-LIBRARY.md#link-two-offhand-copies-in-forever-21)
with a disposable character layout. Start with no links and check the existing
Modern or Gamepad recovery flow. Then link both modes, first with the same panel
preset and then with different compatible presets. Confirm two round trips with
Restore Window and Span WoW Now. Record the selected copy, native working slot,
panel preset, HUD positions, map, Character, bags and chat after each switch.

Cancel an offer, resize while it is open, edit a single-screen panel and reopen
it, then verify the original spanned coordinates. Check keyboard and controller,
Save, Revert, reload, relog, combat deferral, a missing preset, a full slot list
and a changed working row. Verify that unlinking restores the usual recovery
flow. Check DPP and ElvUI ownership separately. Repeat the Forever backpack and
workspace restart release pass on this exact ZIP.

Live keyboard run on PID 46540 with stock DPP. Linked Alternate HUD to
Default while Modern stayed selected. Spanned and accepted the original
Mainhand restore. Import offered three copies and preserved both older
copies. Linked Offhand Main to Test, then applied each link on a round
trip with reload. All four original character rows retained their layout
tokens and the account data matched after trimming. Offhand Library was
appended as the fifth character row. BugGrabber stayed at 107 entries.
The single-screen bars were missing, the spanned bar was raised and the
Mainhand reminder appeared on the linked layout. Forever-22 addresses
the reminder and explains provider ownership. Reporter acceptance remains open.

## December 15 | forever-20 optional layout import

Private addon build `ef503205` for Forever 1.60.1.71427, interface 16001.
The 296-file ZIP matched the commit and checksum
`f1647af6c3f7448656c267ee6b722ce950259e32e656f0534218146d2675f6b4`.
The installation matched with the local Companion topology and recovery files preserved.

All 281 Lua suites, 56 Python tests, six manifests, Lua 5.1 syntax and the bridge
audit passed. The installed layout library also passed the simulated menu, import
and recovery suite and a format check for all eleven locales.

The [import and restore checks](EDIT-MODE-LIBRARY.md#forever-20-import-and-recovery-checks)
still need live testing. The client was disconnected during preflight. Repeat the
backpack and workspace restart release checks on this ZIP before promotion.

### Restore Window and Span WoW Now

The CurseForge report describes switching deliberately to one monitor to free the
other for video. The client and HUD addons in the report are unknown. This
investigation covers the Forever-20 implementation and simulated resize events.

* `Core/WorkspaceProfiles.lua` synchronizes a Companion plan while spanned.
  `Core/CanvasPanelPlacement.lua` temporarily hides many parked panels and centers
  generic panels on reopen. Character and bags have separate anchors. Chat is
  excluded. A centered panel alone does not demonstrate lost saved positions.
* `Core/HUDRecovery.lua` checks for the designated character layout and offers
  Modern or Gamepad after a settled mismatch. It respects a different selection
  on return. The non-Forever generated-layout path in `Core/MainhandEditMode.lua`
  can return to the source layout under its own eligibility checks.
* `tests/edit-mode-library.lua` models a 4000 × 2560 canvas and a 2114 × 1353
  window with the production geometry signatures. Explicit selection before
  editing preserves two independent exports in one slot. Saving in the other
  window size without switching changes the native row. The library preserves
  both saved exports and refuses to overwrite the changed row. No native client
  behavior is inferred from the mock.

Live follow-up on a disposable layout should compare the active Blizzard name,
export, action bars, unit frames, map, Character, bags and chat before and after
two round trips. Try Modern and the restore prompt, then separate custom layouts,
then [two library copies](EDIT-MODE-LIBRARY.md#switching-between-one-screen-and-two).
Check Save, Revert, cancellation, reload, a missing slot and a window resize
while the confirmation is open. Record HUD providers and any blocked actions.

## December 15 | forever-19 layout library

The [live library tests](EDIT-MODE-LIBRARY.md#switching-and-character-relog-on-the-same-build)
confirmed that two named copies shared one character slot and that Edit Mode Save
updated the selected copy. A character relog lost the fifth native layout. Both
Offhand copies survived and reapplying the edited copy recovered it.

### Forever-19 backpack and restart

The same 296-file ZIP from `c8bb7b04` ran on Forever 1.60.1.71427 with a 65% HUD,
keyboard and mouse, stock DefaultUI++ 0.8.2, Baganator 874, Syndicator 295,
Chattynator 249 and OpenMap 0.8.19. ElvUI and DaylightUI were disabled.
Companion 2.1.9-beta.7 spanned the 1440 × 2560 portrait display on the left
and the 2560 × 1440 Mainhand on the right. A temporary addon recorded frame
rectangles and game screenshots out of combat.

**[Backpack](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/f5930c5668b4dd948c18b50a0b1513a09a51ed1d/tests/compatibility/forever-backpack-release.json) passed.**
Enabling Baganator with the combined Blizzard bag open restored Baganator
on Offhand after reload. The expanded quest log covered part of the bag
title, leaving the X accessible. With keep-open enabled, B left the bag
in place. Closing it with X kept it closed through reload. B reopened it
in front of the map, eight pixels left and twelve pixels up from the
initial handoff position.

**[Full restart](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/f5930c5668b4dd948c18b50a0b1513a09a51ed1d/tests/compatibility/forever-workspace-restart.json) passed.**
After exiting the client, relaunching and spanning in world, the map and
bag rectangles matched the pre-exit measurements. Samples matched in all
six screenshot regions, including the detached chat controls. Character
remained closed until C reopened it at the original position with Character
Stats alongside. No blocked actions appeared. BugGrabber retained 107 entries
with unchanged messages, counts and timestamps.

**Layout persistence.** The first launch again downloaded older character
data and lost the fifth native layout. The second loaded four layouts from
disk. Both Offhand copies survived both launches. We left the client-written
character cache in place, archived the helper and 13 captures outside AddOns,
and restored the addon selection and settings. All 24 other checked settings
and layout files matched their backups.

**Automated checks.** Archive verification and the strict compatibility
check passed against the installed addon and this ZIP. All 281 Lua suites
and 56 Python tests passed. OpenMap matched 0.8.19. Replays against the
extracted ZIP passed with DefaultUI++ 0.8.2, ElvUI 16.04 and DaylightUI
2.8.6 using synthetic profiles. Live ElvUI and DaylightUI layout switching,
combat transitions, controller input and reporter acceptance remain open
on this build.

## December 15 | forever-18 follow-up

Same [forever-18 ZIP and source](#december-15--forever-18-elvui-recovery-and-dpp-restart)
as below. Forever 1.60.1.71427, 65% HUD, keyboard and mouse, stock DPP
0.8.2, Baganator 874 and OpenMap 0.8.19. ElvUI and DaylightUI were
disabled. Companion 2.1.9-beta.7 spanned a 4000 × 2560 canvas with a
1440 × 2560 portrait workspace on the left and Mainhand on the right.
An external QA addon called the in-game APIs out of combat.

**DPP Centered passed.** The probe selected only the main and upper
action bars, compared two prepared snapshots and applied Fit to a new
profile. The band met the bottom of Mainhand immediately and after
Reload UI. The two measured bottom offsets went from 27.8974 and
101.7436 to 4.9231 and 78.7692 UI units. At 1.21875 pixels per unit,
each moved down 28 pixels. The main bar's remaining six pixels match
the gap between the canvas and Mainhand edges. Comparing the saved
profile tables after reload showed no changes to the source. The copy
differed only in those bars' X and Y coordinates, with X differences
below 0.0001 UI units. This exercised the transfer code directly.

**Companion links passed.** The probe opened the setup download dialog
and the What's New chooser. Both Windows and Linux buttons produced the
expected [Store](https://apps.microsoft.com/detail/9PL4PW84Q90W) and
[Linux install](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install)
strings in both dialogs. Back returned to the reader. These checks
covered the in-game controls only.

**OpenMap.** The first client disconnected with `WOW51900319` after
a pane toggle and before measurement. A fresh launch completed two
cycles via the map's side panel toggle and OpenMap's widening option.
The probe sampled each state after two seconds. Pixel widths below
are rounded from the live rectangles.

| Widen for log | Quest pane | First cycle | Second cycle |
| --- | --- | ---: | ---: |
| Off | Open at start | 1236 | 1094 |
| Off | Closed | 1236 | 1094 |
| On | Closed | 1236 | 1094 |
| On | Open | 1411 | 1411 |
| Off | Open at end | 1094 | 1094 |

Auto-Fit reduced scale from 0.8823655 to 0.7810651 when opening the
widened pane. The right edge reached 1425.4 pixels. The window stayed
on Offhand and retained that smaller scale when widening was turned
off. No further shrinkage occurred. Both saves retained the 1149 × 1568
base size.

**Native Character.** With DPP disabled and widening off, pressing C
opened the native pane on the portrait workspace. Its lower left was
at (98.9, 133.6) pixels and its size was 769.0 × 589.9. It overlapped
the map by about 176 pixels vertically. The map stayed at (14.6, 547.8)
and measured 1235.6 × 1686.2 before and during the test. Pressing C
again closed Character. We collapsed the quest pane and confirmed
both panes were closed before exiting.

**Restart and cancellation.** We enabled DPP again before launching
Forever, entered the world and spanned with Companion. Before any map
input the quest pane was still collapsed and Character was closed.
Expanding the pane restored the original view with widening off.
All five map measurements across both launches matched exactly.
The probe opened the DPP Fit review, went Back to selection, opened
review again and closed it. The original profile stayed active.
After exit all saved DPP profiles matched the pre-test tables.

**Cleanup.** We archived both probes and their data outside AddOns,
including 12 captures from the first series. After each series all 25
checked settings, addon selection and layout files matched the pre-test
backups. BugGrabber kept the same 107 entries with unchanged messages,
counts and timestamps.

**DaylightUI simulation.** The [provider replay](HUD-PROFILE-TRANSFER.md#reproduction-and-acceptance)
passed against the extracted Offhand ZIP with the 2.8.6 Forever release
(SHA-256 `22ec98be0eb8724b55f3c8cdd5b99d63c1ffcfc418ab81abd5aefdffd4976048`).
It checked dismissal, main bar and Extra Abilities offsets, second
talent set assignment, preservation of the first set and character
layout, reuse and a full account layout list. The runner rejected
2.8.5. Live 2.8.6 placement and reload remain open.

**Outstanding.** The [paired spell test](FOREVER-13-ES.md) needs the
same spell input with restored and manually opened Blizzard bags.
Controller, combat, merchant and instance transitions still need live
checks. ElvUI persistence with fewer character layouts, overlapping
providers, talent changes, cancellation in other editors, EllesmereUI
and additional physical monitor arrangements remain open.

## December 15 | forever-18 ElvUI recovery and DPP restart

Offhand 2.1.5-beta.51, source `e09bc13c`, addon ZIP SHA-256
`994f3a2c4355d749fc7f94ae50fdf40ba33d1fe05e1f67e636ba6b43106429f7`.
Forever 1.60.1.71427 with ElvUI 16.04, DPP disabled, 4000 x 2560 span.
A separate local QA addon exercised Offhand's setup and fallback APIs
out of combat. The test used the existing ElvUI profile.

With forever-17 at 74% HUD scale we added a fifth character layout,
changed its native player X from 4 to 11 and saved player and main bar
positions to a second account layout. Twice, logout wrote a 13,391-byte
character cache and login loaded 10,636 bytes with just four layouts.
Both times the account fallback was active and matched its saved export.
The first explicit retry restored the player edit. Comparing the two
logout caches showed that fitting again moved systems 4, 5, 7, 9 and 19
from Y 4.3 to 6.7 and system 23 from X 1037.8 to 1702.0.

After the second rollback, forever-18 skipped fitting the validated
export. Retry activated the fifth character layout and setup reported
ready. The character export (2,722 bytes) and fallback (2,718 bytes)
matched their backups immediately and after Reload UI. The original
Main layout's systems matched the baseline throughout.

**Next login.** After returning to the original Main layout at 65%, the
logout cache still contained the recovered fifth layout. All 592 tokens
of its saved layout data matched the first export on disk. On login,
`AccountData.log` showed a type 14 download request with an older server
save time than local. Five seconds later `EditMode.log` recorded a
10,636-byte character load. The fifth layout was gone again and the
unchanged account fallback was active. The reason for the older server
timestamp remains unresolved.

**Cleanup.** We selected Main and removed the remaining test account
layout. In-game readback confirmed one account layout, four character
layouts and Main active. After exit, the account cache matched exactly.
Only the character cache header differed. We archived the QA helper
outside AddOns and restored the pre-test settings. All 19 checked
settings and layout files matched their backups. BugGrabber retained 107
entries with unchanged messages, counts and times.

**Package checks.** The 294-file ZIP matched the source revision. All
280 Lua suites and 56 Python tests passed. DPP and ElvUI provider replays
also passed against the extracted ZIP.

**DPP and bags.** On two fresh launches with stock DPP 0.8.2, ElvUI
disabled and Main at 65%, we used Companion to span in world. The
[three backpack checks](../tests/compatibility/forever-backpack-beta51-e09bc13c.json)
passed. Baganator 874 replaced the visible Blizzard combined bag on
reload. Pressing B kept the bag open in place. Closing it with X kept
it closed through reload. B then reopened it in front of the map.
The expanded map still partly covers the bag header on initial handoff.

**Full restart.** The [restart check](../tests/compatibility/forever-workspace-restart-beta51-e09bc13c.json)
compared the 12:38:36 and 12:42:07 screenshots. Samples matched across
all six regions, including the detached chat controls. The map and bag
rectangles matched exactly. Character stayed closed until C reopened
it at the same rectangle with Character Stats alongside. No blocked
actions appeared. After exit, the helper and nine screenshots were
archived outside AddOns. All 23 checked settings and layout files
matched their pre-test backups. BugGrabber still had 107 entries with
unchanged messages, times and counts.

**Centered preview.** All nine DPP Fit previews proposed lowering both
rows by 28 pixels. The native layout export round trip matched each
time. The follow-up above covers activation and reload on a copy.

**Character saves.** Both four-layout logins loaded type 14 from disk
with matching server and local timestamps. The timestamp advanced from
1797331920 to 1797334469 across the restart. In all three earlier
five-layout trials the server timestamp stayed at 1797327261 while
the local timestamp advanced. Each login requested a download and
lost the fifth layout. These trials also differed in provider state
and saved layout content and size. They cannot isolate a slot limit
or establish why the server kept the older data.

**DaylightUI.** A local replay used selected methods from the reviewed
[2.8.6 source](https://github.com/dayightt/DaylightUI/tree/bb647527736ffe6e856f74b305f63212990946e7)
in the DaylightUI bridge fixture, with synthetic profile storage, a mock
Edit Mode API and no registered layout parts. Apply created and assigned
one copy to spec 2, leaving the original and spec 1 unchanged. Reapplying
on the copy did nothing. Applying from the original reused the copy.
With no remembered copy and the account at capacity, Apply made no new
write. Live 2.8.6 bar placement and reload remain open on this 2.8.5
installation.

## December 15 | forever-17 combined candidate

**Build.** Offhand 2.1.5-beta.51, source `c6b58ec4`, addon ZIP SHA-256
`04bf0ca0b22fcb769ff0d89f3c484e463f8e34ad7cce974d6a7dcbfdfac34806`.
Forever 1.60.1.71427, keyboard and mouse, 65% HUD, DPP 0.8.2 enabled,
ElvUI disabled. Both logins started on one display. Companion spanned
the window in world to 4000 x 2560. The left workspace was 1440 x 2560.
Mainhand started at (1440,1114), ending six pixels above the canvas edge.
A separate local addon sampled the preview and frame rectangles, captured
screenshots, enabled Baganator for this character and offered Reload UI.
It was archived outside AddOns after exit and is excluded from the ZIP.

**Centered.** All nine Fit previews on the existing raised copy proposed
moving the main bar from 27.8974 to 4.9231 UI units and the upper row
from 101.7436 to 78.7692. At 1.21875 pixels per unit both drop 28 pixels,
keeping the spacing and placing the band at the Mainhand bottom. The
active profile was left alone. Visual verification after activation of
this specific correction remains open.

**Backpack and restart.** The [bag checks](../tests/compatibility/forever-backpack-beta51-c6b58ec4.json)
passed with Blizzard combined bags and Baganator 874. The map initially
covered part of the Baganator header. Reopening brought the header to
the front. The windows still overlap at this scale. The [restart check](../tests/compatibility/forever-workspace-restart-beta51-c6b58ec4.json)
compared the map, quest search, chat controls and bag title before
and after a full exit, launch and manual span. Sampled RGB values
matched. Character stayed closed, then reopened at the same measured
rectangle. Both exits saved OpenMap scale 0.8823654759986 with
`widenForLog` false. The original addon list and Offhand account settings
were restored after the run. Both Edit Mode caches matched the pre-test
files exactly. DPP differences were diagnostic history and timestamps.
BugGrabber retained 107 entries with unchanged messages, times and counts.
No blocked actions appeared.

**ElvUI and rollback.** The live Blizzard layout export round trip matched
on all nine DPP samples. Provider replay simulated a lost character row
and an explicit setup retry from a matching backup. The forever-18 run
above covers the live retry. The older type 14 download remains unexplained. See
[transfer behavior](HUD-PROFILE-TRANSFER.md#transfer-directions).

**Spell timeout.** On build 71427 the current-spell handler dispatches
`ItemContextChanged`. The reported stack ends in shared callback dispatch.
It does not identify the slow callback. No combat, spell or dungeon trial
was run here. The [paired reporter test](FOREVER-13-ES.md) remains open.
DaylightUI 2.8.6 live validation of PR #211 is also outstanding.

## December 15 | forever-16 live ElvUI retest

**Scope.** Forever 1.60.1.71427, level 26 druid, ElvUI 16.04 enabled,
DPP and Baganator disabled. Companion spanned the window before login.
The 4000 × 2560 desktop had a portrait workspace on the left and
2560 × 1440 Mainhand on the right. The installed addon matched the
private forever-16 ZIP listed below. A separate local helper captured
the real preview with tests/support/elvui-copy-probe.lua. All interactions
were out of combat.

**Copy.** Changing HUD scale from 65% to 74% changed UIParent effective
scale from 0.365625 to 0.41625. The Micro Menu measured one UI unit
wide throughout. Offhand created a fifth character layout at combined
ID 9. The following measurements are rounded to UI units or fractions
of a unit. Offsets are relative to the bottom of ElvUIParent.

| Checkpoint | Player size | Bar 1 size | Copy result |
| --- | --- | --- | --- |
| Before and after pre-import reload | 198.75 × 18.75 | 279 × 88.5 | Player (−300, 1019), bar (491, 6) |
| After activating the separate profile | 198.75 × 19.5 | 279 × 87.75 | Keep both |
| After saving the fallback and reloading | 199.5 × 19.5 | 279 × 88.5 | Keep both |

Only the player and Action Bar 1 had compatible anchors. Review reported
115 filtered settings. The previous repeat move did not recur under these
conditions. Its cause on forever-15 remains open. The new offline case in
tests/hud-profile-transfer.lua replays the measured boxes with synthetic
movers and the rounded span.

**Fallback.** Saving the second account row moved the active character ID
from 9 to 10. Setup remained ready through reload. Both anchors matched
at save. The account cache contained player (1141.4, 1028.8) and bar
(1932.4, 49.9), consistent with the original centers to one decimal place.
The helper compared against a *new* preview after reload and reported
one of two matches at 0.11 tolerance. The bar bottom stayed at 6 while
its height increased by 0.75, moving its computed center from 49.875 to
50.25. Future checks should compare saved anchors to the accepted preview
and measure subsequent frame changes separately.

**Relog failure.** At 09:39:49 EditMode.log recorded 5,526 account bytes
and 13,390 character bytes. After a normal logout and re-entry the account
cache matched the logout copy. The 10,636-byte character cache contained
the four original layouts with different header values. The temporary
character row was missing and the account fallback was active at ID 5.
ElvUI retained the new profile. Offhand reported missing setup and blocked
Copy and fallback with `ELLESMERE_HUD_NEED_NATIVE`. The original layout
systems still matched. Reselecting the original at 65% returned ID 6
while the extra account row was present.

**Log comparison.** At 09:40:35 AccountData.log showed matching type 13
timestamps. For type 14 the server still reported 1797321163 against
1797323623 locally. WoW requested a download and loaded the older
character payload at 09:40:40. This repeats the forever-15 behavior.
The cause of the stale server timestamp is unresolved.

**Cleanup and relog.** After the ElvUI run the character payload after
the first 11 fields matched the original. Archived the helper and its
samples outside AddOns and restored the original addon settings. With
DPP 0.8.2 enabled and ElvUI disabled in a single window, removed only
the temporary account layout `Offhand HUD - Blizzard` through Blizzard
Edit Mode. Logged out, entered the same character and chose Keep Current
Layout. Edit Mode showed the original Main layout selected, four character
layouts and one account layout. At 10:02:21 AccountData.log showed matching
server and local timestamps for both types 13 and 14. This verifies cleanup
across relog. The fifth character layout failure remains open.

**File comparison.** The 2,783-byte account cache matched the pre-test
backup exactly. At logout and exit the 10,633-byte character cache differed
in nine header values and two anchors in the first inactive Pad layout
(system 3, indices 3 and 4). The active Main layout matched. Archived the
post-test files, restored the original local character cache and changed
addon settings after exit, and verified all eight pre-test hashes across
both caches, the addon list and Offhand, ElvUI and DPP settings. Server
persistence of the restored Pad positions has not been tested.

BugGrabber still held 107 entries with unchanged messages, times and counts.
The installed ZIP check passed 280 Lua suites, 282 runtime Lua files and
six manifests. All 56 Python tests passed. The backpack and workspace
restart checks still require fresh live evidence for this ZIP.

## December 15 | ElvUI live transfer and forever-16 fallback fix

**Live on forever-15.** Forever 1.60.1.71427, ElvUI 16.04, DPP and
Baganator disabled, portrait workspace on the left. The original 65%
HUD record belonged to DPP. A temporary helper changed HUD scale to
74% and requested a separate character layout via Offhand. This took
the fifth character slot, combined ID 9. The original layout systems
still matched the pre-test snapshot.

Copy from Mainhand proposed the player frame and Action Bar 1 with
linked frames. Bars 2, 3, 4 and 6 had no compatible anchor. Review
warned about 115 filtered settings. The new ElvUI profile activated
and survived reload. A second Copy preview proposed another +2 on the
player Y offset and +10 on the bar X offset. These moves were not
applied. Repeat with a settled scale before the first import to isolate
whether geometry changes on reload. The original provider replay used fixed sizes.

**Live failure and diagnosis.** Both selected fallback anchors survived
reload within 0.11 UI units. The second account layout displaced the
active character row from combined ID 9 to 10, but the client retained
ID 9. The character setup check lost its ready state. After verifying
the inserted row, the helper sent the missing
`C_EditMode.OnLayoutAdded(5, false, false)` once. ID 10 became active
and remained ready after reload with both anchors intact. The original
layout and scale were reselected.

**Private forever-16.** ZIP SHA-256
`ac53303c10b37927d19d2d708280ac6bc9a0fd87d3da6b926d44b7cf314691ab`.
The fallback writer now follows Blizzard's insert, save and notify
sequence. It checks the inserted row before notification and the active
ID afterward. The reviewed ElvUI replay now models a separate client
index. It failed against the earlier writer and passed on the extracted
candidate. The helper experiment exercised the notification separately.
The packaged transaction, backpack and workspace restart need fresh live
checks before promotion.

**Relog and cleanup.** On return from character selection the temporary
fifth character layout was absent, the fallback was active at ID 5 and
all five original layout names were present. The original character
layout still matched its saved systems. See the log analysis below for
the point at which the older character data returned.

Reselected the original by name and removed only the remaining temporary
account layout. Live readback showed one account and four character
layouts, original active at ID 5. On normal exit the account cache matched
the baseline. The character cache differed only in nine header values.
Archived the post-test files, restored the local pre-test caches and
addon settings, verified the hashes and removed the helper. No new
BugGrabber entries appeared. Server persistence after cleanup is untested.

## December 15 | Forever relog and repeat Copy investigation

**Client evidence from the same trial.** At 08:23:27 EditMode.log recorded
a 13,390-byte character save containing the fifth layout. The account save
contained the fallback. At 08:52:42 AccountData.log showed matching local
and server times for type 13 (account). For type 14 (character) the server
still had the pre-test timestamp and the local timestamp was newer. The
client requested a download. At 08:52:47 EditMode.log loaded 10,636 bytes
of character data matching the four-layout baseline after trimming the
trailing newline. This explains why ID 5 pointed to the new account row.
The logs do not explain why the server timestamp stayed behind.

**Offline regression.** The reviewed ElvUI replay now removes the synthetic
character row after saving the account fallback, leaving the fallback at
the old ticket ID. Setup reports missing, both transfer previews block
and a stale save request fails without a second write. The installed and
extracted forever-16 copies passed both provider replays. The compatibility
check passed 280 Lua suites and six manifests. All 56 Python tests passed.
Backpack and workspace restart still need fresh live evidence on this ZIP.

**Repeat Copy.** In the archived ElvUI profiles, all 16 saved Action Bar 1
fields matched. Eight player fields were omitted, with no size change in
the saved player frame settings. Only the two selected mover strings changed.
The fallback player center at Y 1026.8 and bottom offset 1017 imply a height
near 19.6 UI units at readback. With the Classic top inset of 4 and Mainhand
top at 1042.2, rounding 1042.2 minus 4 minus 19.6 yields 1019.

The 74% simulation in tests/hud-profile-transfer.lua keeps both offsets
when dimensions stay fixed. Reducing player height by 2 reproduces the
player change. Reducing either bar width or Micro Menu width by 20
reproduces the bar change. Those deltas are illustrative. The first
preview did not capture dimensions or linked frame bounds.

For a fresh trial, load tests/support/elvui-copy-probe.lua in a separate
local QA addon. Call `qa.CaptureElvUICopy(Offhand.API)` outside combat
after settling scale with a reload, immediately before import, after
activation and after reload. Compare native points, mover and group
bounds, menu width, scale and unclamped destinations. The probe registers
no commands, saves no data and is excluded from Offhand. Compare both
EditMode.log and AccountData.log across logout and login after a fresh
save. Keep original layouts intact if the two sets of rows disagree.

## December 15 | forever-15 ElvUI transfer replay

The [provider replay](HUD-PROFILE-TRANSFER.md#reproduction-and-acceptance)
ran against the installed Offhand and the extracted private build below.
It used the reviewed ElvUI 16.04 distributor and mover code, synthetic
profiles and an in-memory Blizzard layout store. It used no live writes.

* With the saved DPP module ownership pattern and ElvUI now loaded, the
  character setup check returned `ownership`. Fit remained available.
  Copy and Blizzard fallback both required HUD setup, as in the live trial.
* With a separate compatible character layout, Copy preserved the custom
  player position and projected the default main bar once onto the bottom
  edge of the right display. Action Bar 2 stayed excluded. Taking the
  proposed name between clicks forced another review. Activation used
  `Offhand HUD 2`, kept both previous profiles and required no repeat moves.
* The Blizzard fallback used a new inactive account layout. Insertion moved
  the active character row from ID 5 to 6. Setup still recognized it by
  name. Repeating the save reused the same fallback at quota. A changed
  position at quota returned `maximum` without a second write.

The [earlier live trials](#december-15--forever-160171427-suite-hud-checks)
covered Fit and the ownership refusal. The live transfer above subsequently
exposed a difference in how the client tracks the active layout.

## December 15 | forever-15 native backpack retries

Private Beta 51 build `84acc06b`, ZIP SHA-256
`65d720f41ccd95518bc8735a2ba0872f369fdc615c3e604fdd3a57d55594ab65`.
The live comparison used Forever 1.60.1.71427, the same level 26 druid,
DefaultUI++ 0.8.2, expanded OpenMap and the Blizzard Combined Backpack.
Baganator was disabled for the character during the native tests.

**Simulation.** Under modal refusal, both native roots could attempt
the same restore in one update. Requests could also outlive a withdrawn
open marker, profile change, lost span, logout or provider switch.
`8e666b6f` shares the attempt and cancels stale retries. Coverage also
includes gamepad takeover. These specific failures were simulated.

**Live baseline.** On forever-14, press Escape, open Options, close
Options with Escape and press Escape again to return to the game.
Two cycles each added 13 restore requests (1 to 14, then 14 to 27).
On the second cycle, local samples every three seconds showed Blizzard's
[bag availability check](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua#L163-L170)
returning false while Options was open (21 requests) and back in the
menu (26). On return to the game it was true (27). Each request can
include multiple calls to Blizzard. No item or spell action was used.

**Live result.** On forever-15 the controller checks availability before
opening and again before a fallback toggle or open. With the same steps
and sampling interval, both cycles added one request each. The counter
stayed at one through Options and the returning menu, reaching two at
07:01:25 when the game resumed. On the repeat pass it stayed at two
until 07:01:55, then reached three. The populated backpack returned.
If the check is missing, the existing Blizzard opener handles availability. Simulations
cover refusal, an unreadable response and a change during the first open.

**Handoff.** With the native bag visible after the second cycle,
re-enabled Baganator 874 for this character and reloaded. The populated
replacement appeared before any bag input. B kept it open. X closed
it across reload and B reopened it at its original position.

**Restart.** Quit normally, waited for exit, launched through Battle.net
and reapplied the same span with Companion 2.1.9-beta.7. Before panel input,
the map, quest header, bag header and detached chat controls matched
their previous captures byte for byte. Character stayed closed until
reopened with C. Its header had zero measured displacement. The character
addon list matched the original byte for byte. Only the session number
changed in BugGrabber across both builds (1772 to 1778).

**Limits.** All 280 Lua suites, 56 Python tests and the OpenMap replays
passed. This change avoids refused panel requests. It leaves the initial
automatic opening path in place. No spell input, dungeon, combat,
controller or ElvUI transfer in this live pass. The reported cast warning
remains unresolved. Use the [Spanish comparison steps](FOREVER-13-ES.md)
to compare two independent sessions on this build.

## December 15 | forever-13 warning context

Private Beta 51 build `1e4bed62`, ZIP SHA-256
`37e1deacf3596df567c71c73de62b8f5259973941ae69b921f5431b020fcc460`.
Only the opt-in diagnostic and build labels changed in the package.

**Source review.** Both supplied stacks pass through the
[cast handler](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_Game/Mainline/EventImplementation.lua#L57-L74).
The [item-target handler](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_Game/Mainline/EventImplementation.lua#L527-L533)
also signals ItemContextChanged. Dungeon capture now groups all Lua
warnings by which events shared their client timestamp (cast only,
target only, both, neither). The first warning includes combat state,
session restore requests and container shows, plus bag opens and closes
during capture. Time coincidence alone cannot identify a slow listener.
The reporter's grouped counts cannot establish how many buttons ran.

**Live controls on Forever 1.60.1.71427.** Same druid, DefaultUI++ 0.8.2,
expanded OpenMap, native combined backpack and herb pouch. Reloaded
with Baganator disabled for this character. For the second run, closed
both bags, reloaded, confirmed they stayed closed and used Shift+B.

| Opening | Capture | Restore requests | Container shows | Offhand fields | Secure fields |
| --- | ---: | ---: | ---: | ---: | ---: |
| Automatic | 15.12 s | 1 | 2 | 66 | 0 |
| Manual | 16.96 s | 0 | 2 | 0 | 66 |

Both captures accepted the target event and showed zero spell changes,
target updates, warnings and Offhand ticks over 50 ms. Field counts
were stable at both ends. The difference concerns the last write to
`itemContextMatchResult`. Neither run measured callback cost.

**Live regression checks.** With native bags open, enabled Baganator 874
again and reloaded. The populated backpack restored and stayed open on B.
Closing it with X persisted through reload. B reopened it at its original
position. After a full client restart and manual span, fixed crops of
the map, quest header, bag header and detached chat controls matched
byte for byte. Character stayed closed until C reopened it with no
measurable shift. The addon list matched the original byte for byte.
Only the session number changed in BugGrabber (1766 to 1772).

**Limits.** The 280 Lua suites include simulated warning bursts and mixed
event order. All 56 Python tests and the OpenMap replays passed. Neither
live control reproduced the reported timeout. No spell input, dungeon,
combat, controller or ElvUI transfer in this pass. Use the
[Spanish test instructions](FOREVER-13-ES.md) for the reporter comparison.

## December 15 | forever-12 delayed backpack restore

Tested `d992e73e`, private Beta 51 ZIP SHA-256
`1a35a946ec7801314743a3551152464d8589ec81315c22689a5f3308cfd10ce5`.
The installed Forever addon matched the package. No changes to the
Companion, third-party addons or saved preference schema.

**Regression.** Before the change, the saved backpack could reopen even
when the player closed it during the 0.10 s lock or 1.5 s startup delay.
The same timer could request bags after combat started. Forever now
checks current intent, profile, display and provider ownership before
opening. A combat-delayed request gets another check after combat.
If a separate bag's toggle enters combat, the loop stops and leaves
the remaining bags for the player to open.

**Simulation.** Both timer delays cover withdrawal, changed profile,
lost span, disabled restoration, reserved input, replacement provider,
logout, combat and reentry. The separate-bag test enters combat on
the first toggle. All 280 Lua suites and 56 Python tests passed.

**Live, Forever 1.60.1.71427.** On a level 26 druid with DefaultUI++ 0.8.2
and Baganator disabled, the populated native backpack returned on reload.
Closed it with X. To exercise the timer deterministically, set the
combined bag's open marker through `Canvas:SetWorkspacePanelOpen`, called
`Canvas:RestorePersistentFrames("lock")` and immediately cleared the marker.
The queue flag was true at 06:06:45. After the timer it was clear, the
bag stayed closed and native requests stayed at one. Repeating without
withdrawing the marker reopened the backpack and took requests to two.
This controlled in-client check used Offhand methods. It did not require
a human to click within the timer window.

**[Backpack handoff](../tests/compatibility/forever-backpack-beta51-d992e73e.json)
and [workspace restart](../tests/compatibility/forever-workspace-restart-beta51-d992e73e.json).**
Re-enabled Baganator 874 for the character with the native backpack open.
The populated replacement restored before bag input. B kept it open, X
closed it across reload and B reopened it at the original position.
The expanded OpenMap 0.8.19 window, quest header, backpack and detached
Chattynator controls matched their earlier captures after quitting,
relaunching via Battle.net and spanning with Companion 2.1.9-beta.7.
Character stayed closed until C reopened it at its previous position.
The addon list matched the backup byte for byte. Only the session count
changed in BugGrabber (1761 to 1766). No blocked action was observed.

**Limits.** No live combat, spell input, controller, collapsed map or
ElvUI transfer in this pass. Normal automatic opening still uses the
Blizzard bag API. The reported timeout remains unconfirmed. Use the
[Spanish comparison steps](FOREVER-11-ES.md) to collect both traces on
the same build and keep the full first warning for each.

## December 15 | forever-11 warning comparison

Private Beta 51 ZIP SHA-256
`2b0c3d1a917c521de5295a898c696fcf1a90b83ac1f6b8ab86b5499189260cd0`.
The only runtime difference from forever-10 is the opt-in Forever capture
in `Core/InteractionDiagnostics.lua`. No change to how bags open or how
the game dispatches item callbacks.

When a dungeon capture includes warnings, **Shared timestamps** counts
distinct `GetTime()` values observed on both a spell change and a Lua
warning. The next two counts include only warnings and spell changes in
those groups. Peak warnings is the largest warning count in a shared
group. The events can arrive in either order. Equal displayed times
rounded to two decimals can represent distinct samples. Event delivery
can also span samples. The counts include warnings from any source and
cannot assign a callback or prove causation. No arguments, keybindings,
spell names, character IDs or error messages are read by the listener.

Compare two fresh UI sessions as in the [native bag trial](#december-15--forever-71427-native-bag-comparison-on-forever-08).
The manual trial now flags a restore request in that session even when
the request preceded the capture. Check that `req=0` and that the visible
bag counts match the restored trial. Keep a screenshot of each result
before reloading. See the [Spanish test steps](FOREVER-11-ES.md).

**Offline evidence.** All 280 Lua suites and 56 Python tests passed.
The installed candidate matched the ZIP and the event replay passed on
the extracted package. The event replay covers a 100-warning burst, either
delivery order, interleaved bags, a timer stop, rereading, unavailable
events and an earlier restore request. The pinned ElvUI 16.04 replay now
runs Offhand Copy with a synthetic compatible layout through ElvUI's
distributor and mover reader. The player frame and first bar transfer,
the second bar stays excluded, the source remains intact and repeating
Copy finds no moves. The fallback preview yields the expected anchors.
No active Blizzard layout was changed. Live ElvUI Copy and fallback
writes, a live warning trace and reporter confirmation remain open.

### Live checks on forever-11, Forever 1.60.1.71427

Tested commit `f423bea5` and the ZIP above with DefaultUI++ 0.8.2,
Companion 2.1.9-beta.7, keyboard and mouse. OpenMap was closed during
both native trials. Baganator was disabled for the character. Each trial
started in a fresh UI session with the same Combined Backpack and Herb
Pouch visible by the time capture began.

| Trial | Duration | Requests | Shows | Offhand fields | Secure fields |
| --- | ---: | ---: | ---: | ---: | ---: |
| Automatic restoration after reload | 16.57 s | 1 | 2 | 66 | 0 |
| First manual Shift+B after reloading closed | 17.71 s | 0 | 2 | 0 | 66 |

Field counts agreed at both ends. Neither capture saw a spell change,
warning or Offhand tick over 50 ms. The attribution difference also
occurred with the map closed. This identifies a comparison for the
reporter. It does not identify the slow callback or establish that
the timeout is fixed. Shared timestamps still need a live warning.

**[Backpack](../tests/compatibility/forever-backpack-beta51-f423bea5.json).**
Re-enabled Baganator 874 with the native backpack visible. On reload the
populated backpack appeared on Offhand before input. B kept it open.
Closing with X survived reload. B reopened it at the original position.

**[Full restart](../tests/compatibility/forever-workspace-restart-beta51-f423bea5.json).**
Restored the expanded OpenMap 0.8.19 workspace, quit and relaunched via
Battle.net. After spanning, the map, quest log, Baganator and detached
Chattynator controls returned to their positions before panel input.
Character stayed closed, then reopened on Mainhand at the same position.
Collections remained unloaded. The addon list matched the backup byte
for byte. Only the session number changed in BugGrabber (1755 to 1761).
No new blocked action was observed. This run covered one expanded-map
restart. It did not exercise controller input, combat, merchant use,
ElvUI transfers or the collapsed map.

## December 15 | Forever 1.60.1.71427 suite HUD checks

Live on a level 26 druid with keyboard and mouse, Companion 2.1.9-beta.7,
a 4000 × 2560 span and a 2560 × 1440 Mainhand on the right. Private
Beta 51 packages matched their installations in the compatibility checker.

| Build | ZIP SHA-256 |
| --- | --- |
| forever-09 | `3717fc54cd281f2fa6fdefcbfcc22f95c756f675c96bd31fb6045931c8e75afc` |
| forever-10 | `89f902154c4ffa0c17af66ca05ad3d1dab309b356e88aef4ca8a09266056e967` |

**DefaultUI++ 0.8.2 on forever-09.** In `/offhand dpp preview`, Fit
accepted the Centered bars with about 28 pixels of space below them.
Copy from Mainhand with only Action Bars 1 and 2 checked closed the gap
on the new profile. After `/reload` both bars were flush and Copy proposed
no repeat move for them. A separate Fit import of seven positions then
reported 11 of 11 inside after reload. This includes hidden-unit estimates.
The native editor opened via `/offhand dpp` with the guide centered on
Mainhand. An earlier attempt encountered combat and the busy guard. The
player recovered the character before testing resumed in a safe location.

**ElvUI 16.04 on forever-09.** With DPP and Baganator disabled for the
character, `/offhand elvui preview` proposed only Action Bar 4. Back left
the source selected. Review warned of 115 excluded custom settings. A new
Fit profile activated and all six visible rows reported inside after reload.
Copy and Blizzard fallback both offered Resume HUD setup. The saved DPP
layout matched geometry but failed the ownership check. No Blizzard layout
was rewritten. Copy from Mainhand recognized the layout again on returning
to DPP on forever-10.

**ElvUI editor regression.** In `/offhand elvui`, select Loot / Alert
Frames outside Mainhand and show the nudge panel. On forever-09 the Fit
button was missing. Live `IsProtected()` returned false for AlertFrameMover
and the panel, true for ElvUIParent. On forever-10 Offhand measures the
parent separately. Fit appeared, moved the alert frame onto Mainhand and
disappeared. Lock cleared the guide. The mover stayed at the same screen
position after reload and reopening the editor. The protected Pet Frame
still showed only the native nudge panel. The vendor code was unchanged.

**Cleanup and limits.** Restored both source profiles and removed the
disposable copies. Restored the DPP recents and ElvUI character history.
Reopened Baganator and OpenMap, then exited the test client. The character
addon list matched the backup byte for byte. BugGrabber changed only its
session number (1747 to 1755). This run did not verify ElvUI Copy or fallback
writes, hidden units in play, combat safety, the reported spell timeout
or the backpack and workspace restart release scopes.

## December 15 | Forever 71427 native bag comparison on forever-08

Live test on the selected level 26 druid, 4000 × 2560 span, portrait
workspace on the left, Companion 2.1.9-beta.7 and DefaultUI++ 0.8.2.
OpenMap 0.8.19 stayed visible throughout because the map toggle was
locked. This differs from the closed-map protocol below. No combat,
dungeon, spell or action-button input. Baganator 874 initially handled
the bags (zero native restore requests or shows). Disabled it for this
character and used the native Combined Backpack and Herb Pouch.

Each row used `/offhand diag dungeon <label>`, then `/offhand diag dungeon`.
Counts agreed at both ends. All rows had zero observed spell changes,
warnings and Offhand ticks over 50 ms.

| Trial | Session requests | Shows | Visible bag fields attributed to Offhand | Secure |
| --- | ---: | ---: | ---: | ---: |
| restored after reloading with both open | 1 | 2 | 66 | 0 |
| closed after Shift+B | 2 | 7 | 0 | 0 |
| gear with the character pane visible | 2 | 7 | 0 | 0 |
| manual Shift+B after that verified close | 2 | 9 | 66 | 0 |
| manual first Shift+B after a fresh reload with bags closed | 0 | 2 | 0 | 66 |

An explicit close during setup led to another restore request. B alone
left the Herb Pouch visible (12 fields), so the matched pair used Shift+B
with unchanged request count. The gear and bar probes counted no fields
even with the character pane open. Those controls are inconclusive.
The temporary bag toggle change was reversed. Verified both keep-open
preferences true and Baganator visible after the final reload. Used
`/quit` for the test client only.

A manual reopen in the same session is not an independent control. For a
reporter comparison, use two fresh UI sessions, one with the native bags
restored and one with them closed through reload and opened manually.
Check the request count is zero for the manual session. Repeat the same
reported action and bar page in both, saving each trace and the first
full warning before the next reload. This test isolates a difference in
item field attribution. It cannot identify the slow callback or confirm
that restoration caused the warning.

## December 15 | DaylightUI profile changes for forever-09

Integrated [PR #211](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/211)
through `c3dbcb29`. DaylightUI 2.8.6 source and simulated tests cover
copy creation, reuse, slot verification, missing layouts, failed writes,
and preserving the original on failure. The installed version was 2.8.5.
Still needed on 2.8.6 with a disposable profile and a free layout slot:
run `/ohdaylight apply`, confirm the new profile and moved bars after
reload, reapply without a duplicate, then check the original and the
other spec. Repeat at the layout cap and check that no rewrite occurs.
The live bag observations above belong to forever-08 only.

## December 14 | forever-08 native bag comparison

Private addon build `593f8bac`, SHA-256
`17e183b0cd39c016a1c2cae10201a994702dd80c417a3e271eb8cb49df63f54d`.
The [71427 source update](https://github.com/Gethe/wow-ui-source/commit/28a0b3411eda620d36866662e04400b8d27cdd2f)
changes only version.txt from 71346. The local installation previously
matched forever-06 except for Companion state. The four changed Lua files
and six QA manifests were replaced. The generated files stayed in place.
All 280 simulated Lua suites and 56 Python tests passed. Five focused
Lua suites passed again with the extracted package and test fixtures.
The backpack and restart release checks still need fresh live evidence.

With native bags, keep the map closed. Start with bags open on the
workspace and the character panel closed, reload once, and let the layout
settle. Do not reload between trials. Each command starts a separate
capture. End each with `/offhand diag dungeon` outside combat. Use the same
action and bar page if repeating the original report. A UI-only comparison
without any spell changes measures opening state alone.

| Command | Conditions |
| --- | --- |
| `/offhand diag dungeon restored` | Offhand reopened the saved bags. Skip if they stayed closed. |
| `/offhand diag dungeon manual` | Close and manually reopen the same bags using the normal binding. |
| `/offhand diag dungeon closed` | All containers and character panel closed. |
| `/offhand diag dungeon gear` | Only character equipment open. |
| `/offhand diag dungeon compare` | Print the latest completed trial per label for this UI session. |

Labels describe the intended setup. Check start and end counts. Session
`req` counts Offhand native opening requests, including failed requests.
`shows` counts native ContainerFrame.OpenBag notifications regardless of
opener. One request can show several containers. A manual reopening should
increase shows without increasing req. Verify equivalent visible bag counts.

The three groups cover native container items, the bag bar and character
equipment. Each group lists Offhand-attributed, secure, other and unknown
itemContextMatchResult fields in that order. An asterisk marks partial
container coverage. [Blizzard updates the field on show and on refresh](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_ItemButton/Shared/ItemButtonTemplate.lua#L12-L33).
[Field attribution](https://warcraft.wiki.gg/wiki/API%3Aissecurevariable)
cannot establish callback registration ownership or execution time. Named
trials sample fields only at their boundaries outside combat. The ordinary
capture skips this probe. Never enable taintLog for this Forever test.

## December 14 | forever-07 spell timeout diagnostic

Two Spanish reports (100x and 10x) show the same Offhand execution-time
warning in the item-context dispatch. Only the longer stack shows
`ACTIONBUTTON12` and `UseAction`. See the Forever 71346
[action button](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_ActionBar/Shared/ActionButton.lua#L112),
[spell handler](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_Game/Mainline/EventImplementation.lua#L73)
and [callback loop](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_SharedXMLBase/CallbackRegistry.lua#L207-L214).
The screenshots do not confirm the client build, the active spell, the
slow callback or bag visibility. Keep this separate from map panning.

Use the [dungeon capture](#capture-a-report) twice. Keep the map closed
and use the same action and bag addon. Compare bags closed with bags
already open. Read each trace after combat and save it before starting
the next. Include the first full warning from each run. If reproducible,
repeat with Offhand alone and native bags. Record the action in slot 12
on the active bar page, including whether it was a macro or an item.

Only during the capture, count all LUA_WARNING events without reading
their text. The first and last times are relative to capture start. The
Offhand tick count is the change in the client's CountTimeOver50Ms metric
over the entire capture. Unsupported or reset counters show unavailable.
Neither measure identifies the callback or ties a warning to a particular
tick. Container visibility is sampled at boundaries, with combined and
additional native containers checked outside combat. No live reproduction
or fix is claimed. The installed forever-06 remains the comparison build.

## December 14 | forever-06 combined test build

Build commit `dfaa43dd` combines forever-05, main at `3497e66b` and
suite-hud-9 at `23efb624`. The earlier suite-layouts trial supplied the
narrow OpenMap grip and stale width mode regressions. Keep stock DPP
0.8.2 installed. The developer patch is outside both packages.

| Private package | SHA-256 |
| --- | --- |
| Offhand-v2.1.5-beta.51-forever-06.zip | `0033b37c098c7fcc9b73927a385a8ae377a23c0a2a7d157bbfe3422793695d7e` |
| Offhand-Complete-v2.1.5-beta.51-forever-06.zip | `dbc69459c428778e01724943cdeb1f339e2f4d680a4b324d46fb206da7fe5d7d` |

The Windows bundle includes the identical 294 addon files and verified
Companion 2.1.9-beta.7 executable. Both archives passed readback. The
installed suite-hud-9 was left in place. Its 16 runtime differences are
the two OpenMap bridge files, Core/Init.lua, UI/Options.lua, UI/WhatsNew.lua
and the 11 locales. QA labels differ separately.

All 280 Lua suites, 56 Python tests, six OpenMap replays, the bridge
audit, stock DPP simulation and both profile replays passed. Run the
[Forever release pass](COMPATIBILITY.md#forever-release-pass) on the
new addon ZIP with candidate ID `forever-06`. Check the ElvUI and
DPP transfers separately, including Centered default bar docking,
the OpenMap quest pane in both widening modes on a narrow workspace,
and both download choosers. Backpack and workspace restart receipts
need fresh live runs. No live result is claimed for this build.

## December 14 | forever-05 history

[PR #202](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/202) is included
in local Beta 51 commit `4149453c`. Use the private addon-only package
`dist/forever-05/Offhand-v2.1.5-beta.51-forever-05.zip` with Forever
1.60.1.71346 and Windows Companion 2.1.9-beta.7.

SHA-256 `6a6ba2241fe37822985b28d4d20e56beb163c2541d578ccd9ed928ce96afaf7a`

The 287-file archive matched the commit and a staged extraction. All 278 Lua
suites passed across six manifests. The installed `forever-04` matched its
previous package. Its 14 expected runtime differences from this checkout
are the three URL definitions and 11 locale files. The ZIPs also differ in
the six QA manifest labels and the bundled README. The installed addon and
prior live receipts are unchanged.

### Next Forever pass

1. Compare the installed addon before swapping builds. Preserve the previous
   install and Companion state. Verify the installed `forever-05` against
   the ZIP before opening WoW.
2. In the setup guide's Companion download dialog and again in
   `/offhand whatsnew`, check that Windows opens on Microsoft Store by default.
   Select **Linux · GitHub** in each dialog, copy the address and compare it
   exactly with the URL below. In a browser, check the Install heading,
   package choices and checksums. Switch back to Windows and check the Store
   address. Return to the same guide or release page.
3. Run the [Forever release pass](COMPATIBILITY.md#forever-release-pass) on
   this ZIP. Repeat the backpack handoff, keep-open and explicit close checks,
   then the full quit, login and re-span test. Compare saved and closed panels,
   including OpenMap 0.8.19 and its quest pane. The change to `Core/Init.lua`
   requires fresh evidence for both scopes.
4. Record the actual build, ZIP hash, results and deferred scenarios. After
   the live checks, run the strict check below from the candidate checkout
   against the real Forever installation. Preserve the earlier test history.

Expected Linux URL in both dialogs

```text
https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install
```

```powershell
python scripts/check-compatibility.py --require-fresh-live --candidate-id forever-05 --package 'dist/forever-05/Offhand-v2.1.5-beta.51-forever-05.zip' --installed 'C:/Games/World of Warcraft/_forever_/Interface/AddOns/Offhand'
```

## Previous candidate background

Candidate `forever-04` tested two fixes from the `forever-03` live run.
The earlier candidate extended the [shared addon resilience checks](ADDON-RESILIENCE.md)
from `forever-02` across the [bridge inventory](BRIDGE-AUDIT.md).
Both release scopes now include `Core/AddonResilience.lua`,
`Core/Bridges.lua` and `Core/PopupBounds.lua` in their source fingerprint lists.

Check initial load and a layout change with an alert, a secondary popup,
a bag and a map. Verify a manually added window still yields to a user move.
Check the Narcissus guide after a sizing reset and the MapWise sidebar after
expansion. Reopen Angler's Journal on a short display. Compare
`/offhand diag addons` before and after. Record the exact vendor versions
available for each case and defer any unavailable cases explicitly.

This candidate targets Forever 1.60.1.71346, Interface 16001, with Windows Companion 2.1.9-beta.7. Follow the [Forever release pass](COMPATIBILITY.md#forever-release-pass) for the exact ZIP.

## December 14 | forever-04

Private addon build `b00ae891`, SHA-256
`e53e21d5ba91ccccf2aa66b9de1d5f674794443903adfc77cfd7405415251d9c`.
Compared the installed `forever-03` against the new checkout before the
swap. Only the recovery module and English messages differed in the
runtime source. Preserved the previous install outside AddOns and copied
Companion state into the staged addon. Verified the archive against the
commit and compared it with the new installation.

**Regression coverage.** Both failures reproduced before the fix. The
0.8.19 replay uses OpenMap's own option setter with an open quest pane.
The previous observer only armed a fit on show or span. It now checks a
settled size change at the provider's saved anchor on the existing tick.
The replay also checks deferral during combat and held input, stability
after fitting, and numeric scale opt-out. Mainhand recovery previously
validated only the title. It now reduces the inset when possible, scales
oversized windows and checks all four edges before accepting the move.
The 1149 × 1568 test covers both 0.78 and 0.75, plus an impossible fit.
An additional local Lua sweep varied four widths, six heights, seven
scales and four map sizes. All 560 feasible placements stayed inside the
destination. All 112 cases with a 149-unit destination height failed
without changing the saved point, size or scale. These are simulations.

**OpenMap 0.8.19, API 1.7 passed both regressions.** On Forever
1.60.1.71346 with Store Companion 2.1.9-beta.7 we measured physical
pixels from the lower-left of a 4000 × 2560 span. The 1440 × 2560
workspace was on the left. Mainhand was 2560 × 1440 at (1440, 6).
The custom map size stayed at 1149 × 1568.

- At 04:34:28 with the pane expanded and Auto Fit on, changed widening
  from off to on using OpenMap's own option setter. By 04:34:29 the
  map was at (0, 1038), 1411 × 1493, scale 0.781065. It stayed there
  through 04:34:41 without a reopen or another fit request. The bridge
  reported `setting-body` and 333 reserved units. With two temporary
  holds, scale remained unavailable until the second release.
- After a reload with widening off and the pane closed, the bridge
  reported `setting-outer`. Selected 0.78 and invoked the Mainhand
  recovery action before any pane toggle. At 04:36:46 the whole map
  was at (2203, 6), 1034 × 1411, scale 0.738226. Auto Fit remained off.
  The same rectangle held through 04:36:55. The previous build left
  the bottom at −74. Enabled Auto Fit, opened the pane and switched
  widening on. The expanded 1333 × 1411 window fit at the same scale.
  Dragged the title to the workspace and collapsed the pane.
- After restart one the bridge reported `setting-body` with no reserve
  while collapsed. Applied 0.70 and moved to Offhand before the first
  toggle. Enabled Auto Fit and opened the quest pane. The window
  refitted automatically from 1411 × 1925 to 1411 × 1493 at (28, 1038).
  Dragged it back to Mainhand, where it measured 1333 × 1411. Restored
  widening off and moved it to Offhand. Closed the map using its X and
  reopened it with M.

**Backpack passed.** Disabled Baganator for this character and reloaded.
The native combined bag was open at (901, 20). Re-enabled Baganator 874
with the merchant closed and saved the selection. After reload, populated
Single view appeared at (894, 15) before bag input. The bound B key kept
it there with keep-open enabled. Clicked Close and reloaded. It stayed
closed until B opened it at the original (886, 27). This handoff used
Syndicator 295. [Backpack receipt](../tests/compatibility/forever-backpack-beta51-b00ae891.json)

**Two full restarts passed.** Used `/quit`, waited for process exit,
launched Forever from Battle.net, entered the same character on one
screen and selected **Span WoW Now**. Compared full-size captures before
panel input with a ±10 pixel search. The map and bag headers and detached
Chattynator 249 controls matched at zero offset both times. The expanded
quest pane matched at zero on the second run. Character and Collections
remained closed. C reopened DefaultUIPlusPlus 0.8.2 Character on Mainhand
at (1440, 766), 415 × 553 with zero header offset on both runs. Closed
it with C. UIParent effective scale remained 0.365625.
[Restart receipt](../tests/compatibility/forever-workspace-restart-beta51-b00ae891.json)

| Saved state | Restored map position | Size | Backpack position |
|---|---|---|---|
| Widening on, pane closed | (29, 1007) | 1094 × 1493 | (886, 27) |
| Widening off, pane open | (15, 606) | 1411 × 1925 | (886, 27) |

**Cleanup and limits.** The character addon selections, bag and map
keep-open preferences, automatic scale owner, custom map size and widening
setting matched the backup after clean exit. The saved bag X coordinate
and map anchor differed by less than 0.001 UI unit, and scale by less
than 0.000001. No visible shift. Left Battle.net and Companion open.
`/offhand diag addons` reported 67 integrations, six saved rules and
zero details at start and finish. BugGrabber stayed at 107 records through
session 1729. No blocked action was observed. The taint log predates the run.
Coverage was keyboard only. Controller, other displays, native Character,
combat, instances, merchants, manual rules and reporter acceptance remain
outside this pass.

## December 14 | forever-03 live results

Tested `forever-03` from `6387cc41`, SHA-256
`8d5752570b23b6338ce2893992672320002de0f9517a9c7a739e612ccd93e2fe`.
The installed Beta 50 `suite-hud-2` also had separate HUD editor code.
It was backed up outside AddOns and the generated Companion state was preserved.
The new build prompted for HUD setup. Selecting **Later** kept the current layout.
The keyboard session used Store Companion 2.1.9-beta.7, a 1440 × 2560 left
workspace and 2560 × 1440 Mainhand on the right. Positions below are physical
pixels from the lower left of the 4000 × 2560 span.

**Backpack passed.** With Baganator 874 disabled for this character, the native
combined backpack appeared on Offhand after reload. Re-enabled Baganator with
the bag visible and merchant closed. After reload the populated Single view
was at (894, 15) before any bag input. The bound B key left it there with
`keepBagToggleOpen` enabled. After clicking Close and reloading, it stayed
closed until B reopened it at (894, 15). The initial position before changing
providers had been (886, 27). [Backpack receipt](../tests/compatibility/forever-backpack-beta51-6387cc41.json)

**OpenMap 0.8.19, API 1.7.** With the 1149 × 1568 custom size, widening off
and the pane closed across reload, Offhand reported `setting-outer` and
accepted 0.78 scale before the first pane toggle. Mainhand title recovery
returned success. The map was 1092 × 1491 and the lower edge remained 74
pixels below the desktop after 18 seconds. The [title recovery contract](../Bridges/OpenMap/README.md)
only requires a reachable title on Mainhand. Auto Fit recovered the entire
map at scale 0.73823 with a 1034 × 1411 rectangle. Dragging the title back
to the portrait workspace restored 1411 × 1925 at scale 1.00743.
Opening the pane kept that width. Switching widening on while open added
333 logical units and put the left edge at −190. Combat began during this
transition. The same overflow reproduced out of combat after a fresh launch.

**Open issue when widening changes.** At 04:09:50, explicitly moving the
expanded map to Offhand with widening off left 14.6 pixels on each side.
The provider's own `widenForLog` option setter changed the live setting to
true at 04:09:52. With Auto Fit enabled the 1820-pixel window still started
at −190 at 04:10:04. The bridge reported `setting-body` and its scale
control remained available. Hiding the map and reopening with M at 04:10:16
fitted it at x=0, width 1411. A separate explicit Auto Fit also worked.
This identifies a missing refit after a live change in width. The width
decision itself was correct. Recheck the setting with the pane open on both
sides of the span before recommending a fix for this specific case.

**Widening on, pane initially closed.** After the first full restart,
the saved dimensions were still 1149 × 1568. The contract reported
`setting-body` with zero reserved width. Setting scale 0.70 and moving to
Offhand succeeded before the first toggle. Opening the pane changed the
reserved width to 333 and increased the physical width from 980 to 1264.
Auto Fit produced 1411 × 1493. Two temporary holds through OpenMap's API
made the scale control unavailable until the last release. The rectangle
stayed unchanged. A title drag to Mainhand fitted the expanded map at
1333 × 1411. Restored widening off, moved to Offhand and clicked the
map close button. M reopened the full window with the quest pane expanded.

**Two full restarts passed for the active providers.** Quit fully each
time, launched Forever from Battle.net and entered the same character.
Waited for the single-display UI before manually choosing **Span WoW Now**.
Compared native 4000 × 2560 captures before panel input. The first restart
kept the quest pane closed with widening enabled. The second restored the
original expanded pane with widening disabled. Both kept Baganator and
Chattynator 249 open and Character and Collections closed.

| Physical measurement | First restart | Second restart |
|---|---|---|
| Map position and size | (0, 1038), 1094 × 1493 | (15, 606), 1411 × 1925 |
| Backpack position and size | (894, 15), 531 × 583 | (894, 15), 531 × 583 |
| DefaultUIPlusPlus 0.8.2 Character on C | (1440, 766), 415 × 553 | (1440, 766), 415 × 553 |
| Game and workspace | (1440, 6), 2560 × 1440 and (0, 0), 1440 × 2560 | Same |

The game and workspace matched the live viewport plan within one physical
pixel. Effective UI scale held at 0.365625. Comparing the map header, bag
header and chat controls over ±10 pixels gave the best match at zero offset
on both runs. The second run also matched the quest pane at zero offset.
C reopened the replacement Character pane on Mainhand at its earlier
position. [Restart receipt](../tests/compatibility/forever-workspace-restart-beta51-6387cc41.json)

**Cleanup and limits.** Restored the original backpack coordinates through
the guarded placement and panel save paths after the restart comparisons.
After the final clean quit the saved bag position and character addon list
matched the backup. The OpenMap anchor and 1149 × 1568 dimensions matched
the original with a scale difference below 0.000001. Battle.net and
Companion remained open. The final report showed 67 integrations, six saved
rules and zero active issues. BugGrabber remained at 107 records through
session 1723 with no new entry. No blocked action was observed. The local
taint log predates the run. A separate disabled `Offhand_UserMedia` package
uses schema 1, which both the previous and current reader reject.

The native Character pane, controller, instance transitions, alternate
monitor arrangements, combat safety and manual rules remain unverified.
Narcissus was disabled and MapWise and Angler's Journal were unavailable.
These results cover the local installation. The two release receipts do
not certify the live widening transition or reporter acceptance.

## Why the map broke

The [public API](https://github.com/openmap-world/openmap/blob/bd241ab0569f8c37ac732295188cbb5a3e70d43f/OpenMap/API.lua#L167-L173) exposes docking ownership. Offhand still needs the vendor's window settings to move, size and restore its compact map. OpenMap 0.8.18 and 0.8.19 both use API 1.7. The saved pair of numbers stayed the same while the meaning of the first number changed.

| OpenMap | Meaning of saved width with quest log open | Example for 1152 saved and 333 reserved |
|---|---|---:|
| 0.8.15 | Entire window | 1152 |
| 0.8.16 through 0.8.18 | Map body | 1485 |
| 0.8.19 with widening off | Entire window | 1152 |
| 0.8.19 with widening on | Map body | 1485 |

With the log closed both modes measure 1152. Beta 50 saw no way to distinguish them until the log was opened. It withheld scaling and recovery even after repeated observations. [Window.lua](https://github.com/openmap-world/openmap/blob/bd241ab0569f8c37ac732295188cbb5a3e70d43f/OpenMap/Map/Window.lua#L18-L21) declares the setting on the module. [The width calculation](https://github.com/openmap-world/openmap/blob/bd241ab0569f8c37ac732295188cbb5a3e70d43f/OpenMap/Map/Window.lua#L142) uses its live value.

[Contract.lua](../Bridges/OpenMap/Contract.lua) now checks the active module declaration and the current boolean, independently of the patch label. A leftover saved key alone cannot select the mode. Live geometry still has to agree when a saved size exists. Conflicts use the existing two-sample observation path. Unknown partial widths yield to the provider. Changing modes invalidates stale observations. Restoring a custom size after a vendor reset requires a matching snapshot mode on switchable providers. The ordinary map diagnostics include the API and width decision when the provider is active.

**Future updates**

1. Ordinary CI uses `python scripts/test-openmap-providers.py --warn-latest` to flag an unfamiliar stable Forever ZIP. Only reviewed, SHA-256-pinned source runs in the replay. Promotion still requires `--check-latest` and matching live evidence.
2. Check whether the new release changes the settings schema, width arithmetic, options setter, docking, drag or reset behavior. Add the reviewed source to the [runner](../scripts/test-openmap-providers.py) and expected dimensions to the [replay](../tests/support/openmap-provider-replay.lua). Keep the [future-provider simulations](../tests/openmap-recovery.lua) for unknown versions and incompatible shapes.
3. The durable upstream improvement would be a versioned public getter returning the effective outer rectangle, scale, reserved quest width and ownership, plus a validated placement request and change notification. These are proposed capabilities. Until available, keep vendor assumptions in the bridge and avoid taking a permanent docking hold.

## Verify on Forever

- **Workspace.** With a 4121 × 1440 span and 2560 × 1440 game on the left, reload and enter and leave an instance. Capture `/offhand diag full` before and after settling. WorldFrame and OffhandCanvasFrame should both match their planned rectangles within one physical pixel. The right canvas should begin at 2560 and reach the top. Confirm the effective scale stays at the player's setting. Repeat with stacked and multi-workspace displays, after combat and during a new span. Single-screen mode should leave the background hidden.
- **OpenMap.** For each value of “Widen the window for the quest log”, start with a saved custom size and the pane closed. Before opening the pane, test scale and explicit move. Toggle the pane, change the setting while open, drag between displays, use Auto Fit, reopen, and repeat the restored-window restart and late span. Check the title and the full outer rectangle, including the quest log. Confirm a held window stays under its owner's control until the last holder releases. Record map version, width decision, starting and final dimensions, and any blocked actions.
- **Backpack and persistence.** Run both release scopes on the same ZIP as the map tests. Repeat after a full restart. Keep the existing 0.8.18 record until replacement observations exist.

## Capture a report

Start one capture out of combat. It ends on read, at 120 seconds or after 24 lines. Read again to redisplay the last capture of that type before reload. No payloads, character identifiers or error stacks are collected. Attach the first complete error separately.

| Scenario | Start before the interaction | Finish and display |
|---|---|---|
| Dungeon | `/offhand diag dungeon capture` | `/offhand diag dungeon` |
| Merchant | `/offhand diag merchant capture` | `/offhand diag merchant` |

**Dungeon.** Compare similar pulls with the map closed and open, then vary the bags while holding the map state constant. Repeat with each addon alone. Each combat boundary reports cumulative spell changes, bag events, visible native roots and Offhand follow counters where available. The last spell change has a relative timestamp. Tracked replacement bag counts are sampled outside combat. Zero glide requests rules out an Offhand follow request in that interval only. Count changes cannot identify a slow callback. Keep the item-context and map-pan errors separate.

**Merchant.** Read while the problem is visible, before Restore. Compare MERCHANT_SHOW, next frame, 0.15, 0.75 and 2 seconds, then the final sample or MERCHANT_CLOSED. Check visibility, alpha, anchor, UIParent-unit bounds, containment and whether a saved position exists. A transition from full to partial or outside suggests a later layout change. A missing show event or a hidden root needs a different investigation. Capture `/offhand diag panels` for other roots. The trace never opens, closes or moves the merchant.
