# Compatibility regression baseline

Use the [addon update plan and checks](BRIDGE_UPDATES.md) to identify changed provider files and the relevant retests before advancing a baseline.

[QA9j](audits/forever-reload-1227/qa9j-ellesmere.md) records the EllesmereUI 10.2.7 checks on both Mainhand sides with Align Gamepad Aim on and off, including the native controller bar limitation.

[QA9e](audits/forever-reload-1227/qa9e-release.md) records the backpack and workspace restart checks for the exact QA9e archive. Its receipts apply only to the recorded source and package.

For the [QA7 Gamepad chat prompt](audits/forever-reload-1227/gamepad-qa7.md), test a stable overlap with space to the left of the player. Decline, reload and verify the prompt stays closed. With an undecided character, accept and check the first UI update on each Mainhand. Compare the profile, point, dimensions and player bounds before and after. Try a drag and resize on a disposable profile. Keep the keyboard chat zone and any custom HUD positions intact.

The [Chattynator 250 Gamepad check](audits/forever-reload-1227/chattynator-gamepad.md) starts with a saved keyboard chat zone. On Forever, check the native player frame before and after `/ohpadchat fit`, reload with Align Gamepad Aim on both sides, try a different position and verify that `/ohpadchat off` restores the saved placement. Switch to keyboard mode and confirm the chat zone still works. Compare the provider's saved point and size after closing the client.

The [QA6w Gamepad layout and Formwise checks](audits/forever-reload-1227/mainhand-gamepad.md) cover both Mainhand orientations with Align Gamepad Aim enabled. Start in a fresh single window, span and inspect the druid text before reloading. Then reload the span and shrink the window. A round trip alone can hide both font errors. Use a visible quest tracker for the position check and verify its visibility preference afterward.

The [QA6v aligned aim checks](audits/forever-reload-1227/ellesmere-aligned-aim.md) cover the 10.2.5 Classic side columns on both Mainhand orientations. Check both interface styles with Align Gamepad Aim on. Repeat with Gamepad visibility switches on and off. Verify the chat text and XP bar, the saved Bar 5 point, and tracker and stance button clearance after returning to keyboard mode.

The [QA6d EllesmereUI 10.2.5 comparison](audits/forever-reload-1227/qa6d.md) covers the linked Forever Classic action bars and both visible unit frames with the span on and off. It uses the Beta 55 recovery bridge, which this older checkout predates.

The [QA6g follow-up](audits/forever-reload-1227/qa6g.md) covers the reversed span, spanned disable and re-enable, the native Modern systems and the two default EllesmereUI alerts. It also checks restoration from both sides.

The [EllesmereUI source audit](audits/forever-reload-1227/ellesmere-audit.md) adds a full-suite change check and four optional default positions to the Beta 55 bridge. The [QA6j live comparison](audits/forever-reload-1227/ellesmere-live.md) covers both orientations, startup timing, default and saved widget positions, progress bars and dialogs. See the report for which frames were hidden.

The [QA6p action bar comparison](audits/forever-reload-1227/ellesmere-bars678.md) checks bars 6–8 on both sides with the 10.2.5 Forever provider. Repeat with visibility on, with one custom row, and immediately after resizing before reloading. Check the entire row against the native swing timer, buff area and both portrait positions.

The [QA6s investigation](audits/forever-reload-1227/ellesmere-chat-gamepad.md) adds an older saved pixel grid and native Gamepad UI on both sides. Check the visible message frame, panel, default durability warning and all three optional bars. Save chat on the workspace, reload and check that the custom position survives. Toggle the Chat module separately from Offhand and return to one window.

## Layout backup and span text

Offhand captures the character's original Blizzard Edit Mode layout before login placement. On an upgrade with a recognized generated layout active it looks up the recorded source. A new setup shows the backup result and disclaimer before the welcome page. Keep the original native layout. In **Help & recovery → HUD Backup**, choose **Export Backup** or type `/oh backup`. Choose **Select All**, copy the code and save it outside WoW. In **Esc → Edit Mode → Layout → Import**, paste it and choose a new name to recover the snapshot. **Restore Original HUD** asks before switching to the original layout as it exists today. It does not overwrite edits or recreate a deleted layout. Older backups without a capture date retain their original contents. Keep separate backups of other addons’ profiles.

Disable Offhand in game before removing it. The profile toggle and the in-game AddOns save path try to switch away from a recognized generated layout. They preserve a manually selected layout. On Forever a missing source can fall back to a built-in preset of the same input style. If switching fails, leave combat and choose a layout in Edit Mode. Offhand cannot run after removal or at character selection, snapshot other addons' private settings, or reconstruct an unknown pre-install layout.

[Focused Forever 1.60.1.71619 results](audits/forever-layout-1227/README.md) cover Modern restoration on an existing character and font resizing through a portrait span, reload and return. The [follow-up run](audits/forever-chat-1227/README.md) verified Chattynator 250 recovery, the scaled single-display split after reload and the fresh backup notice through setup step 2. Remaining checks include the following.

1. Start with a named custom layout on a single screen. Verify backup, dismissal, resume and export after reload. Repeat with a preset and a second character. Generate a span layout, return to a single screen, and compare the selected layout and bar positions after the profile toggle and separately after AddOns disable and reload. Check Cancel, manual switching, relog and combat refusal.
2. Repeat DeSync latency, native map coordinates and Moonweaver checks on a physical ultrawide and with OS display scaling. The [DeSync transition retest](audits/forever-desync-1227/README.md) covers pre-reload single-display and portrait changes on Forever with zero mismatched samples. Test opening before and after the resize, reload, return, and re-span. Record font object, point size, effective scale, physical glyph height, wrapping and taint. Check map Shift-click and inherited font updates.

On Forever, disabling Offhand moves a low, bottom-centered Chattynator primary window away from the action bars. Chattynator saves that position in its own profile, which may be shared by multiple characters. Offhand keeps the previous anchor per character for the next active span. Moving or resizing the window while disabled overrides the saved span position. Other chat windows and the shared edit box remain under Chattynator control.

The Lua simulations cover selection, persistence, setup and font refresh calls. Repeat visual and reload checks on other configurations before release.

## Forever Mainhand player and target frames

Creating or refreshing a Mainhand character layout from Blizzard Modern saves the stock player and target anchors relative to the game monitor. This also applies while another HUD displays replacement unit frames. Offhand recognizes the two untouched preset entries together, keeps their spacing and height above the game edge, and checks both positions and custom flags after saving. A refresh of a known alternate character copy can correct that pair without changing the preferred layout. The correction runs during setup or refresh and leaves customized pairs alone.

If a profile restore loses the active character layout's scale record, Offhand can still recognize a Mainhand copy by its native player and target offsets, micro menu and snapped main bar. It adjusts those live anchors for the active HUD scale. This does not recreate ownership, change the preferred layout or save a new Blizzard layout. If the saved anchors have been customized or the layout no longer matches the span, recovery leaves them alone.

The [Forever stock comparison](audits/forever-reload-1227/action-icons.md) tested a targeted save. The [automatic Create and Refresh pass](audits/forever-reload-1227/mainhand-scale.md) and [missing record follow-up](audits/forever-reload-1227/mainhand-metadata.md) tested QA5 candidates on Forever 1.60.1.71619. They verified stock and normal reloads with different root scales on a right Mainhand. The older development checkout has simulation coverage in `tests/forever-mainhand-unit-pair.lua` and `tests/mainhand-placement.lua`. Before release, repeat with a replacement HUD, both monitor orders and a visible target. Check custom anchors, chat, manual spans and blocked or forbidden actions.

On Forever, [stock and addon reloads](audits/forever-reload-1227/portrait.md) briefly showed an empty player portrait and health fill. With a workspace map and Baganator saved open, the tested patch lets the first redraw proceed before reopening Baganator. Keep the map, bags and both together as separate checks. Verify both panels return and that a manual close wins during restoration.

The [QA6 disable and restore test](audits/forever-reload-1227/qa6-lifecycle.md) covers the stock interface, normal addon set and EllesmereUI 10.2.5. Check the active Blizzard layout separately from the preferred layout. A restore offer or a verified active Mainhand copy should prevent contradictory setup guidance. A change of HUD provider can require manual selection.

The [QA6c release checks](audits/forever-reload-1227/qa6c.md) cover the private Beta 55 candidate on Forever 1.60.1.71619. Test the first resize in each direction for EllesmereUI label drift. When restoring the independent workspace, verify that an open map stays visible as Character and Group Finder appear. The live receipts belong to the tested QA6c source. This development checkout has a different runtime.

The [Beta 54 OpenMap investigation](BETA54-OPENMAP.md) covers mixed-height
workspace recovery, closed-map HUD scale changes, Shifter pins and zoom,
interrupted corner resizing and left-Mainhand invite placement.
Its local candidate needs new live evidence.

The [Beta 54 RC2 run](BETA54-RC.md) covers the current Forever backpack and
workspace restart checks with OpenMap 0.8.19.2. It also records the DPP chat
timings and the resize pause after opening Collections. The earlier
[candidate 88 run](HUD-RECOVERY-88.md) covered a reversed span and two
physical workspaces. See the
[community review](COMMUNITY-REVIEW-2026-12-20.md) for outstanding reports.
The [published Beta 53 run](BETA53-LIVE.md) records the earlier portrait setup.
See the [Beta 52 history](BETA52-LAYOUTS.md) for earlier layout checks and the
[Beta 50 and Companion Beta 7 review](BETA50-RELEASE-AUDIT.md) for the
earlier Gamepad UI positioning pass.

## Suite HUD editors

### December 15 Forever 71427

On [forever-18](BETA51-QA.md), applying Fit to the two raised Centered
rows in a disposable DPP profile lowered each by 28 pixels. The lower
edge stayed flush after reload. The original profile matched its backup.
See the same record for OpenMap quest pane tests, Companion links and
the separate ElvUI character layout persistence issue.

[Live results on forever-09 and forever-10](BETA51-QA.md#december-15--forever-160171427-suite-hud-checks)
cover stock DefaultUI++ Centered, ElvUI Fit, the protected-parent editor
regression and profile restoration. The [forever-11 provider replay](BETA51-QA.md#december-15--forever-11-warning-comparison)
covers ElvUI Copy and fallback preview with synthetic frames. The live
client kept its existing DefaultUI++ layout, so ElvUI transfer writes
still need a matching native layout.

### December 14 suite-hud-9

The reporter's Centered screenshot shows about 28 pixels of clearance
under the main band. The saved Centered main bar starts at 27.7 UI units
above the canvas bottom and the second at 101.923. Classic is flush.
The trial 3 verification still matches all six patched DPP files.

The [copy regression](../tests/hud-profile-transfer.lua) exercises the
standard menu anchor, a nonzero Mainhand lower edge, end cap clearance,
default row spacing, custom offsets and a second copy. Check in Forever
with Centered active, select just the main and second bars, then compare
the preview, activated profile and reload. Verify that Fit keeps the
previous profile's saved positions. The December 15 run above covers this check.

### December 14 suite-hud-8

The six reporter screenshots show trial 3 in Move Frames on the right
game display. Classic stacks Focus below Target. Centered, Bottom and
Side place it above Target. Focused and Compact put it to the right.
The outlines show room for units and casts. They cannot establish which
elements overlap in play.

The [stock DPP replay](DPP-UPDATES.md) now supplies hidden Target, Focus,
Pet, Target of Target and Target of Focus frames at 90 percent scale using
the actual solver's zone offsets. All 24 simulated arrangements passed
containment. Five presets also matched a separate game-display solve for
these units. Bottom retains the measured spacing around chat. The mock
review cancels activation if Target appears between clicks. Unresolved,
forbidden, stale or multiply anchored hidden frames stay unavailable.

On stock 0.8.2, compare Fit before and after acquiring a target, setting
focus and summoning a pet. Check both secondary targets and cast bars
after activation and reload. Repeat with saved positions. Stock client
QA remains open. The patched setup retains its previous behavior.

### December 14 suite-hud-7

Offhand-only [stock DPP fitting and update checks](DPP-UPDATES.md) for
Forever 1.60.1.71346. The local stock 0.8.2 replay used the six originals
from the trial 3 backup. Six presets on both sides at 1 and 1.21875
pixels per UI unit passed containment and main bar centering. The test
also compared the first two bars and, except for Bottom, Player and
Target to a standalone solve. Bottom can slide around chat in a new
solve. The adapter retains the measured spacing. Compact's loose XP width
is estimated. The test uses simulated frames. The reporter's trial 3
result applies only to the patched setup. Stock live review remains open.

### December 14 DefaultUI++ Mainhand trial 3

The trial 2 screenshots show clear stance buttons in Centered and the
shorter XP strip clear of forms in Compact. Player placement still differed
from the illustration. Projected onto the right display, the Bottom sketch
puts the Player center near y=2492 and Compact near y=2363. The visible
frame centers are around y=2295 and y=2263 respectively. The Centered
screenshot obscures most of the Player. Its profile has a saved anchor.

The [third DPP trial](../scripts/dpp-mainhand-qa/README.md) on Forever
1.60.1.71346 changes the picture using the active layout solution and
saved unit anchors. It leaves live positioning and Offhand suite-hud-6
unchanged. A verified backup covers six stock DPP files. Only
Style/Pictures.lua and Layout/Zones.lua changed from trial 2. Rehearsed
restoration on a copy. The offline replay compared picture coordinates
with DPP's Player and Target placements for all six layouts, including
a separate custom Centered case. It uses mock drawing frames.

In the client, reload and open `/dpp setup`. Let each hover settle and
compare the miniature to the right display. Check Bottom, Compact, Side
and the saved Centered layout, including the return from another hover.
The reporter confirmed that positioning now looks correct after trial 3.
The response did not identify individual layouts, visibility of Target,
or persistence after applying and restarting. Keep cancellation, unspan,
reopening, combat and those scenarios open. Other pieces remain
illustrative. See the [DPP update process](DPP-UPDATES.md).

### December 14 DefaultUI++ Mainhand trial 2

Reporter screenshots on suite-hud-6 with trial 1 show Step 6 recognizing
the existing Centered profile, offering Finish Setup and an optional
preview. Five frames fit and two could not be measured. The subsequent
chat shows the configuration saved. Verify the profile list separately.
This check tests bounds only. It cannot detect buttons covering each other.

Classic, Centered, Bottom, Side, Focused and Compact hovers all show the
main row centered on the right display. Centered has a saved second row
higher than the template, overlapping druid forms. Compact shows both rows
but the loose XP strip runs under the forms. The setup dialog obscures
parts of the HUD. Hover alone does not verify application or persistence.

The [reversible DPP trial](../scripts/dpp-mainhand-qa/README.md) on
Forever 1.60.1.71346 keeps Offhand suite-hud-6 unchanged. Against the
reported anchors, the simulated Centered clearance went from about
20 pixels of overlap to 10 pixels of space. Compact returned 512 UI units
for the loose kit. The separate installed kit replay selected the half
strip at 624 pixels. All six main rows still centered at x=2720. Verified
stock restore on a copy and the installed DPP files against the backup.

After reload, check Centered with the current profile before opening
`/dpp setup`. Check forms, group frame and cast clearance. Hover Compact
and check that XP ends inside the two rows' width. Leave the hover, cancel
and check the previous positions. Keep changes to presets for a disposable
profile. Application, reload persistence, combat, scale and unspan checks
remain open.

### December 14 suite-hud-6

The reporter found DPP Setup placement much closer on trial 1 and noted
differences in the miniature's frame spacing. DefaultUI++ 0.8.2
Style/Screens.lua draws scaled template pieces and excludes manual moves.
Compare the actual HUD with hover and application on the same profile.

This Offhand QA build checks an existing DPP layout after the Blizzard
step. For a single eligible DPP provider on keyboard and mouse, check an
existing custom layout that differs from Blizzard but fits. Step 6 should
identify the template and profile, list the fit count and recommend Finish
Setup with HUD preview optional. Verify that no new DPP profile appeared.
Try a frame outside Mainhand and check that Fit proposes only affected
rows. Test a changed profile before Finish, hidden units, a cancelled
preview and an explicit Copy separately. See [the transfer guide](HUD-PROFILE-TRANSFER.md#existing-defaultui-layout).

Private ZIP SHA-256
`b9b8b2d51eb9877b309d37ab2addb5e4a3a169d5c722958252ab67adb95208ee`.
The checked QA5 baseline differed in the wizard, three HUD bridge files,
eleven locales and six candidate labels. After backup all 291 static
files matched the QA6 package. The Companion files and local DPP patch
were unchanged. Passed 280 Lua suites, 18 compatibility tests, the bridge
audit and four audit tests, eight profile and OpenMap replays, the DPP
geometry replay and the installed-files simulation. See trial 2 above for
the first wizard observations. The backpack and workspace restart release
checks still need fresh live runs.

### December 14 DefaultUI++ Mainhand trial 1

The reporter confirmed the Step 6 completion behavior on suite-hud-5.
The separate DPP Setup screenshots show the native bars centered near
x=2000 on a 4000-wide canvas, even though the game center is x=2720.
Centered has some correct rows. The screenshots do not establish the cause
of each saved override or cover Compact.

With approval, installed a [local QA patch](../scripts/dpp-mainhand-qa/README.md)
for DefaultUI++ 0.8.2 on Forever 1.60.1.71346. Offhand remains the same
suite-hud-5 ZIP below. Verified the installed package and all four patched
DPP files. The DPP replay used real preset and placement code with mock
frames and nominal sizes. All six layouts matched the standalone display
for the directly compared generated anchors. The simulated main bar center
was x=2720 for each layout. The mirrored and alternate scale checks also
passed. The install and restore rehearsal on a copy recovered all four
original hashes and refused to overwrite an outside change.

After a reload, hover Classic, Centered, Bottom, Side, Focused and Compact
in `/dpp setup` out of combat. Check the top edge, side rows, player frame,
minimap, stance bar and bottom stack against the right display with the
workspace in use. Check hover exit and cancel. On a disposable profile
check application, reload, Move Frames, size changes and unspan. Confirm
custom anchors, linked elements, tracker and tooltip behavior. Combat and
real client behavior remain open. This local patch is outside the release
package. The backpack and workspace restart release checks still need
fresh runs.

### December 14 suite-hud-5

The QA4 reporter showed Copy with an active third profile, five rows
already fitting and two unavailable. Close returned to the Step 6 preview
prompt. The existing verified import callback handled only a new activation.
The new current-profile result requires an unblocked preview, no proposed
moves and at least one matching position. Recheck before returning to
Finish Setup. The wizard still validates the active layout on Finish.

Private ZIP SHA-256
`77e37fb8ceadb4af183b9d35c221f72d4ff4e87c59a4d37921bf959429d8ac0a`.
The QA4 comparison found HUDPreview.lua, HUDProfiles.lua and Wizard.lua
plus the six manifest labels. Verified all 291 static files and preserved
Companion state. Offline runs passed 280 Lua suites, 18 compatibility tests,
four bridge audit tests and eight vendor replays. The installed-files
simulation passed. Verify both Close and Continue setup in Step 6 on
Forever 1.60.1.71346. Check that no extra profile is created. Fresh
backpack and workspace restart receipts remain outstanding.

### December 14 suite-hud-4

Forever 1.60.1.71346 with DefaultUI++ 0.8.2. The QA3 reporter screenshots
showed five contained frames, two unavailable and no layout for Copy.
Saved character data identified Chattynator as the prior owner. The QA3
bridge added seven DefaultUI++ module names without marking them as suite
members. The new ownership test failed on QA3 and passed after registering
the exact names. Only the active character layout with matching geometry
and input mode can use the existing suite takeover path. Losing a previous
owner still requires a layout refresh.

QA4 offers **Copy from Mainhand** when Fit has nothing to move and **Resume
HUD setup** when a matching layout is missing. Check both buttons, review
with a visible target, deselect a row, and confirm actual placement on the
reported span. Verify wizard completion and persistence on reload. No
in-game QA4 result yet.

Private ZIP SHA-256
`c94b9d83cfb0e3c31c2b59dd720059a2cb785ae866c8528a85fdf387541591da`.
The pre-install comparison to QA3 found only the DefaultUI++ bridge, shared
preview and profile logic, and Core/Bridges.lua apart from QA labels.
All 291 static files matched the package after installation. Only the
observation timestamp changed among Companion files. All 280 Lua suites,
18 checker tests, four bridge audit tests and eight provider replays passed.
The preview simulation passed against the installed files. Both live
release scopes still need a fresh pass.

### December 14 combined Beta 51 candidate

Use `suite-hud-3` for [HUD profile QA](HUD-PROFILE-TRANSFER.md) on Forever
1.60.1.71346. The reporter lost `/offhand dpp preview` after the separate
`forever-04` package replaced the suite build. The installed files matched
the archived Beta 51 package. Its manifest and bridge registry lack the
DefaultUI++ adapter. Both addons were enabled in saved configuration.

The combined build starts from `d1b5ba43` and adds the suite HUD changes
from `suite-hud-2`. OpenMap files are identical to `forever-04`. Seven
suite modules were added. The 26 updates cover the registry, center guide,
EllesmereUI and ElvUI adapters, wizard, options, locales and manifests.
AddonResilience and InteractionDiagnostics changed line endings only.
All 291 static files matched the installed package. The installer skipped
Companion files. Only the coverage observation timestamp refreshed.

Private ZIP SHA-256
`a74d4774dbb5de3e8cf468890fb59a312979357f73ee2f8872f1713d3ed24d82`.
Offline checks passed across 280 Lua suites, 18 compatibility tests, four
bridge audit tests, six OpenMap replays and two suite replays. The preview
simulation also loaded the installed manifest and bridge files. Fresh live
backpack and workspace restart passes are required because the package
and Core/Bridges.lua changed. Existing receipts belong to `forever-04`.

For live testing, start a fresh Forever client. Check the QA label and
run `/offhand dpp preview` outside combat. Confirm that the standalone
preview opens. Repeat from the wizard for the Step 6 handoff described below.

### Earlier suite work


Post Beta 50 work on `codex/suite-layouts` targets Forever 1.60.1.71346 with
DefaultUI++ 0.8.2 and ElvUI 16.04. Source review and [simulated editor
checks](../tests/suite-hud-editors.lua) cover the handoff. Live results are pending.

The December 14 comparison against installed Beta 50 found the expected
editor, guide, bridge, wizard, locale and manifest differences. The installation
was left unchanged. The workspace restart receipt needs a new run because
`Core/Bridges.lua` changed. Installed OpenMap 0.8.19 also differs from the
0.8.18 receipt. Recheck its size, quest pane and placement across restarts.

With a supported DefaultUI++ provider, check **Align DefaultUI++**
(`/offhand dpp`) against the [Fit preview](DPP-UPDATES.md). Check both
diagrams and the highlighted review and activation actions. Verify that
closing before activation preserves the profile. Repeat with a fitted
profile after reload and check for spurious proposals at screen edges.

For manual placement, use **Align ElvUI** (`/offhand elvui`) or the
DefaultUI++ manual fallback when profile review is unavailable.
The teal outline marks Mainhand. The gold lines cross at its center. Drag frames
in the suite's own editor. Changes affect the active profile, so use a copy
if you want to keep your single-screen layout. Close the editor to return to
the wizard. Normal `/dpp move` and `/moveui` remain independent.

For ElvUI, click a mover outside Mainhand to show its nudge controls.
Hover **Fit frame to Mainhand** to see the proposed position, then click
to move just that frame through ElvUI. Check for overlap before leaving the
editor. The button skips linked, protected, differently scaled, oversized
or already contained movers. Neither manual
editor imports profiles or creates a Blizzard fallback layout.

### Suite transfer candidate

The private `suite-hud-1` ZIP includes the editor changes, suite profile
adapters, shared EllesmereUI preview and OpenMap 0.8.19 fix. SHA-256
`fd27c264996532c18c4d35ab1c95462e3adcb4279499a4c57d0edd6c74fdca71`.
The extracted candidate passed the compatibility checker with 277 Lua
suites. The 17 checker tests, both profile provider replays and six OpenMap
replays passed. Neither the backpack nor workspace restart live receipt
covers this ZIP. The installed Beta 50 comparison also found the expected
new layout and shared preview files, Options and OpenMap changes.

Run [the offline profile replays](HUD-PROFILE-TRANSFER.md#reproduction-and-acceptance)
and [the dialog simulation](../tests/hud-profile-transfer.lua) before changing
the reviewed mappings. In Forever, use `/offhand dpp preview` and
`/offhand elvui preview`. Check the provider chooser with multiple suites
enabled. Cancel once at profile review. Repeat with an unchecked row,
then check the source and destination names and the actual positions.
For DefaultUI++ verify the active preset, other layouts and bar artwork.
For ElvUI check any filtered settings, linked movers and centered parents.
Reload, switch back to the original, then verify that saving a Blizzard
fallback did not activate it. Include the [OpenMap checks](#openmap-update-checks).

### December 14 reporter feedback on suite-hud-1

The reporter confirmed that OpenMap worked as expected after installation.
This does not establish separate results for both log modes or restart tests.
The DefaultUI++ preview command returned the generic unavailable message.
The most recently saved Forever character's AddOns.txt had Offhand and
OpenMap enabled and DefaultUIPlusPlus disabled. This is saved configuration,
not an in-memory query. Retest with DefaultUI++ enabled after Reload UI.

The follow-up checkout changes the two preview commands to distinguish
missing, disabled and unloaded suites. The installed suite-hud-1 package
predates this diagnostic. The change does not enable addons or edit profiles.

The reporter subsequently reached the DefaultUI++ preview and activated a
new profile. Review was hard to see. The bar centered near x=2360 on a
4000 × 2560 canvas with Mainhand at x=1440–4000. Step 6 still recommended
HUD preview. Two saved imports showed subpixel differences in band and
secondary bar offsets. This is evidence for QA1 only.

### December 14 suite-hud-2

The private addon ZIP has SHA-256
`aef40699e7690b7017f17de0d2fecdb33e85baf9cb9a3563c6f900e40179b8a0`.
The pre-install comparison found the expected six Lua differences in the
DefaultUI++ bridge and layout, ElvUI editor, shared preview and profiles,
and wizard. All 289 static files matched the archived QA1 before backup
and QA2 after installation. The three Companion files were preserved.
All 277 Lua suites, 17 checker tests, six map replays and two suite replays
passed offline. The prior release receipts do not cover this candidate.

On Forever, retest **Copy from Mainhand** with the stock menu-relative bar.
Check for a centered band and stacked row at x=2720 in the reported span.
Verify **Review profile import** shows the selected frames and destination.
Back must cancel review without creating a profile. After **Create and
activate**, verify **Finish Setup** is primary, finishes once and preserves
the selected profile across reload. Check that pixel rounding alone does
not offer another copy. Repeat with custom anchors and the opposite span.

## December 12 merged Beta 50

The [full merge](BETA50-RELEASE-AUDIT.md#full-merge-for-review) from `3d9a01e3`
passed both release checks on Forever 1.60.1.71346. The ZIP contains 285 files.
All 282 static files matched the installed bytes. Companion owns three
generated files. This run used keyboard UI with portrait Offhand on the left.

- [Backpack](../tests/compatibility/forever-backpack-release.json) — Blizzard’s
  combined backpack was open on Offhand before re-enabling Baganator 872.
  On reload Baganator appeared there before any bag key. B kept it open.
  Closing explicitly persisted across reload and B reopened it on Offhand.
  The slight offset on manual reopen cleared on reload.
- [Restart](../tests/compatibility/forever-workspace-restart.json) — After
  quitting the client, launching Forever again and spanning in-world,
  OpenMap 0.8.18, its expanded quest pane, chat and backpack matched the
  previous positions. Character and Collections stayed closed. Reopening
  Character reproduced its position. The best match in each screenshot
  comparison was at zero displacement.
- All five English pages of `/offhand whatsnew` fit on Mainhand. Tab and
  Right navigated the guide and Escape closed it. Two of the six added
  bridges registered with the original selection (ForeverThreat and Manners
  enabled). The bridge error table was empty. See the [individual tests](FOREVER-INDIVIDUAL-BRIDGES-20261212.md)
  for the separate provider runs. The saved selection matched the original
  on exit and BugGrabber had no new entries through session 1700.

## December 12 replacement Beta 50

On Forever 1.60.1.71346 the replacement ZIP from `9e17c9b5` contained
279 files. The local installation matched 276 files byte for byte. Companion
retained ownership of its three generated files. The keyboard workspace
spanned 4000×2560 with portrait Offhand to the left and Mainhand at lower right.

The [backpack record](../tests/compatibility/forever-backpack-beta50-57a2f6c7.json)
is for this replacement. At 10:33:21 the native combined backpack was
visible on Offhand. The test helper paused because its provider lookup
returned nil. The screenshot established the actual native panel. Enabling
Baganator for the same character and reloading with the bag still open
restored Baganator automatically at 10:34:35. Keyboard B kept the bag open at
10:34:47. Clicking the visible Close control closed it at 10:35:23. It was
still closed at 10:35:41 after reload, then B reopened it at 10:35:52.
The small corner offset on manual reopen cleared after reload. This check
used the existing keep-open preference. The QA helper, its saved files and
the original addon selection were restored. The [earlier backpack result](../tests/compatibility/forever-backpack-beta50-c7a755d8.json)
remains available for comparison.

The [workspace restart](../tests/compatibility/forever-workspace-restart-beta50-57a2f6c7.json)
passed on the same ZIP. Character was open at lower left at 10:36:54.
At 10:37:07 Character and Collections were closed, with OpenMap, expanded
quests, chat and Baganator on Offhand. WoW saved at 11:07:28 and was at
character selection when testing resumed. OpenMap saved a 985×1774 body
at scale 0.86577 with top left (25.115, 2389.802). The last saved
BugGrabber session was 1692, with no new entry after session 1644.

The original client exited fully. Companion stayed open. After launching
Forever through Battle.net and entering the same character, the unspanned
2114×1353 window showed the one-screen prompt. **Span WoW Now** restored
the workspace without a reload or a layout change. At 11:38:21 and 11:38:55
the map header, quest pane, backpack header and chat controls each showed
zero measured displacement against 10:37:07. Character and Collections
stayed closed on restore. C reopened Character at 11:38:40 with zero
measured displacement from 10:36:54, then closed it. This run used a
manual in-world span. The earlier Auto-span results are separate.

## December 12 individual Forever bridges

The [live results and retests](FOREVER-INDIVIDUAL-BRIDGES-20261212.md)
update the December 10 checklist below. Forever read only 74 of 87 declared
optional dependencies in the earlier addon. The replacement returned all
88 names including Narcissus. Verify actual bridge registration
as well as visible bounds. General popup recovery can centre a window even
when its provider bridge did not register.

## December 12 Beta 50 workspace restart

The [earlier PC restart record](../tests/compatibility/forever-workspace-restart-beta50-c7a755d8.json)
uses the `858ed5fb` addon ZIP and the rapid-relaunch build of Companion
Beta 7. On Forever 1.60.1.71346 the 08:46:24 screenshot showed Character
at lower left. At 08:46:36 Character and Collections were closed. The
map, expanded quest pane, chat and backpack were open. WoW saved at
08:50:08 before Windows restarted. OpenMap saved a 985×1774 body at
scale 0.86577 and top left (25.115, 2389.802). BugGrabber through session
1641 showed no errors newer than session 1637.

The player returned on the same character without opening panels.
After closing a different installed Beta 7, the verified portable EXE
manually spanned the sole Forever window in world. The 09:09:18 native
screenshot matched the 4000×2560 baseline. The backpack and map headers,
quest pane and chat controls had zero measured displacement. Character
and Collections stayed closed. C reopened Character at its previous
position at 09:09:34 and closed it at 09:09:44. This test covered the
existing chat layout and a manual span after a PC restart.

### Earlier Beta 50 restart and Auto-span checks

The [earlier restart record](../tests/compatibility/forever-workspace-restart-beta50-f9e7a934.json)
covers the [earlier keyboard backpack ZIP](../tests/compatibility/forever-backpack-beta50-f9e7a934.json). The
[previous record](../tests/compatibility/forever-workspace-restart-beta48-pass6.json)
preserves the two Beta 48 timings on build 71139.

On Forever 1.60.1.71346 the original 4000×2560 window covered the left
1440×2560 portrait Offhand and the lower right 2560×1440 Mainhand.
OpenMap 0.8.18 saved a 985×1774 body at scale 0.86577 with its top left
at (25.115, 2389.802) relative to the bottom left. The expanded quest
pane fit inside Offhand. The player confirmed that collapsing and reopening
the quest pane, resizing the map and returning it to its original size,
then closing with X and reopening with M preserved the layout.
The player exited WoW and the earlier Companion.
The portable Beta 7 executable matched the ZIP. An intervening WoW process
exited before spanning and is excluded.

After world entry on PID 49060, **Span WoW Now** restored the original
layout with Align Gamepad Aim off. Before any panel input the native game
screenshot at 07:27:04 matched the 07:13:12 baseline. The map and quest
pane were above Chattynator and Baganator. Character and Collections
remained closed. Pressing C reopened Character in the lower left as in the
07:13:01 baseline, and pressing C again closed it. The comparison used
visible panel edges and existing chat placement. It did not exercise
additional undocked chat tabs.

**Quick relaunch with Auto-span enabled.** The player exited with
the map, quest pane and backpack open. The saved OpenMap size, scale
and position at 07:36:19 matched the first exit. BugGrabber session
1631 had no newer error than session 1623. The next WoW process
(PID 20124) started at 07:36:23. At 07:39 the picker still displayed
“PID 49060 closed · choose a client” with PID 20124 available.
No automatic span occurred. After turning Auto-span back off, selecting
PID 20124 and clicking **Span WoW Now**, the screenshot at 07:40:30
showed the same map, quest pane, chat and backpack. Character and
Collections stayed closed.

The [client selection logic](../Companion/Source/Program.cs) counts a
process even if its window has already closed. A lost selection normally
requires an observed interval with no recognized WoW process before a
new sole launch can be selected automatically. The time of the last save
does not establish when the process exited. The
[selection tests](../tests/CompanionClientSelection.cs) reproduced the
wait when that interval was missing and the reset when it was observed.
All 45 selection checks passed on x64 and x86. A separate in-memory
replay against the verified portable EXE called the selector 15 times
per scenario. Without an observed stop, no client was selected. With the
stop, the new sole client was selected. Both tests used simulated window
identities. They did not time the actual exit.

**Clean launch passed on the packaged Beta 7 executable.** The next
exit saved the same OpenMap geometry at 07:52:32. BugGrabber through
session 1632 had no newer error than session 1623. PID 20124 still
existed without a main window at 07:52:57. It was gone at 07:53:04.
The picker returned to **Waiting for a WoW window…** before the next
Battle.net launch. With the original 15-second delay, Companion verified
the addon at 07:54:56, automatically spanned PID 36316 at 07:55:12 and
confirmed stable geometry at 07:55:18. The player and the 07:57:28
client screenshot confirmed spanning at character selection. After
world entry at 07:58:27, the map, quest pane, chat, backpack and closed
panels matched their original placement. The map displayed the world
view. The check covered frame geometry and visibility, not map zoom.
Auto-span was switched off without removing the span.

## December 12 Beta 50 keyboard backpack pass

The [earlier keyboard receipt](../tests/compatibility/forever-backpack-beta50-c7a755d8.json)
records the `858ed5fb` release ZIP on Forever 1.60.1.71346. Keep-open
was enabled on the active profile. With the bag open, disabling Baganator
for this character and reloading left the native combined bag visible at
08:43:38. Re-enabling Baganator by character GUID and reloading returned
its populated backpack to Offhand before bag input at 08:44:23. Keyboard
B kept it there at 08:44:35.

Invoking the visible Baganator Close button via its Click method closed
the backpack at 08:45:10. It stayed closed through reload at 08:45:59.
B reopened it at 08:46:13. The provider switch briefly placed the bag
nearer the corner. After reopening, the header was 16 pixels right and
11 pixels down from the initial 08:40:05 sample. The saved coordinates
remained (706.9741, 517.8981). The subsequent PC restart reproduced
the reopened position exactly. No Gamepad retest on this archive.

### Earlier Beta 50 keyboard run

On Forever 1.60.1.71346, the [earlier receipt](../tests/compatibility/forever-backpack-beta50-f9e7a934.json)
records the verified `f9e7a934` addon ZIP. All runtime files matched the
installed test build, allowing for the three generated Companion files.
Only the changelog needed updating after the combat text trial. The client
ran in keyboard mode with keep-open enabled, a 4000×2560 span, portrait
Offhand on the left and Mainhand on the right. The running local Beta 7
process differed from the packaged executable.

1. With the character parked, disabled Baganator for this character,
   saved the addon selection and reloaded. Keyboard B opened Blizzard's
   combined backpack on Offhand. Re-enabled Baganator by character GUID
   with the backpack visible, saved and reloaded. Baganator 872 opened
   below OpenMap before any further bag input.
2. Keyboard B left it visible. Invoked the visible single-view close
   button using its Click method, confirmed the empty workspace area and
   reloaded. The backpack stayed closed. Keyboard B reopened it on Offhand.
3. Character opened on Offhand and closed again. OpenMap 0.8.18, its
   quest pane, Chattynator 248 and the backpack were visible at baseline.
   BugGrabber had no new errors through session 1629. The original provider,
   keep-open preference and window visibility were restored.

The [earlier Gamepad test](../tests/compatibility/forever-backpack-beta50-c6810174.json)
belongs to a different ZIP. Gamepad input was skipped on this one.

## Render scale in Display setup

On clients that expose the render-scale CVar, its writable API and its native slider limits, `/offhand` > **Display setup** > **Render scale** offers a slider, percentage entry and presets within those limits. Changes apply to WoW across layouts. The adjacent counter samples WoW's frame rate twice per second while the tab is visible. The control uses the current game setting when reopened.

On December 12, 2026, the corrected presets were tested at a fixed Redridge viewpoint on Forever 1.60.1.71346 in a 2114×1353 single-monitor window. The Offhand counter showed 125 FPS at 100%, 145 FPS at 85%, and 125 FPS after returning to 100%. The slider regression covers the fractional lower limit, both presets, external changes, deferred drag writes and a refused edit.

On the same build, Companion 2.1.9-beta.6 spanned a 1440×2560 portrait Offhand on the left and a 2560×1440 Mainhand on the right. With the map and bags open on Offhand, the counter showed 49 FPS at 100%, 56 at 85%, 62 at 75%, and 49 on returning to 100%. These are individual readings from one viewpoint. The HUD stayed on Mainhand, and the 4000×2560 client bounds and Windows clipping region stayed fixed at every preset. WoW’s Graphics panel independently showed 3400×2176 at 85% with VSync enabled. Companion’s Restore Window action returned the 2114×1353 client to Mainhand and cleared the clipping region. Other monitor arrangements and clients remain untested for this control.

## December 10 Beta 50 preparation on Forever

The installed Forever 1.60.1.71346 addon matched the combined PR #187/#189
checkout at `a58a5803` before this review. Its 265 Lua suites, 24 Python
checks and the three OpenMap provider replays passed. This checkout also
includes PRs #184, #185, #186 and #190. The held PR #188 has its own
audit branch, `codex/pr188-installed-audit`.

The next candidate includes a DungeonsForever mini map position fix and a
popup regression that models Blizzard reanchoring existing dialogs when a
second one opens. The installed addon still contains the earlier
DungeonsForever bridge. Compare the intended candidate with the installation
again before a live run. Preserve the Companion-generated files.

| Installed addon | Live checks remaining for this candidate |
| --- | --- |
| Total RP 3 3.5.7 | Open an addon-centered prompt, add a second native prompt, close both and reuse the slot. Check the toolbar and target frame at their defaults and after dragging. |
| DungeonsForever 2.2.42 | Check the `DF_RELOAD_REQUIRED` offset, mini map close/reopen and a deliberate drag. Exercise the zone orb outside and during combat. |
| Grid2 4.1.17 | Check the fresh position, a deliberate drag and the saved layout after reload. Inspect errors and taint around combat-time position saves. |
| Other PR #187 bridges | Check OpenXP item and target controls beside the guide card across combat. Spot-check Guidelime, Books on Map, Lore Forever, Social Diary and Whisper Messenger. |

Both active release receipts are from build 71139. The workspace restart
receipt used OpenMap 0.8.16. The installed and latest reviewed provider is
0.8.17. The combined candidate needs fresh backpack and restart observations
on 71346 before promotion. [Forever release pass](#forever-release-pass)

## December 12 controller world targeting on Forever

The reporter's screenshot shows Forever 1.60.1.71346, interface 16001, Offhand
Beta 42 and Companion beta 6 with a matching protocol and passing viewport
bounds. Mainhand is (0,322) 2560×1440 and the right workspace is (2560,0)
1080×1920 inside a 3640×1920 window. On Mainhand, the white dot is near
x=1280 and the open ping wheel is near x=1820. The reporter also observed
offset hover tooltips and targeting. The screenshot measures the wheel only.
[Gameplay screenshot](https://discord.com/channels/1491522138371391691/1551335554787057694/1581078212425949237) · [Diagnostic screenshot](https://discord.com/channels/1491522138371391691/1551335554787057694/1581100917451661382) · [Reporter clarification](https://discord.com/channels/1491522138371391691/1551335554787057694/1581099443225362525)

Beta 42 already positions GamepadReticle on Mainhand. Blizzard's ping listener
reads the raw cursor for its target check and a scaled cursor for the wheel.
An offline replay of the build's Lua passed the modeled span-centered cursor
(1820,1152) into the world hit test. At the 60% aim height visible in the
screenshot, the corresponding Mainhand point is (1280,1186). A modeled
single-monitor window put both at (1280,864). The model supplies the cursor
position. It cannot establish which world unit the game selected.
[Ping listener](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_PingUI/Blizzard_PingUI.lua#L218-L225) · [World hit test](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_PingUI/Blizzard_PingManager.lua#L137-L169)

The build declares one limited SetCursorPosition call per gamepad hardware
event for addon code. A supported way to change the persistent native
free-look center has yet to be established. The related issue remains open.
[Input declaration](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/InputDocumentation.lua#L272-L283) · [Issue 22](https://github.com/N4UX-GIT/Offhand-DualMonitor/issues/22)

For live verification, aim at an identifiable stationary unit with map and
bags closed. Compare the dot, ping wheel and actual hovered unit with WoW on
Mainhand alone, then repeat after spanning with the same camera and controller
settings. Record whether the tooltip and intended ping agree in each state.
The reporter's separate Circle/Back observation used Beta 42. Beta 49 includes
the contextual Back changes first released in Beta 48. Test that interaction
with a selected target and an open panel after upgrading.

The private Forever Controller Aim Test 1 compares ordinary and padded spans on
the same two monitors. At the reported 60% aim height, a 4720×1977 client
places the modeled target within one pixel of Mainhand's dot. Windows clips
the drawing area to the two selected display rectangles. The game and workspace
retain their visible sizes. Run `tests/companion-forever-aim.ps1 -FixtureDirectory
<fresh-directory>` to exercise the window readback, clipping, rollback and
addon viewport on a disposable Windows window. The beta 42, beta 49 and
candidate viewport code accepted the emitted bridge at three UI scales.
Live acceptance requires the expected NPC hover and ping target in the padded
span and an accessible workspace. The reporter instructions are in
[`FOREVER-CONTROLLER-AIM-TEST.txt`](../Companion/FOREVER-CONTROLLER-AIM-TEST.txt).

**Local physical-controller check, 12 December 2026.** Forever 1.60.1.71346
ran with the Beta 49 addon, an XInput controller and private Companion build
2.1.9.7101. On the ordinary 4000×2560 span, the tester placed the dot over
the Lakeshire stable master. The X prompt stayed on the NPC during movement.
A ping worked immediately after mouse movement. Subsequent controller pings
returned “Can't ping this.”

The left 1440×2560 portrait display moved temporarily from (−1440,−1114) to
(−1440,−448) alongside the 2560×1440 Mainhand at (0,0). Companion verified
the real 5440×2560 WoW client at (−1440,−448) and published the matching
bridge. On the same NPC the tester confirmed that the X prompt followed,
the targeted ping marked the NPC at the cursor point, and the wheel opened
on the white dot. The original portrait coordinates and 4000×2560 span were
restored, the private Companion exited, and WoW reloaded the UI. On returning
to the world the addon offered the character its existing HUD setup. The
prompt was left open for the player.

The original bottom-aligned layout exceeds this build's padding budget. The
ordinary span at the temporary display position was measured, but controller
targeting was only sampled before the display move and in the padded trial.
The result establishes local targeting on the tested arrangement. The
reporter's right-hand portrait layout and the cause of the mouse handoff
failure still need independent confirmation.

**Integrated Beta 50 and Companion Beta 7, 12 December 2026.** On Forever
1.60.1.71346, the tester aimed a physical XInput controller at Penny, the
Lakeshire stable master. The game reported addon 2.1.5-beta.50. The running
Companion 2.1.9-beta.7 and installed addon matched the candidate from
`16f97a68`. Mainhand was 2560×1440 at (0,0) and the left portrait workspace
was 1440×2560 at (−1440,−448) throughout both observations.

| Controller observation | Ordinary span, 4000×2560 | Test Controller Aim, 5440×2560 |
| --- | --- | --- |
| NPC interaction and world hover | The X appeared over Penny. The tooltip identified the signboard “Missing: Corporal Keeshan.” | The X appeared over Penny and the tooltip identified Penny. |
| Targeted ping | The marker landed about 720 pixels left of Mainhand's center, by the signboard. | The ping marked Penny. The in-game ping history also showed repeated pings naming Penny. |
| Held ping menu | Position unrecorded in this leg. | The tester confirmed the menu opened on the white dot. |

WoW's client bounds and the Companion bridge agreed at each size. After the
comparison, the portrait display returned to (−1440,−1114), WoW returned to
4000×2560, the test Companion exited, and the UI reloaded. This covers the
local left-hand portrait arrangement. The reporter's right-hand setup still
needs its own hardware check.

**Remembered controller aim on the original desktop, 12 December 2026.** On
Forever build 71346 the left portrait display stayed at (−1440,−1114).
With **Center controller aim** enabled, **Span WoW Now** produced a 5440×4225
client. The tester confirmed NPC hover and targeted pings on this layout.
Restarting Companion against a running 4000×2560 span with auto-span enabled
also produced the same 5440×4225 client and bridge. The test restored the
previous auto-span preference. This exercise covered Companion startup with
WoW running. A fresh WoW launch and the reporter’s hardware remain separate checks.

Chattynator 246 had saved its primary window at the bottom-left of UIParent.
In the padded span that corner sat 1665 physical pixels below the portrait
display. After the bridge correction and a UI reload the chat window was
visible on the portrait display again. This character also had both a saved
step-5 calibration resume and an outstanding HUD restoration choice. The
wizard regression covers recovery arriving before and during calibration and
the pending choice returning after calibration closes.

On the same stationary character at 100% render scale, the ordinary 4000×2560 window averaged 53.3 UI updates/s during the first five seconds after entering the world and 70.1 at 30–45 seconds. The controller span at 5440×4225 measured 35.3 and 38.0 over those intervals. Window area rose from 10,240,000 to 22,984,000 pixels. These samples exclude the loading screen.

On the padded layout, keyboard B opened Baganator's single-view backpack below both visible displays. Its top was 496 UI units above the window bottom, while the lower visible display began at 1366. After the bridge correction, the tester opened Bags from the controller radial menu and saw the inventory on Offhand. Keyboard B then closed and reopened it at the same visible position (bottom 1430 UI units).

**Horizontal-only controller trial, Forever 1.60.1.71346.** The original displays remained at the same positions. On the same stationary character at 100% render scale, the 5440×4225 controller span averaged 37.0 FPS over seconds 10–40 after entering the world. Keeping horizontal padding and removing 1665 rows produced a 5440×2560 window with the same verified Windows clipping region. WoW read back `CursorCenteredYPos=0.33984375` while the trial held the drawn dot at the player's original 60% Mainhand height. The window had 39.4% fewer pixels and averaged 55.7 FPS over the same interval.

The tester identified Penny in the hover tooltip. Tap pings failed, including attempts to ping other points, and holding ping produced no wheel. After restoration to 5440×4225, WoW read back 0.6, two controller taps marked Penny and holding ping opened the wheel on the dot. The horizontal-only trial is excluded from the candidate. The Beta 7 checkbox continues to apply the full controller span. Its confirmation compares window sizes against the ordinary span on the selected displays.

**Horizontal CVar check, Forever 1.60.1.71346.** A live probe on the restored full span returned nil for the current value, default and metadata of `CursorCenteredXPos`. Calling `C_CVar.SetCVar("CursorCenteredXPos", "0.5")` returned nil, and a subsequent read still returned nil. The same three reads of `CursorCenteredYPos` returned 0.6. The native console listed 1,908 entries, including `CursorCenteredYPos` and no `CursorCenteredXPos`. This establishes the status of that named public CVar on the tested build.

**Baganator 872 on combat entry, Forever 1.60.1.71346.** Baganator samples the interface style at load. Only Gamepad UI registers a combat-entry handler to trigger `CloseAll` and guards the backpack toggle during lockdown. The internal `BagShow` event can show the backpack directly. Offhand waits for lockdown to end. Keyboard UI and Companion aim alignment do not trigger this recovery.

In the live trace, both `CloseAll` and `PLAYER_REGEN_DISABLED` arrived at the same `GetTime()` while `InCombatLockdown()` was still false. With the timing fix the player confirmed the backpack reopened on Offhand and took gamepad focus.

Beta 50 candidate `795d35aa` uses [Forever's passive popup handling](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_GamepadSharedUtility/FrameControlsManager.lua#L384-L464) for the automatic reopen. An isolated Lua replay preserved character control on the deferred duplicate announcement. The regression suite also exercises both callback orders, voluntary closure, Mainhand placement, disabled persistence, other UI focus, keyboard mode and world changes.

**Live result, 2026-12-12.** On Forever 1.60.1.71346 with Baganator 872, the player confirmed that the backpack reopened on Offhand after every combat cycle they tested. They retained gamepad control of their character throughout. View/Select, manual dismissal and item use without blocked actions remain unverified.

**Gamepad aim guidance on Forever 1.60.1.71346.** On the ordinary 4000×2560 span, the running addon reported a ready two-display layout, aim alignment off and Gamepad UI on. The previous build had recorded the interface style and used chat for its guidance. With the updated addon, setting `InputDeviceInterfaceStyle` to 0 and then back to 1 triggered native UI reloads. The keyboard interface showed no aim prompt. The Gamepad interface showed a dismissible prompt centered on Mainhand with the Companion steps and FPS cost. The window stayed at 4000×2560 throughout. The Lua regression also covers a layout that becomes ready after the mode switch, a blocked notice, and repeated checks for the same mismatch.

**Saved Secondary Area trial on Forever 71346.** A local QA helper read Companion's saved area from disk and enabled it in a temporary settings copy. The left portrait monitor stayed at (−1440, −1114). Its 1440×1701 workspace began 853 pixels below the monitor top, leaving 6 pixels below the workspace. Mainhand remained at (0, 0), 2560×1440. With alignment enabled, the native window was 5440×2093 at (−1440, −261). The Windows region matched exactly the union of Mainhand and the saved area. The addon handoff reported the same visible rectangles in bottom-origin coordinates. A regression replays this layout at three UI scales. On timeout, the test restored the previous window, clipping and original bridge bytes. Physical-controller checks of NPC hover, repeated targeted pings and the held wheel on this custom workspace await tester confirmation.

## December 10 incoming combat text on Forever

On build 71346 with Beta 49 and Companion beta 6, incoming heals appeared
near the top of a right-hand 1920×1080 display beside a left 1080×1920 portrait.
The Offhand-only capture shows Mainhand at (1080, 840) inside a 3000×1920
window, UI effective scale 0.394, and matching WorldFrame bounds. Changing
text-size compensation had no effect on the reported position.
[Reporter’s Offhand-only follow-up](https://discord.com/channels/1491522138371391691/1580427316666834964/1580609687378993385)

Blizzard measures a new pooled line using its absolute bottom or top and then
uses the result as a vertical offset from WorldFrame. Moving the CombatText
container does not move that anchor. In Beta 50 through `c6810174`, the
correction also wrote to Blizzard's shared scroll coordinates.
[Blizzard AddMessage](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_CombatText/Shared/CombatText.lua#L351-L429)
reads both fields immediately before comparing potentially secret numbers.

On December 12, the player measured a secure starting value of 215.999985
before the next message. In BugGrabber session 1623 the count for the
Offhand-tainted comparison at line 364 rose from 70 to 72. The captured
threshold of 517.644204 matches the old scaled origin minus the native
limit (215.99998474121 / 0.36562499403954 − 73.124995). Both failures
preceded the test build.

The first local fix left both scroll fields alone and scaled the line
to world units. The screenshot showed a centered +255 with oversized
digits. An initial text scale adjustment did not survive Blizzard's
[later height assignment](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_CombatText/Shared/CombatText.lua#L393-L404).
Session 1624 saved no further occurrences of the error.

On `605b14e1`, the usual upward and fountain paths adjust only the hidden
anchor. Subtract the world bottom once, then convert to line units.
When the scale difference would place the midpoint on the clamped side
(typically downward scroll), use world units and compensate glyph size
after Blizzard sets the height. The player confirmed normal size on
the revised local build. The regression test rejects the old write and
models repeated height changes. Run `lua tests/forever-combat-text-origin.lua` with the build's
`Blizzard_CombatText/Shared/CombatText.lua` and `CombatTextUtil.lua` as
arguments for the source replay. Both the 840 px and 6 px insets passed
with modeled geometry, including consecutive lines in both directions,
critical heals and fountain scroll. This cannot check client taint or
actual glyph rendering.

**Live result on the local layout, December 12.** The installed Forever
runtime matched `605b14e1` with a 6 px bottom inset. The player reported
normal-sized numbers and confirmed a heal during combat. After healing,
`CombatText.textLocations.startY` remained 215.99998474121 and
`issecurevariable` returned true for both startY and endY. After the
player reloaded, BugGrabber session 1626 had no new error. The previous
count was still 72, last recorded in session 1623. The taint and FrameXML
logs predate this test. The downward fallback, a separate out-of-combat
check and the original raised layout remain unconfirmed on hardware.

On the reporter's layout, check an isolated incoming heal, then several ticks
in succession, both out of combat and during combat. Compare the first line's
position with the character before and after Restore Window and re-spanning.
Record the candidate label, scroll direction and any Lua or blocked-action
error. Live acceptance is pending.

## December 4 manual placement and clarity on Forever

On Forever 1.60.1 build 71139, the installed `beta48-manual-ui-pass-10` ZIP had SHA-256 `682d99fe115dc3c603a918156e66c4b0fdbb8c927d405a9bbc72c479eebad287`. The tester opened the manual guide and saw both display sizes and a 4000 × 2560 side-by-side estimate before opening **Size WoW window**. The sizing dialog used the active gold theme border. Physical mouse selections from both display menus swapped and restored the landscape and portrait assignments. Choosing **Offhand above** changed the estimate on the underlying placement page to 2560 × 4000. After **Square and clear**, **Back to setup** returned to the same placement step. QA restored **Offhand left**. BugGrabber recorded zero errors in session 1388.

With the Windows title bar maximized, the sizing button requested 4000 × 2560 and the dialog reported the 2560 × 1369 client area measured by Windows. Double-clicking the title bar restored a 2114 × 1353 client. Both a native game window-size request and a direct `gxNewResolution` request followed by `UpdateWindow()` yielded 2114 × 1353 in that state. The dialog gives title-bar and edge-drag instructions when the game limits the size. QA returned the window to its original maximized state and verified the original restore rectangle. The saved 2213 × 1416 size was preserved.

On the installed `beta48-clarity-pass-11` ZIP, `/offhand verify` displayed the Classic theme border around **Check display clarity**. Repainting the open dialog with the Gnomish Tinker border and then the player's Classic border changed the outside edge. The reference square and both stripe patches retained their black and white contrast at 2114 × 1353.

## December 4 in-game window sizing on Forever

Forever 1.60.1 build 71139 reported a 2560 × 1440 landscape display and a 1440 × 2560 portrait display. In ordinary Windowed mode the native size request followed by the graphics window update produced these Windows client-area measurements. The two-monitor estimate assumes aligned edges. Only the player can verify the desktop offset.

| Starting condition | Requested | Observed |
| --- | --- | --- |
| Window on the landscape display | 2500 × 1320 | 2500 × 1320 |
| Window on the landscape display | 3300 × 1330 | 2544 × 1025 |
| Window on the landscape display | 2500 × 2000 | 1691 × 1353 |
| Title bar dragged across the seam | 4000 × 2560 | 2114 × 1353 |
| Physically stretched to 3192 × 1796, reduced to 1920 × 1080, then asked to return | 3192 × 1796 | 2405 × 1353 |

The game accepted a larger window from a mouse drag than it could reproduce through its video settings on this desktop. The sizing dialog measures the outcome of each request. A matching live window can be kept as-is. Test the accepted and limited paths independently on other clients and monitor configurations.

The private `beta48-manual-size-pass-9` ZIP has SHA-256 `0af57357f7e58092db676963461f5940f90bf9cff3ffdd1f0e7389dbd2aeca41`. On the installed ZIP, **Try estimated size** requested 4000 × 2560 and displayed the observed 2114 × 1353. **Try Mainhand size** requested 2560 × 1440 and displayed 2405 × 1353 with instructions to finish by dragging. A physical click on **Apply entered size** produced 1920 × 1080. The tester saved it, changed the window size, reloaded the UI, opened **Display setup → WoW window layout → Size WoW window** and restored 1920 × 1080 with one click. Windows independently confirmed the resulting client dimensions. The same button restored a previously saved 2048 × 1152. The test then removed its temporary saved-size entry to preserve the player's existing layout.

Automated coverage also exercises new horizontal and stacked layouts with unequal monitors, switching Mainhand, preserving a confirmed calibration, and cancelling a first-run estimate. The wider backpack and workspace restart release checks are recorded against the earlier candidate. [Size and calibration tests](../tests/manual-window-size.lua)

Forever remained open at its original 2213 × 1416 client size and window origin (116, 0) after cleanup and reload. BugGrabber had no new entries in the installed candidate's completed QA sessions. An earlier development preview recorded one missing `StageWindowLayout` method in session 1382 while its UI and core were being integrated.

## December 4 Beta 48 settings and manual display review

**Settings on Forever.** On build 71139 with the Companion's 4000×2560 span, the seven settings tabs opened on Mainhand. The Character panel's placement preview switched from the portrait Offhand to Mainhand and was cancelled. The open-window picker listed three eligible windows, allowed cycling and exited with Done. The addon browser explained how to move Baganator's backpack and offered a shorter search when a query matched nothing. A physical bottom-right drag enlarged the settings window. It retained that size after closing and reopening. Right-click restored automatic sizing and cleared the profile preference. These are operator checks. First-time player comprehension needs player feedback.

**Final settings retest.** The private `beta48-release-pass-6` ZIP has SHA-256 `1ee26962c98acb5e9bdb5353c2aeadaa72a93e487fffeab549b362bf0c47d0b1`. The installed 246 packaged files matched byte for byte. Three client-generated state and topology files were preserved. On that build, the default World Map card explained OpenMap's placement ownership and linked to Map size & navigation. Browse installed addons brought the actual rows into view. Searching for DeSync and choosing its placement action selected the single DeSync indicator. The tester exited with Done.

**BugSack.** The retained Forever database contained 16 distinct entries since the Beta 47 upload at the start of this review. Ten were local QA chat commands. Twelve occurrences of one Offhand startup error came from Moonweaver asking for viewport geometry before Offhand initialized. The candidate handles that call and has a regression for an early consumer. Two entries identify OpenMap and Blizzard's objective tracker accessing restricted aura data. Three identify Moonweaver's own aura iteration, weapon speed or spell-hit calculations. The weapon-speed and spell-hit records counted 74 and 1,237 occurrences respectively. The installed Moonweaver engine now guards those reads. Recurrence of the provider errors still needs its own reproduction. Other available client databases, including Retail, had no dated entries in this interval. Forever session 1371 also held two earlier truncated QA commands. Session 1372 recorded zero errors during the settings walkthrough. In session 1373 the final build readback succeeded. Chat truncated a settings diagnostic and three later backpack QA commands. Shorter commands verified the results. [Startup geometry regression](../tests/mainhand-placement.lua)

**Manual setup.** The guide reads the current WoW window and each available display's default size. Identify shows the pixel size of each game or workspace region and labels the source. The Forever client reported 2560×1440 and 1440×2560 for the two displays. A size request followed by the game's normal window update produced a 1920×1080 client at the original desktop position. A 4000×2560 request returned to 2114×1353 at (215, 0). Companion's **Span WoW Now** then placed the 4000×2560 client at (−1440, −1114). For an offset layout, the no-drag path on Windows is **Configuration > Test WoW Span > Start test > Keep span**. Custom workspaces can use monitor-local coordinates. Validate other clients and platforms separately. [Companion setup](../Companion/README.md#start-with-standard-layout) · [Display tests](../tests/display-check.lua)

**Pass 6 backpack and full restarts.** The native combined backpack handed off to Baganator 871 across a reload. With the keep-open setting enabled, pressing B kept the backpack open on Offhand. Closing the backpack cleared its saved-open flag. It stayed closed through another reload and reopened on Offhand with B. Across two full Battle.net relaunches, the same saved layout returned when spanning after entering the world and when spanning at character selection. Both restored the open map (1152 × 1547 including the quest pane), backpack and chat on Offhand before panel input. Character and Collections stayed closed. BugGrabber sessions 1374–1377 had zero errors. Session 1378 had zero through startup and one truncated QA command during cleanup. Forever was left open and spanned with the map closed, Baganator open and the original keep-open preference restored. [Backpack receipt](../tests/compatibility/forever-backpack-beta48-pass6.json) · [Startup measurements](../tests/compatibility/forever-workspace-restart.json)

## December 4 OpenMap saved-width checks

On Forever 1.60.1 build 71139, OpenMap 0.8.16 saved a body width of 819 UI units. The quest pane's own frame measured 330 units. OpenMap reserved 333 units for that pane, giving a visible window width of 1,152. The map height was 1,547. The initial measured-width candidate, `beta48-release-pass-4`, preserved the saved layout but declined **Move OpenMap to Offhand** with the pane open. With the pane closed the same command succeeded at width 819. The test restored the player's original anchor. [OpenMap's width calculation](https://github.com/openmap-world/openmap/blob/fa2df50540b31a25c8b4e5ae632e3edc444b2932/OpenMap/Map/Window.lua#L125-L134)

On the installed `beta48-release-pass-5` ZIP, **Move OpenMap to Offhand** succeeded with the pane open, collapsed and reopened. The outer widths were 1,152, 819 and 1,152 respectively. The saved map width stayed at 819, the height stayed at 1,547, and the test restored the player's original top-left anchor. The reviewed 0.8.16 replay now includes the 330-unit pane and its 333-unit layout allowance. [Provider replay](../tests/support/openmap-provider-replay.lua)

Two fresh Forever sessions restored the map and the open quest pane at left 15.1794 with an outer size of 1,152 × 1,547. In the first, the Companion spanned the restored window after world entry. In the second, it applied the span at character selection. The backpack reopened at left 706.974, chat kept its layout, and Character and Collections stayed closed. The Blizzard-to-Baganator handoff, the physical B keep-open setting and explicit close across reload also passed on the installed ZIP. The first restart recorded zero errors. The second recorded two syntax errors from truncated QA chat commands. Shorter probes confirmed the layout. [Workspace restart record](../tests/compatibility/forever-workspace-restart.json) · [Backpack record](../tests/compatibility/forever-backpack-beta48-pass6.json)

## December 4 OpenMap docking on the Beta 48 candidate

On Forever 1.60.1 build 71139, a test used OpenMap 0.8.16's public `HoldWindow` API to hold the visible map for a temporary docking owner. The original `TOPLEFT` to `BOTTOMLEFT` anchor was at (15.1794, 2078.8721). The test moved the held map by (+6, −32) UI units, then invoked the same recovery path used by **Move OpenMap to Offhand**.

On `beta48-release-pass-2`, recovery incorrectly succeeded, changed OpenMap's saved anchor and moved the map away from the holder's chosen coordinates. On `beta48-release-pass-3`, recovery returned `false, "owner"`. The held frame stayed at (21.1794, 2046.8721) with its 1152 × 1547 outer size and unchanged saved anchor. Releasing the last holder returned the map to the original anchor. Explicit recovery succeeded again after release, and the tester restored the player's original saved position. This exercised the live public API with a test owner. Maximizing, minimizing and holding a closed map have separate simulated coverage. [OpenMap hold API](https://github.com/openmap-world/openmap/blob/fa2df50540b31a25c8b4e5ae632e3edc444b2932/OpenMap/API.lua#L163-L173)

The three backpack checks also passed on the installed `beta48-release-pass-3` ZIP. With the saved Baganator open flag cleared first, the Blizzard combined backpack handed off to Baganator 871 on Offhand after re-enabling Baganator and reloading. B kept the open bag visible with keep-open enabled. Explicitly closing the bag cleared its flag, the bag stayed closed through reload, and B reopened it on Offhand at left 706.974. The original bag-key setting was restored. [Current backpack receipt](../tests/compatibility/forever-backpack-beta48-pass6.json)

Both full Battle.net relaunches passed on that same ZIP. After the first login at 2114 × 1353, the Companion applied the 4000 × 2560 span in the world. On the second login, it applied the span at character selection. Before any map or bag input, both runs restored the map at left 15.1794 with the quest log visible inside the 1152 × 1547 frame, and the backpack at left 706.974 on Offhand. ChatFrame1 retained its position and size, Character and Collections stayed closed, and BugGrabber recorded zero errors in sessions 1359 and 1360. [Current workspace receipt](../tests/compatibility/forever-workspace-restart.json)

With the windowed map on Offhand, OpenMap's hold released, and workspace persistence enabled, pressing Escape opened the game menu and left the map visible. After moving the map to Mainhand, pressing Escape closed it. Reopening with M restored the original Offhand anchor and 1152 × 1547 dimensions after the test reset the saved position. The quest pane and Baganator backpack were visible, and the player's bag-key preference was back at its original setting.

## December 4 Forever release candidate findings

**OpenMap width after upgrading to 0.8.16.** OpenMap 0.8.15 saved the entire window width. Version 0.8.16 reads the same field as the map body width and adds the visible quest log when applying the window size. On Moonweaver's Forever 1.60.1 build 71139 profile, the saved width was 1152 and the quest log measured 333 UI units. With the quest log open, the measured width became 1485 and the map crossed the Offhand edge onto Mainhand. The left edge stayed at 15.179 and the scale at 1.0. [OpenMap 0.8.16 window sizing](https://github.com/openmap-world/openmap/blob/fa2df50540b31a25c8b4e5ae632e3edc444b2932/OpenMap/Map/Window.lua#L175-L178)

On this profile, setting the body width to 819 restored the previous 1152 × 1547 outer frame at left 15.179 and scale 1.0, with the quest log visible on Offhand. Both versions store a pair of numbers without a width-format marker, so an arbitrary saved width can also be a deliberate 0.8.16 resize. The candidate measures the full frame for **Move OpenMap to Offhand** and for workspace reopening, and saves the width in the format OpenMap expects. The regression covers a fixed scale, a vendor reapply, opening and closing the quest log and an existing 0.8.15 save. With the old outer-width calculation, the explicit move failed on the reported dimensions. [Window recovery regression](../tests/openmap-recovery.lua)

**Startup errors.** Moonweaver requested the public Mainhand frame while restoring its HUD, before Offhand had selected a profile. The viewport calculation read `db.layoutPreset` while `db` was nil. Early queries now use full-window geometry and the same Mainhand frame updates when the profile is ready. The first reload of the corrected ZIP recorded zero BugGrabber errors in session 1350. A separate startup error occurred when the HUD module registered `SecureAnchorToMainhand` before the bridge registry created `Offhand.API`. The HUD module now initializes the table before registering its method. [Mainhand startup regression](../tests/mainhand-placement.lua) · [Viewport fallback](../Core/Viewport.lua) · [HUD registration](../Core/HUDTransientFrames.lua)

**QA pointer command.** The one-off `QA pointer` slash command called the missing global `MouseIsOver`. The live check found the frame method `MoonweaverHUDFrame:IsMouseOver()` available on this Forever build.

**Backpack release checks.** All three passed on Moonweaver using the installed `beta48-release-pass-2` ZIP, Forever 1.60.1 build 71139, Companion 2.1.9-beta.6 and Baganator 871. With Baganator's previous saved-open flag cleared, the open Blizzard combined backpack handed off to Baganator on the left portrait Offhand after a reload. With the keep-open option enabled, pressing B kept the visible Baganator bag on Offhand. Explicitly closing the bag cleared its saved-open flag. It stayed closed across another reload, then B reopened it on Offhand. The SHA-256 of the pass-2 ZIP was `1d1312bb3ff2222554e145850a28a22302186b43f0f2780852af6a68ef27f736`.

**Full client restart.** Both Battle.net relaunches restored Moonweaver's open map and Baganator backpack on the left Offhand before any panel input. In the first run, the character entered the world at 2114 × 1353 and then spanned. In the second, the Companion applied the 4000 × 2560 span at character selection. Both runs matched the baseline map at left 15.179 and size 1152 × 1547 with its quest log open, Baganator at left 706.974 and ChatFrame1 at 51.4/54.7/609/453 (left/bottom/width/height, UI units). Character and Collections stayed closed. BugGrabber recorded zero errors in the two sessions. The December 1 run separately exercised the native backpack, an open Character pane and detached Prat chats. [December 1 test configuration and results](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/d8844bded73ff48969015a0ecc156cff6c278d6a/tests/compatibility/forever-workspace-restart.json)

## December 4 missing target text and interaction windows on Forever

Master Tempest reported missing text on the main target unit frame on Beta 47 (Forever 1.60.1 build 71139, Companion 2.1.9-beta.6). The screenshots show the target bar and aura icons with a blank name and health label, while overhead nameplates and the player frame still have text. The target labels returned after restoring and re-spanning. The captured viewport matched the lower 2560 × 1440 Mainhand, with a second 2560 × 1440 display directly above. The active and preferred Edit Mode layouts matched.

The reporter saw the issue immediately on activation. The affected-state `/offhand diag panels` capture identifies EllesmereUI Unit Frames as the target provider. The selected target's frame was inside Mainhand at (1365.2, 361.8), with size 180.8 × 55.0 and effective alpha 1.00. The left/right/center/extra text states were `text/unset-or-unavailable/hidden/hidden`. The left label held a readable, nonempty string. The diagnostic could not distinguish an unset right label from a restricted or otherwise unreadable value. It measures opacity on the target frame, so this capture does not establish whether the label pixels were drawn. For comparison, keep the same target selected, restore and re-span, and capture just the `EllesmereTarget=` line once the labels are visibly back. Record whether activation meant clicking **Span WoW Now** or enabling the addon, and the reporter's EllesmereUI Unit Frames version. [Target diagnostic](../Bridges/EllesmereUI/Bridge.lua) · [Earlier Forever target check](#questie-and-hunter-target-checks-on-forever-november-30-2026)

An isolated replay with EllesmereUI Unit Frames 10.0.5 and the Beta 47 scale bridge retained both strings through the reported 0.325 scale and a Restore/re-span cycle. The replay exercises text updates, not game rendering. This vendor version has a first-login workaround for a FontString holding a value while drawing blank. Whether the reporter sees the same rendering behavior on activation remains open. [EllesmereUI scale bridge](../Bridges/EllesmereUI/Scale.lua)

The reporter also described chat settings, merchant and flight-path windows becoming visible on Restore. Capture both displays while the interaction is still open. The Beta 48 source adds the native `ChatConfigFrame`, `MerchantFrame`, `TaxiFrame` and `FlightMapFrame` to the out-of-combat interaction visibility report in `/offhand diag panels`. For visible windows it reports effective alpha, rectangle and display overlap. A replacement addon's window may have a different name. [Panel diagnostics](../Core/HUDRecovery.lua)

**Chat Settings reproduced and retested locally on Forever 71139.** On a 4000 × 2560 span with portrait Offhand on the left, Blizzard's panel manager had already moved the window down to Mainhand (`TOP_OFFSET = -1030.05`). Offhand applied the vertical shift a second time, leaving Chat Settings at bottom −448.59 and top 156.41 in UIParent units. The first private fix still failed because `GetUIPanelAttribute` is local to Blizzard's panel manager on this build. With `beta48-native-panels-2`, the normal `ShowUIPanel(ChatConfigFrame)` path placed the full window on Mainhand at left 1859.29, right 2604.29, bottom 465.46 and top 1070.46. The same bounds held after a UI reload and after a full Battle.net relaunch followed by re-spanning. Master Tempest's merchant and flight-path cases still await live reproduction. [Native dialog regression](../tests/forever-native-dialogs.lua)

For the occasional backpack closure, Beta 47 already prints `Baganator diagnostics` in the same command when Baganator is loaded and combat is over. Capture it with the backpack open on Offhand before pressing Escape. Record whether it was opened manually or by a merchant. Locally inspected Baganator 871 closes a merchant-opened backpack when the interaction ends and preserves a backpack already opened manually. The reporter's Baganator version, the triggering interaction and any relationship to the missing target labels remain unconfirmed. [Baganator diagnostic](../Bridges/Baganator/Bags.lua)

## December 4 Moonweaver HUD, Formwise and native raid warnings on Forever

**Moonweaver HUD.** Moonweaver 1.1.0 relied on WoW's full-window anchor. The local fix saves a per-character position relative to the chosen display on drag release. The character's original HUD position, 49.6301% across and 28.0208% up Mainhand, held after a UI reload, after signing back into the same character in a restored window through a new WoW process, and after applying the span again. In a separate restored-window check, a left-button drag on the unlocked HUD fired both drag handlers and moved it to 51.0492% across Mainhand. The new position survived a reload. The original position and lock were restored after testing.

**Formwise 1.5.0.** An Offhand `Default` profile rule for `FormwiseFrame` placed the stack at (590, 1050) on Offhand. Removing that one rule returned positioning to Formwise and kept the stack beside `PlayerFrame` across a reload and full relaunch. On the restored client their centers were (1372.67, 487.50) and (1339.67, 515.50) in UIParent units. After re-spanning, the centers were (2076.23, 487.50) and (2043.23, 515.50). The rule was still absent. Formwise owns the drag, lock and saved offsets for this arrangement. [Offhand addon window rules](../Core/LearnedAddonWindows.lua)

**Native raid warning.** A local `RaidNotice_AddMessage` preview appeared above the character on the settled span, with `RaidWarningFrame` centered at (2231.83, 954.41) in UIParent units. During the fresh re-span its center was at y≈53 at resize and 0.1 seconds later, then y≈954 at 1 and 3 seconds. All four samples fell on Mainhand. A separate simulation placed Blizzard's stock top anchor in the void before Edit Mode initialized. Moonweaver 1.1.0 renders its own raid utility alert on its HUD and can send a combat summary to ordinary raid chat. The source of the originally reported offscreen message remains unknown. [Forever warning presenter](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_RaidWarning/RaidWarning.lua#L83-L109)

**DeSync warning.** DeSync 1.0.16 displays its warning and recovery text in its own `DeSyncAlertFrame`. With the default offset of +150 UI units on this portrait-left span, the old frame center calculated to about 17 physical pixels above Mainhand. The local DeSync fix anchors that frame to Offhand's public Mainhand frame and uses UIParent when the API is unavailable. DeSync's regression test covers saved offsets, scale, recovery text, and a simulated restore. The local text preview is `/run DeSync:DebouncedTestAlert()`.

Moonweaver confirmed the warning placement on the spanned Forever client on December 4. The screenshot from Nighthaven shows the full `WARNING: DESYNC DETECTED` message centered horizontally above the character on Mainhand.

## December 4 OpenMap closing on Escape

Moonweaver reported that Escape closed the windowed map on Offhand outside combat. The installed candidate was `beta48-window-placement-1` with OpenMap 0.8.15 and workspace Escape persistence enabled. The panel slot at the time of the report is unknown.

Moonweaver confirmed in-game that pressing Escape leaves the windowed Offhand map open on the installed `beta48-map-escape-1` candidate, on Forever 1.60.1 build 71139 with OpenMap 0.8.15.

On build 71139, Blizzard's Escape handler checks five panel slots and then the special-window list. The previous candidate checked four slots when detaching the map. The regression exercises each close path independently and checks native dismissal on Mainhand, when maximized and with persistence off. Run against the two extracted candidate ZIPs, it failed on `fullscreen` in `beta48-window-placement-1` and passed on `beta48-map-escape-1`. The test takes its slot list from the client behavior independently of the addon's implementation. [Forever panel manager](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua#L1134-L1168) · [Escape regression](../tests/forever-map-escape.lua)

When map or Escape handling changes, repeat the physical-key check on the packaged candidate. Out of combat with Escape persistence enabled, press Escape with the windowed map on Offhand. It should stay open. Move it to Mainhand and press Escape again. It should close. If either result changes, capture `/offhand diag panels` with the map open before the failing keypress. The `World Map Escape` line records the binding, panel slot and special-window registration.

## December 3 window placement and resizing on Forever

The combined private Beta 48 candidate is `beta48-window-placement-1`. The package has 249 files. Compared with `beta48-chat-tab-1`, five runtime Lua files changed along with the candidate labels in the six manifests. All 233 Lua suites and 13 compatibility checker tests passed.

Pucval's Beta 47 diagnostics on Forever 1.60.1 build 71139 show a 2560 × 1440 workspace above a 3840 × 2160 Mainhand. The report identifies OpenMap v0.8.16 and OneForAll's window mover. Its Settings and Cooldown Viewer warning identifies overlapping movers for those two panels. The capture contains neither a DingXP frame trace nor a sample taken during a resize.

DingXP 1.3.2 saves its unlocked tracker's position after the drag ends. Beta 47's **Remember a Window** restores the last position saved through the picker when the window next appears. An ordinary drag can therefore leave DingXP and Offhand remembering different positions. On Beta 47, `/offhand window list` identifies which frame was remembered, and **Remember a Window → Update** saves a new Offhand spot. [DingXP 1.3.2 release](https://www.curseforge.com/wow/addons/dingxp/files/9943573)

In a separate report, Moonweaver logged in with the game window restored, then applied the span. The backpack appeared on the left Offhand and OpenMap v0.8.15 opened on the right Mainhand. Offhand retained the saved map position and open flag. OpenMap's saved window position and size were both cleared. The installed OpenMap source clears these values if the saved title cannot be reached on the current screen.

Two Lua regressions cover these placement cases. Dragging a remembered DingXP tracker within Offhand or wholly onto Mainhand updates its saved destination. The tracker grip can resize it without saving a new position. A second test starts on a single display and delivers the display-change events after login. An OpenMap window previously saved open on Offhand returns to its recorded position when OpenMap has lost its own anchor. A closed map stays closed, and a valid OpenMap position takes precedence. In-game confirmation is pending. [Remembered-window regression](../tests/learned-addon-windows.lua) · [Login and span regression](../tests/forever-workspace-restart.lua)

For the resize investigation, the OpenMap regression reproduces one specific interruption. When Blizzard put an open Offhand map back in a panel slot during a corner drag, Offhand briefly hid the map to keep it open through Escape. OpenMap's grip finishes and saves the intermediate size on hide. The candidate waits for the grip to finish before releasing the panel slot. The regression checks the final width on release, an unrelated mouse press, and hiding the map mid-drag. Identifying which window flickered for Pucval still requires its title or a frame-stack capture over the grip. [Escape and resize regression](../tests/forever-map-escape.lua) · [OpenMap 0.8.16 corner grips](https://github.com/openmap-world/openmap/blob/fa2df50540b31a25c8b4e5ae632e3edc444b2932/OpenMap/Map/Window.lua#L322-L350)

## December 3 inaccessible chat on a shorter right-hand display

The reporter's Store Companion 2.1.9-beta.6 capture on Windows 10 build 19045 records a 2560 × 1440 Mainhand at (0, 0) and a 1920 × 1080 Offhand at Windows desktop (2560, 358). The saved selection passed validation. Running the [Companion planner and bridge](../Companion/Source/Program.cs) on those inputs produced a 4480 × 1440 window and a bottom-left workspace of (2560, 2) at 1920 × 1080. Windows scaling was 125% on Mainhand and 100% on Offhand. On the right, 358 rows above the monitor and two below it have no physical display. Moving the shorter display vertically in Windows redistributes the 360 rows.

The two character-selection captures show 1080 rows of content on the right at different heights. WoW draws character selection across the spanned window. Use **Restore Window** to choose an obscured character, then **Span WoW Now** after entering the world. [Character-selection guide](../Website/in-game-setup.html#loading-screen)

Lua simulations using the [viewport](../Core/Viewport.lua), [canvas](../Core/Canvas.lua) and [chat placement](../Core/CanvasChat.lua) code reproduced the planned canvas. A previously saved chat position moved back inside the shorter workspace. A native primary chat window wholly above it recovered to Mainhand under the default chat placement policy. Before the tab correction, a message area centered on Offhand could leave its entire draggable tab above the monitor.

The reporter's later in-world capture used Forever 1.60.1 build 71139, Offhand Beta 47 and 100% Windows scaling on both monitors. Mainhand's actual viewport matched its plan. The planned Offhand was (2560, 82) at 1920 × 1080 in bottom-left physical pixels. The reported scale and native ChatFrame1 rectangle put the message body about 13 px inside Offhand's left edge and 7 px above its bottom edge. Beta 47 recorded `tabShown=yes` without measuring the draggable tab or the input line. It also reported EllesmereUIChat and two anchors on ChatFrame1. The Beta 48 native correction yields to custom chat providers and requires a single anchor. An in-world screenshot with Enter pressed while the issue is visible would identify whether the reporter is missing the tab, messages or input line.

The combined Beta 48 candidate `beta48-chat-tab-1` includes the canvas diagnostic and a correction for Blizzard's primary chat tab on Forever. In the [chat regression](../tests/chat-workspace-persistence.lua), the tab occupied rows 1131 to 1161 above a workspace ending at 1082 in bottom-left coordinates. The candidate lowers the chat by 79 so the full tab fits, preserving its horizontal position. A tab partly reachable on either display keeps its placement. For the in-game check, place General chat near the upper edge of a shorter Offhand in Edit Mode, exit Edit Mode, and try dragging the tab. An in-world retest on the reporter's layout is pending.

For field confirmation, use `/offhand diag full` out of combat while chat is misplaced, before moving the window or applying Auto-Configure. Capture an in-world screenshot and the `Versions`, `Display rectangles`, `Geometry`, `ChatProviders` and affected `ChatFrame` lines. [The canvas-bounds candidate](#december-3-workspace-overlap-after-a-loading-screen) also prints `Offhand canvas bounds`. If the output is off-screen, run the command first and use **Restore Window** to read the captured lines in chat history.

## December 3 workspace overlap after a loading screen

A Discord player reports that reloading or crossing an instance boundary shifts the alignment until they use Auto-Configure. In the supplied 4112 × 1405 image, the world reaches x=2560 in the top 58 rows. Below that, the black region starts at x=2458 where no HUD element obscures the edge. Action buttons remain visible over the strip. The actual display boundary, client build and frame drawing the strip are unconfirmed.

An in-memory run of the [canvas layout fixture](../tests/cards-and-minimap.lua) reproduced the corner in a hypothetical 2560 × 1440 Mainhand. Reducing the parent pixel scale by 4% after placing the workspace moved its upper-left corner from (2560, 0) to (2458, 58), measured from the top left. Reapplying the canvas layout with the updated metrics restored (2560, 0). The [workspace canvas](../Core/Canvas.lua) and [3D viewport](../Core/Viewport.lua) have separate anchors. [Auto-Configure](../UI/OptionsActions.lua) recalculates display settings and reapplies layout, so its success alone cannot identify which moved.

On the Beta 48 candidate `beta48-canvas-bounds-1`, run `/offhand diag full` while the overlap is visible. Click **Auto-Configure** and run the same command again. Send the `Display rectangles`, `WorldFrame bounds`, `Offhand canvas bounds (physical pixels)` and `Geometry` lines from both captures, labeled **before** and **after**. The canvas line compares its actual and planned rectangles. Each gives the left edge, bottom edge, width and height in physical pixels, measured from the bottom left of the game window. The earlier `beta48-baganator-handoff-1` candidate predates this diagnostic.

Include each monitor’s resolution and Windows scaling percentage, which monitor is Mainhand, and how the monitors are arranged in Windows Display settings, including any offset.

## December 3 Forever player results for Beta 48

Moonweaver tested the combined `beta48-daylightui-bags-1` candidate on Forever (Offhand commit `501ef91b`). The player confirmed the map and backpack checks, the dungeon checks (party speech bubble size, party buff icons and combat bag tooltips), the DaylightUI cooldown editor, and DaylightUI bag ownership.

Moonweaver confirmed that Blizzard's backpack was visibly open on Offhand immediately before re-enabling Baganator and reloading. Baganator's backpack stayed closed. The [outdoor bubble measurement](#december-3-outdoor-npc-bubble-height-in-westfall) was supplied on December 4. Combat-login layout still awaits its own evidence. See the [Forever release pass](#forever-release-pass) for current release checks.

The Lua persistence fixture reproduced the reported sequence at `501ef91b`. With Blizzard's backpack saved open on Offhand and no open Baganator record, the reload made zero requests to open Baganator. The character's saved profile also contained a native open flag and an empty Baganator open record. Saved coordinates for both backpacks existed independently of their visibility. [Bag persistence](../Core/BagPersistence.lua)

For the in-game retest on `beta48-baganator-handoff-1`, start with Baganator disabled and reload so the follow-up is running. Open Blizzard's backpack on Offhand, enable Baganator and reload again. Its backpack should open once on Offhand. Close it and reload with Baganator still enabled. It should stay closed. [Restart regression](../tests/forever-workspace-restart.lua)

## December 3 Forever candidate with OpenMap follow and workspace recovery

The private addon `beta48-openmap-workspace-1` includes the previous combined gameplay and DaylightUI changes. Moonweaver reported that restoring the window and spanning again moved the open backpack to Mainhand. B and the map key also closed their windows with both keep-open options checked, out of combat and with both windows visibly on Offhand. The saved character setup uses Baganator 871. The OpenMap install is 0.8.15 on Forever 1.60.1 build 71139.

| Case | Reproduced in Lua | In-game check on this candidate |
| --- | --- | --- |
| OpenMap follow | Enabling follow on an already panned view did not start tracking. Enabling it now requests a glide to the player at the current zoom. | Outdoors, pan away, enable follow, and walk. Pan away again and middle-click to resume. |
| Open Baganator backpack | When the span returned, the bag sampler could discard the stored workspace position during the delay before layout restoration. Single-window recovery could also hide the open backpack. | Leave the bag open on Offhand, restore the window, then span again. The bag should return open at the same Offhand position. |
| B and map key | Changing the workspace bounds while both window rectangles stayed still left their keys assigned to the original toggles. | With both windows on Offhand and combat over, press B and the map key. Both windows should stay open. Close them using their X buttons and check that the same keys open them again. |

These simulations reproduce failure modes consistent with the report. The reporting session's effective key bindings and the native results for this candidate remain unverified.

## December 3 outdoor NPC bubble height in Westfall

In the 4000 × 2560 capture, the two-line speech bubble ends around y=1364 measured from the top of the image. The selected Defias Trapper's name begins around y=1488 and its health bar around y=1506. The gap to the name is about 124 pixels. The bubble and selected Trapper line up horizontally. Chat identifies the speaker as a Defias Trapper, and another unit of that name is visible farther right.

On the installed `beta48-gameplay-cdm-1`, Offhand draws its outdoor replacement centered on Blizzard's outer bubble frame. The stock visual child wraps its own text with 16-unit insets. When the two centers coincide, shrinking the visible body raises its lower edge by half the height difference. The native child's bounds and its center relative to the outer frame were unavailable in this capture. Offhand also scales the visible nameplate contents around their own center. Neither the bubble API nor this screenshot ties a specific bubble to a nameplate. The last saved character configuration makes Offhand the likely renderer. The earlier player-speech check and the separate dungeon font test cover different situations. [Outdoor replacement](../Core/ChatBubbles.lua) · [Nameplate scaling](../Core/Viewport.lua) · [Forever 71139 native template](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ChatBubble/ChatBubbleTemplates.xml#L3-L22)

### Measuring the two bubble bodies on the installed candidate

On December 4, Moonweaver measured `Offhand bubble lift (px) 68` on the combined `beta48-map-escape-1` candidate. This records one bubble's lower border relative to its hidden Blizzard visual child. The chat crop also shows a Stormwind Crier yell. The macro identifies neither the speaker nor the distance to a nameplate.

The follow-up `beta48-bubble-anchor-1` candidate anchors the bottom center of the outdoor replacement to the bottom center of Blizzard's visual child. A regression with different effective scales measured 68 px on the earlier candidate ZIP and 0 px on the new one. The frame relationship follows the native body as text wraps, the scale changes or the speaker moves. To check in-game, use the same macro on a visible outdoor bubble away from the viewport edge. The expected reading is approximately `0` px. Near an edge, Mainhand clamping can move the replacement back onto the screen. [Bubble regression](../tests/chat-bubble-scale.lua)

Moonweaver captured the same two-line Stormwind Crier yell in a restored window and on the span. In the restored view, the native bubble box covers the mounted rider's head, and its tail extends down toward the rider. The smaller spanned box also covers the rider's head. The mount is in a different pose in each crop, so the comparison establishes that the overlap occurs in both modes. The exact difference in height remains unmeasured. The accompanying `Canvas px` readout describes the 1440 × 2560 portrait workspace. The original Westfall report concerns a standing Defias Trapper with a visible nameplate.

The following two chat commands compare the lower border of Offhand's outdoor replacement with the lower border of its hidden Blizzard visual child in the same frame. They use the Forever viewport's physical-pixel conversion. Enter the first command once per reload. The second can be placed on a macro and pressed while a single NPC bubble is visible.

```text
/run function OHBubbleY(f) if not f or f:IsForbidden() then return end local y,s=f:GetBottom(),f:GetEffectiveScale() if not hasanysecretvalues(y,s) and y and s then return y*s*select(2,GetPhysicalScreenSize())/768 end end
/run for _,f in ipairs({UIParent:GetChildren()}) do pcall(function() if not f:IsForbidden() and f.inUse and f.nativeState and f:IsShown() then print("Offhand bubble lift (px)",math.floor(OHBubbleY(f)-OHBubbleY(f.nativeChild)+0.5)) end end) end
```

A positive number is the upward displacement in pixels added by the replacement. A value near zero means the visible and native bodies end at the same height. Silence means there was no readable Offhand replacement to measure. The pixel value excludes the tail, and the commands do not identify the speaking unit or change any frames or settings.

## December 3 combined Forever gameplay and DaylightUI candidate

The private addon `beta48-gameplay-cdm-1` combines the dungeon gameplay changes from `061665c6` with the DaylightUI spell tray correction from `3b414e11`. The installed DaylightUI ActionBars 2.6 still uses the editor's tray offset for placement and drag start. On Forever, open `/cdm` out of combat, find **Search** and **Add by ID** on Mainhand, add a spell, then choose **Done** and reopen the editor. The original reporter's layout has Mainhand above the workspace.

With the installed 2.6 editor functions and simulated frames, a saved Y of 1500 put the tray at Y 2090–2178 before the correction and Y 1684–1772 afterward. Dragging down 10 units moved both edges down 10. All 233 Lua suites and 13 compatibility checker tests passed on the combined source. The remaining editor check is a real spell addition and reopen on Forever.

## December 3 Forever dungeon observations

Moonweaver's four gameplay captures show a 4000 × 2560 window with the portrait workspace on the left and the landscape Mainhand on the right. The installed Forever client is 1.60.1 build 71139. Its viewport, tooltip and chat bubble modules match public Beta 47. The gameplay candidate starts from the Beta 48 integration branch at `81a68f79`. These screenshots are observations from play. The candidate checks below use simulated frames.

| Observation | Finding and candidate behavior | Live check still open |
| --- | --- | --- |
| Layout resumes when combat ends after logging back in | Beta 47 coalesces login layout requests during combat and applies them at `PLAYER_REGEN_ENABLED`. The same transaction sets WorldFrame anchors, scales UIParent and places protected HUD and panels. The Companion controls the Windows window separately. This candidate keeps the combat deferral. | Compare physical window size and the planned and actual WorldFrame bounds during lockdown and after combat. A single post-login screenshot cannot establish which step was late. |
| The dungeon party speech bubble stays large when the slider changes | Beta 47 takes its native instance path before reading the slider. On a mixed-height Forever span, the candidate adjusts the shared dungeon font by the Mainhand-to-window height ratio and the selected percentage. At 100%, 1440 ÷ 2560 gives 56.25% of the original font height. Blizzard retains the world anchor and fixed backdrop padding. This setting covers native NPC and player bubbles in a party dungeon. [Native bubble template](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ChatBubble/ChatBubbleTemplates.xml#L3-L22) | Compare the same party message at 50%, 100% and 150% in a dungeon. On exit, check the outdoor bubble and original native font. |
| The party member's active buffs look enlarged | The two-icon bordered grid beside the party portrait matches Blizzard's `PartyMemberBuffTooltip`. This is a separate, parentless frame containing 15-unit aura icons. The candidate prepares the popup at HUD scale before combat and restores its native scale on unspan. The party buttons retain their own scale and anchors. [Popup and containers](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UnitFrame/Shared/PartyFrame.xml#L42-L59) · [Aura icon template](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UnitFrame/Shared/PartyFrameTemplates.xml#L4-L9) | Hover a buffed party member before and during combat. The candidate's `/offhand diag tooltip` output includes the popup and UIParent scales out of combat. |
| A workspace bag's Scroll of Spirit tooltip appears on Mainhand in combat | The search text matches Baganator. Installed Baganator 871 uses Blizzard's container button template for live Forever slots. Its anchor uses the full window midpoint. Offhand can also carry a Mainhand clamp into combat from a previous hover. On eligible native workspace hovers the candidate opens the card toward that workspace's center and releases a Mainhand clamp only when its insets still match Offhand's last write. Protected slots and custom anchors keep native behavior. [Native slot hover and anchor](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua#L1624-L1634) | Hover a Mainhand unit before entering combat, then hover the same workspace item near the seam. Check both edges of the item tooltip, then hover the unit again. Verify a normal item action and inspect blocked-action and Lua error logs. |

The private addon package is labeled `beta48-dungeon-gameplay-1` and retains the Beta 47 release metadata. All 233 Lua suites and 13 checker tests passed. Seven focused suites also passed against the extracted addon, which matched the candidate runtime. The installed addon has different topology and settings UI files. Current release checks are listed in the [Forever release pass](#forever-release-pass).

## December 3 Beta 48 candidate, DaylightUI cooldown editor

On Forever 1.60.1 build 71139 with Beta 47, a player could import a cooldown layout but could not find the spell tray. The panel report showed a 2101 × 1772 UI with a 2101 × 1182 Mainhand above the workspace. The viewport check passed and the Companion protocol matched. The report omitted the DaylightUI version and both editor and tray bounds. The later BugSack error came from a separate support command calling `Offhand.RunGamepadDiagnostics`, which Beta 47 does not export.

DaylightUI anchors its anonymous tray to the bottom center of the editor. Its saved offsets and drag origin are clamped to the full UIParent. Beta 47 fits the editor overlay to Mainhand. Those two rectangles differ on a span. The candidate fits the offset to the measured editor and tray when DaylightUI lays it out or begins a drag. DaylightUI retains its account-wide saved position. [DaylightUI placement and drag source](https://github.com/dayightt/DaylightUI/blob/082b64fc950f1f144ad57d2f69236af2c00d24f2/DaylightUI_ActionBars/CdmEditor.lua#L678-L733)

A Lua 5.1 simulation used the installed DaylightUI ActionBars 2.5.6 placement and drag functions with the reported dimensions. A synthetic saved Y of 1500 placed the 88-unit-high tray at screen Y 2090–2178 on Beta 47, above the screen top of 1772. On the candidate it occupied Y 1684–1772, the saved Y remained 1500 until a drag, and dragging it down 10 units moved it exactly 10. The default bottom offset of 16 worked in both runs. The automated regression also covers tray growth, a narrower Mainhand and return to a single screen. [Regression test](../tests/bridge-daylightui-layout.lua)

For reporter confirmation, open the affected editor out of combat on Beta 47 and run each line separately. The first line prints the module version, editor anchor and editor bounds. The second prints tray visibility, effective alpha and bounds. Bounds are left, bottom, width and height in UI units. If the tray is absent or already within the editor bounds, capture the first BugSack error raised **while opening the editor**.

```text
/run local f=DaylightUICdmEditor if f then local _,r=f:GetPoint(1) print("Editor",C_AddOns.GetAddOnMetadata("DaylightUI_ActionBars","Version"),r and r:GetName(),f:GetRect()) else print("No editor") end
/run local d=DaylightUI local m=d and d.GetModule and d:GetModule("ActionBars") local e=m and m.ns and m.ns.CdmEditor local t=e and e.Tray and e.Tray() if t then print("Tray",t:IsVisible(),t:GetEffectiveAlpha(),t:GetRect()) else print("No tray") end
```

The candidate passed 231 Lua suites and 13 checker tests. The private addon ZIP labelled `beta48-cdm-tray-1` matched the checkout in the installed-source comparison, and the tray regression passed against its extracted runtime. Its SHA-256 is `3b4a30b00161a55b3ba5e0e0128906ca8200e9e096ef61a42717e1ba8bec8649`.

The candidate still needs a Forever run with the tray visible, a spell added, and the editor closed and reopened on the stacked layout. The [current Forever release pass](#forever-release-pass) describes the combined-package checks.

## December 2 combined Addon Tools and bridge checks

The local candidate combines [PR 169](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/169) at `489e00e8` and [PR 170](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/170) at `4b462e88` with the existing quest-card and Addon Tools changes. Lua tests cover hidden alerts entering Recently seen on first appearance, Dialogue UI discovery yielding between batches and across combat, and Waypoint UI retaining a replacement navigator’s anchor. EllesmereUI and DaylightUI placement checks use simulated frames.

Beta 47 passed 231 Lua suites and 13 checker tests. At the time, the Forever workspace restart recording matched. The release owner waived a new Forever backpack Escape run for Beta 47 on December 2. Its December 1 recording remains available as historical evidence. The quest and map results below apply to the earlier candidate.

## December 1 PR 168 Addon Tools checks

The combined candidate incorporates Kintrok's revision `ae052f76` for Decursive, LibWindow and per-window scanner ownership. All 226 native Lua 5.1 suites and 13 checker tests passed. The extracted addon also passed the focused Decursive and Addon Tools scenarios. The LibWindow suite passed with BetterBags' bundled LibWindow-1.1 revision 18 running against simulated frames.

On Forever build 71139, Decursive 2.9.0-RC5 switched between two disposable AceDB profiles while the game was spanned. Both new profiles placed the main bar and micro-unit frames at the expected Mainhand coordinates. After setting custom positions in the second profile and switching away and back, each retained its own values.

With LibWindow-1.1 revision 18 operating a test window in the live client, a 1.25 scale survived refresh and applied on restore. Switching storage tables preserved each table’s offsets. One timing limitation reproduced on a window that Offhand had repositioned. An external edit changed the stored horizontal offset from 10 to 42, then the library saved the window in the same Lua call before the next bridge refresh. The resulting offset was 10. The library had already overwritten the edit when Offhand received the save callback. [Contributor review](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/168)

On Forever 1.60.1 build 71139, the Settings button opened Addon Tools. Find Addon Windows found OpenMap by title and folder and distinguished a disabled addon from a loaded integration. With Review windows enabled, opening BugSack and then closing it left the window in Recently seen. Technical details identified `BugSackFrame`. After correcting its bridge inventory and display name, a fresh client listed **BugSack** under its built-in integration before the window opened, without offering a second placement rule. RedIsFriend's equivalent registration and Beast Training Tracker's alert have automated coverage. A Hunter learning an ability remains a live check.

The quest and map candidate passed both Forever regression checks. The separate backpack stayed visible and stationary for 15,083 samples across the trainer greeting, course list, ordinary Inspect, early Inspect and targetless Game Menu checks. The early Inspect window opened 0.174 seconds before its matching server response. [Escape evidence](../tests/compatibility/forever-native-real-escape.json)

OpenMap, Character and the backpack returned to their baseline positions on the left portrait workspace within 1.58 seconds of spanning in world and 3.27 seconds of world entry when spanned at character selection. Two detached Prat chats retained their positions on opposite displays and Collections stayed closed. The qualifying sessions recorded zero Lua errors, blocked or forbidden actions, or dropped samples. The staged manifests and archive differed in the display title and QA label. Their load lists and tested runtime sources matched. [Restart evidence](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/d8844bded73ff48969015a0ecc156cff6c278d6a/tests/compatibility/forever-workspace-restart.json)

## December 1 Beta 46 release checks

On Forever build 71139 at 4000 × 2560, physical Escape dismissed the trainer greeting, course list and both Inspect windows before clearing their targets. A separate targetless press opened the Game Menu. Ordinary Inspect showed 15 equipped slots. A second player's Inspect appeared 0.320 seconds before the matching server response and showed 16 equipped slots outside the five native panel slots and special-window list. The separate Blizzard backpack stayed visible and stationary on Offhand throughout all 13,236 frame samples. The five qualifying watches recorded zero hidden, moved or unreadable samples, Lua errors, blocked actions or forbidden actions. A preliminary Inspect watch without a selected player was excluded. [Escape receipt](../tests/compatibility/forever-native-real-escape.json)

Windows Companion Beta 5 restored OpenMap v0.8.15, Character and the separate backpack to their baseline coordinates on the left portrait display. With the span applied after world entry, the panels were back within 1.53 seconds of the first observed span. With the span applied at character selection, they were back within 2.76 seconds of world entry. Collections stayed closed. Both detached Prat 3.9.117 tabs retained their visibility, size and position on opposite displays. Both launches used identical saved settings and received no in-world panel input. All three qualifying sessions recorded zero Lua errors, blocked actions, forbidden actions or dropped samples. [Restart receipt](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/61516bf72b1dbd2b4eda0646e61069cad3712be3/tests/compatibility/forever-workspace-restart.json)

## Post-Beta 45 backpack and Leader Tools checks

On November 30, the default separate backpack on Forever 1.60.1.71139 showed a grey layer over the search box, item slots and currency. Offhand was enabled in a single-window layout. Both the root and its background reported unprotected, the root was user-placed, and Offhand reported no replacement bag owner. MoveMyBags and DaylightUI Bags reported unloaded. The root, background and border levels were 1, 10000 and 499 respectively. Opening the bag and lowering only the background to the root level immediately restored the artwork. The bag was returned to its original closed state. On the post-release candidate, the test raised the closed backpack background to 10000 and opened it through the native backpack API. It remained at 10000 immediately after opening and automatically returned to the root level of 1 within 0.55 seconds. The bag remained visible. The original sequence involving reload, combat or disabling DaylightUI remains unknown.

The Leader Tools setting targets Blizzard’s native party and raid drawer on Forever and Retail. In **Display & HUD > Leader Tools**, **Move position** opens a draggable preview on Mainhand. **Reset position** restores the previous default for that client. Regression tests cover drag and reset, scale, left Offhand, folding, role-dependent drawer height, combat deferral, restore and custom anchors. The [earlier Forever drawer test](FOREVER-PARTY-FLYOUT-QA-20261120.md) covers the default dock. On Forever with the portrait Offhand to the left of Mainhand, a physical drag moved the preview 472 pixels right and 279 pixels down. Reopening **Move position** showed it at the drop point. The native drawer clip moved from (1097.14, 1101.71) to (1456.76, 889.14) in UI coordinates and retained that position through the Escape checks. Live group controls, folding, reload persistence of the custom position, combat and Retail remain unverified.

Forever 71139, 4000 x 2560, physical Escape. Ordinary Inspect showed 10 equipped slots. A different player’s early Inspect appeared 0.262 seconds before the matching response and showed 16 equipped slots. Across five qualifying watches, 9,733 rendered-frame samples found the separate backpack visible on Offhand at (637.62, 142.38), size 178 x 305, with zero hidden, moved or unreadable samples. Each watch recorded zero errors and zero new blocked or forbidden actions. One preliminary early Inspect attempt without an eligible target was excluded. The targetless control opened Game Menu. [Post-release Escape receipt](../tests/compatibility/forever-native-real-escape.json)

Two fresh Forever processes also exercised the post-release candidate with Windows Companion Beta 5, Prat and OpenMap. With a span applied after world entry, the panels returned 1.53 seconds after the first observed span. With a span at character selection, they returned 3.87 seconds after world entry. Both matched the fresh baseline for the map, character pane, separate backpack, closed Collections window and both detached chat tabs. [Post-release restart receipt](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/79a1ae7f2c858877115f8975505b38714cfc44e4/tests/compatibility/forever-workspace-restart.json)

The [November 30 Forever map investigation](FOREVER-MAP-QA-20261130.md) covers the Blizzard World Map and Zone Map, OpenMap, OneForAll, Leatrix Maps, Mapster and the reported Dialogue UI overlap.

## November 30 Beta 45 native Escape check

The public-labelled Offhand 2.1.5-beta.45 ZIP and Windows Companion 2.1.9-beta.5 ran on Forever 1.60.1.71139 at 4000 × 2560. The separate native backpack stayed open inside Offhand at (637.62, 142.38), size 178 × 305. Across eight qualifying watches, 22,906 rendered-frame samples recorded zero hidden, moved or unreadable backpack frames. Baganator and MoveMyBags were unloaded.

| Native window | Result of physical Escape |
| --- | --- |
| Eldrun Stormbreaker’s greeting in Ironforge | The first press closed the greeting and kept the trainer selected. The second cleared the target. The third opened the Game Menu. A separate watch of the trainer’s course list repeated all three results. |
| Ordinary Inspect | The server returned equipment for the selected player. Inspect occupied the native left slot with 16 equipped slots visible. The first press closed Inspect while retaining the same player, and the second cleared the target. |
| Early Inspect on a second player | The visible frame preceded the first matching server response by 0.280 seconds. Ten equipped slots were visible with Inspect outside all five panel slots and the special-window list. The first press closed Inspect and the second cleared the target. |
| No target or interaction window | A separate physical Escape opened the Game Menu with the backpack in place. |

A new observer session swapped the two players and repeated both inspections and the targetless Game Menu check. Ordinary Inspect showed 10 equipped slots in the left slot. Early Inspect appeared 0.275 seconds before the new matching response and showed 16 equipped slots outside the native slots and special-window list. The same Escape order held for both players.

Each qualifying watch recorded zero new blocked or forbidden addon actions. An earlier trainer setup attempt generated one forbidden call from the private QA helper. It was excluded. Both qualifying trainer watches and the final Inspect and menu repeats recorded zero session errors, blocked actions or forbidden actions. Flight paths, combat Escape and equipped bags 1–4 remain outside this check.

Compatibility is a set of tested behaviors, not a promise that every version of
an addon will work. Keep versions, client builds, topology, mode and remaining
gaps attached to each result. Unit tests protect modeled behavior; actual game
interactions and a final package test protect the parts those models cannot
exercise.

## In-game display verification on the earlier development build

On November 29, 2026, the local Forever 1.60.1.71139 client and Companion 2.1.9-beta.4 ran the visual check on a 2560×1440 landscape monitor and a 1440×2560 portrait monitor. The 128×128 outline and both patches of 24 single-pixel lines survived intact in the restored 2544×993 window and the 4000×2560 Windowed span. The dialog cleared the player's answer when the window changed.

Fullscreen (Windowed) produced two visible failure cases. In single-window recovery the desktop enlarged the native square to about 200×228 pixels. The calibration wizard's header button opened the check in the visible Mainhand area. After a reload in the same fullscreen span, WoW accepted the two-display layout while its screenshot was still 2560×1440. The desktop outline looked square, but both sets of fine lines collapsed into thick bands. The dialog showed the window-mode warning. [Cropped reference patterns](../Website/assets/offhand-display-check-comparison.png)

The player judges the final monitor output. The addon's readings give supporting measurements. The reporter's two 1920×1080 displays and other WoW clients have not received this live check.

The first-time guide was also exercised from fresh Forever settings on the same hardware. After the first Companion span, **Check display clarity** opened on the landscape Mainhand while Offhand was still disabled. The preview and game window both measured 4000×2560. Escape returned to **Place WoW**. **Window fits · Reload UI** then opened placement review, where the check could be run again before confirming the layout. [First-span guide capture](../Website/assets/offhand-guide-first-span-clarity-forever.png)

That development build could read a separate placement helper before reload. The single-folder candidate can show the clarity check before reload and uses the confirmed Companion layout once WoW loads it. The new pre-reload path still needs a live check.

The Lua regression suite exercises the **Set to Windowed** and **Still blurry?** actions from the clarity check. It covers a successful mode request, an open Graphics panel, unavailable display settings, and keeping the screenshot checklist visible after Restore Window. A live click through these two new controls on Forever remains pending.

## Addon Tools client support in the development candidate

Retail, Classic Era, progression Classic, and Forever can use **Addon Tools**
when the client exposes addon inventory, frame source, and protection checks.
Choose **Find Addon Windows → Review windows**, then open the addon's window.
Review leaves it in place. With WoW spanned, **Remember a Window** saves an
eligible movable window on Offhand. **Center default windows on Mainhand**
applies to eligible windows that open at the center of the combined displays.
CoA's legacy client and modern clients missing the placement APIs open the
installed-addon browser directly.

In **Addon Tools → Find Addon Windows**, search by addon title or folder and
select a window. **Recently seen** lists the last 24 distinct windows observed
for the current profile during this session. It keeps alerts in the list after
they close. **Technical details** shows the folder and frame names for troubleshooting.
For an eligible fixed window, choose **Place on
Mainhand** or **Place on Offhand**. **Move position** shows an outline you can drag to a
specific spot even while a known alert is hidden. Dropping saves the position
in the current profile. Right-clicking the outline cancels. **Reset position** clears
the override. If another addon has since moved the window, its position takes
precedence.

On Forever, enable **Review windows** and trigger Beast Training Tracker's
alert. Open **Recently seen** and select **Learned ability alert** to check its
destination, change it, or reset it. The same placement controls are available
in the full list as soon as the tracker creates the alert. Other fixed windows can be discovered
while visible. A scan alone leaves their positions alone. Placement requires
a named standalone window with a verifiable addon source and an ordinary,
single anchor. Unknown standalone buttons are listed for identification only.
The hidden alert, drag, reset, competing anchors, and span/restore checks in
`tests/learned-addon-windows.lua` are simulations. A real Hunter learning
an ability remains an in-game check.

The automated client cases use Retail interface 120105, Era 11509, Burning
Crusade Anniversary 20506, and Mists Classic 50504. They exercise the chooser,
finding and remembering a window, reopening it, placing a fixed window on either monitor, reset, and
inventory-only fallback. A separate Canvas initialization regression checks
that the placement timer actually runs outside Forever. Mists Classic
still needs native client verification.

**Burning Crusade Anniversary live check, December 1, 2026.** On 2.5.6 build
70577, the candidate used a 2530 × 1353 game window split 50/50 with Offhand
on the left. **Find Addon Windows** listed two windows from a temporary test
addon. **Place on Mainhand** moved its fixed alert to the right and **Move
position** let the tester drag it to a custom spot on the left. The probe
also verified both placement buttons' underlying actions and reset to the
original anchor. Out of combat at the inn, **Remember a Window → Update**
confirmed the movable window was saved. After a UI reload both windows
reopened at their saved positions and the probe measured both fully inside
the left workspace. The test used a logical split in one game window.

**Retail live check, December 1, 2026.** On 12.1.5 build 70961 at the Stormwind
Embassy, the candidate ran out of combat in a 2114 × 1353 game window split
50/50 with Offhand on the left. In **Find Addon Windows**, filtering for the
temporary test addon returned two windows. **Place on Mainhand** moved the
fixed alert to the right. **Move position** let the tester drag it across
the seam to a custom spot on the left. **Remember a Window → Update** saved
the movable window on Offhand.

The live probe also placed the fixed alert on either side, reset its original
anchor, and reopened the movable window on Offhand. After a UI reload the
probe showed both windows again and measured both fully inside Offhand.
The movable window retained its saved anchor and the fixed alert reappeared
at its dragged position.

**Classic Era live check, December 1, 2026.** On 1.15.9 build 70576 in
Stormwind, the candidate ran in a 2114 × 1353 game window with a temporary
50/50 layout and Offhand on the left. **Settings → Addon Tools → Find Addon
Windows** listed both named windows from a temporary addon. The live probe
verified Mainhand and Offhand placement of the fixed alert, reset to its
original center anchor, and reopening the movable window on Offhand.

Using **Move position**, the tester dragged the fixed alert from Mainhand to
a custom spot on the left. **Remember a Window → Update** saved the movable
window. After a UI reload both windows were shown again without changing
their anchors. Their left/bottom/width/height were (346.06, 513.57, 165, 70)
and (784.98, 1415.92, 165, 70) for the movable window and fixed alert
respectively, both inside the left workspace (right edge 1571.43 UI units).
This was an out-of-combat test using a logical split in one game window.

## Forever addon scanner development history

The scanner builds on the bridge candidate below. The learned-window Lua
fixture exercises inventory with a disabled addon, a load-on-demand window,
review and placement modes, custom and manual positions, bridge precedence,
source changes, a protected descendant, profile changes, bounded enumeration
and the inventory controls. These are simulations.

On November 28, 2026, Moonweaver entered Forever 1.60.1.71139 with the
packaged `scanner-dev4` build from `347d8e8`. In English at 70% UI scale,
the shortcut beside Search opened a centered, divided dialog. Both labels and
descriptions fit. **Find Addon Windows** opened Panel layout and listed 81
installed addons while the scanner was off.

A temporary addon supplied one named, movable window in a separate Offhand
profile. With a 2560×1440 Mainhand and a 1440×2560 workspace, the live
inventory showed **Detected (eligible for Mainhand)** at the original center.
**Auto-centers on Mainhand** coincided with an anchor at (2072.38, 553.14)
in UIParent units, matching the measured Mainhand center. Returning to review
restored the original anchor and displayed **Saved Mainhand rule**. The native
**Remember a Window** chooser action exposed the **+ Add** tag. Activating the
tag displayed **Position remembered**. Popup recovery was disabled in this
profile for these four status checks.

On `scanner-dev4`, popup recovery moved the stock-centered window during review.
Switching on scanner placement afterward left that open window at the recovered
position with a review status.

With automatic placement and popup recovery both enabled before opening the
windows, the scanner identified the fixture and BugSack v12.1.9's
`BugSackFrame`. Both inventory rows read **Auto-centers on Mainhand**, and
both window centers matched (2072.38, 553.14). After each pass, the test
restored the original profile. Companion restored the original window before
the client closed.

The `scanner-dev5` Lua regression exercises that same transition with popup
recovery enabled. A window at the recorded recovery anchor becomes active on
Mainhand and returns to its original zero-offset center on release. A window
with an independently assigned identical offset, a subsequent custom move,
or a recovery record from another profile stays in review. Turning scanning
off also discards the recovery record. These results come from the fixture.

On November 29, Moonweaver ran the packaged `scanner-dev5` (`7695c66`)
on Forever 1.60.1.71139 with Store Companion 2.1.9-beta.4. In a temporary
profile with popup recovery enabled, the native test window stayed eligible
in review at the recovered CENTER offset (548.57, −422.10). Enabling
automatic placement while it was open changed the row to **Auto-centers on
Mainhand** at (2072.38, 553.14) relative to UIParent BOTTOMLEFT. Excluding
the window produced **Excluded from automatic placement**. Allowing discovery and reopening it at the
vendor default restored active placement. After switching back to review,
the test helper changed the recovered offset by (+10, −10). The window kept
the new offset and remained in review. This last move was programmatic.
The helper restored the original profile. BugGrabber session 1172 had zero
errors.

In a stationary session with 83 installed addons, a temporary observer timed
the existing half-second scanner ticker for 12 seconds per mode. Each mode
had a median frame time of 33 ms and a 95th percentile of 34 ms. The tick
times below include discovery passes and idle ticks. The sample describes
this client at about 30 FPS.

| Scanner mode | Ticks | Median tick | 95th percentile tick |
| --- | ---: | ---: | ---: |
| Off | 24 | 0.006 ms | 0.008 ms |
| Review | 25 | 0.328 ms | 0.493 ms |
| Mainhand | 24 | 0.362 ms | 0.543 ms |

After a full exit and Battle.net relaunch, the saved rule appeared inactive
in one window with its original CENTER anchor at (0, 0). Spanning again
activated placement at (2072.38, 553.14). A separate fixture window with a
protected button child never appeared in the scanner inventory. The test
restored the original profile.

In a separate pointer-input run, the native drag-start and drag-stop handlers
fired. The fixture changed from the default center to the user-placed offset
(−500, 224) in one window. The last single-window sample retained that offset.
That drag was performed after the final unspan, so retention across a later
span remains unverified. With automatic scanning enabled and the OpenMap
bridge registered, the map retained its recorded Offhand bounds and the
scanner created no rule for the map. Escape with no target opened the Game
Menu and the native backpack stayed at (637.6, 142.4). Protected gameplay
actions were outside the scanner test.

**Native backpack Escape passed on the same ZIP.** On November 29, a level-1
Shaman tested the 4000 × 2560 span in Ironforge on Forever 1.60.1.71139.
The first Escape closed Eldrun Stormbreaker's greeting and kept him selected.
The second cleared the target. The third opened the Game Menu. Ordinary
Inspect on a nearby player returned 19 equipped items in the native left
panel slot. For a second player, the QA observer opened Inspect before the
equipment arrived. The matching response returned 15 equipped items while
Inspect was outside all five panel slots and the special-window list.
In both inspections the first Escape closed the frame and the second cleared
the player target. Through all three interactions the separate backpack
stayed open at (637.62, 142.38), size 178 × 305, inside Offhand. Baganator
and MoveMyBags were unloaded. The observer recorded zero blocked or
forbidden addon actions.

**Workspace restart passed on the same ZIP.** With OpenMap 0.8.13 and the
native separate backpack, Moonweaver exited with OpenMap, Character and the
backpack open on Offhand and Collections closed. A fresh single-window
login showed all four closed. Spanning after login reopened the three at
the baseline bounds in the table below. A second full relaunch with the
span applied at character selection produced the same result. The observer
read panel state every two seconds. Both relaunches ran without panel input
or UI reloads and recorded zero bridge registry errors. Baganator and
MoveMyBags were disabled for these measurements.

| Panel | Settled x, y, width, height (UIParent units) |
| --- | --- |
| OpenMap | 19.0, 1313.0, 1064.0, 603.0 |
| Separate backpack | 637.6, 142.4, 178.0, 305.0 |
| Character | 33.5, 885.5, 631.0, 484.0 |
| Collections | Closed with saved position (99.81, 1614.29) |

**Scanner controls and dialog borders.** On November 29, 2026, Moonweaver
ran the packaged `scanner-dev6` (`d3a7303`) on Forever 1.60.1.71139 in
English at 70% UI scale. In a 2544×993 game window, **Addon Tools** opened
from Settings and **Find Addon Windows** led directly to the scanner. All
three mode labels and their adjacent explanations fit. Selecting each mode
moved the checkmark. Review prompted the player to open an addon window and
leave it visible for a few seconds. The inventory listed 81 addons. Searching
for `Daylight` narrowed it to 13 and explained how to discover windows for
the disabled DaylightUI entry.

Addon Tools, the setup guide (Placement), and the calibration wizard
(Detection) matched the Settings outer border in Classic Warcraft with Gold
trim. Switching to Blizzard Slate and reopening all three produced silver
borders. The guide and wizard title bars also picked up the silver trim.
The step indicators and primary actions still used gold emphasis in Slate.
This run exercised the controls and their copy in one window. The live
placement measurements above belong to their respective earlier builds.

## Forever bridge development candidate, November 28, 2026

The combined candidate uses Beta 44 revision 2 as its runtime baseline. The
reconciliation commit preserves that source tree and brings the historical
`addon/develop` branch into its ancestry. Review the runtime changes against
`ef2c8cf`. Kintrok's three source heads are ancestors of this candidate.

| Contribution | Included behavior | Check on Forever 1.60.1.71139 |
| --- | --- | --- |
| [145](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/145), `baa3ee9` | Seven Forever addon bridges, vendor integrations moved behind the bridge API, isolated frame matching and late map-fade providers | See the measured versions and cases below. Remaining checks include the Questie tracker, organic gameplay alerts, in-combat positioning, user drag and profile workflows, and swapping the designated Mainhand display. |
| [156](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/156), `2561a51` | Additional stock roots in the shared popup stack follow Mainhand | Open an Add Friend dialog and a real group invite. Check stacking with a second popup and native Escape dismissal. |
| [157](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/157), `b6149dd` | Stock centered windows outside the popup stack follow Mainhand and recover their previous anchor after a rejected write | Exercise an eligible unprotected root, change monitor and scale while open, then unspan. Quick Keybind is protected on this build. |

**Live dialog checks on build 71139.** With the packaged `bridges-dev1` candidate
at `ebfc5ee`, Store Companion 2.1.9-beta.4 spanned a left portrait workspace
and right landscape Mainhand. A temporary local observer sampled UIParent-unit
bounds. A test helper opened the actual Blizzard Add Friend root, Quick Keybind,
and the QuestieTrace consent prompt. These checks did not send a friend request,
change a binding, or choose a consent response.

| Observed frame | Measured behavior |
| --- | --- |
| Questie 12.14.0 and QuestieTrace 1.14.0 | The Questie bridge registered. The open consent prompt measured 420 units wide. Its horizontal center moved from 2072.4 on Mainhand to 937.5 in the single window and back to 2072.4 on re-span. The bridge registry recorded zero errors during the sequence. |
| Add Friend | The native stack root measured one unit wide and centered at 2072.4 on Mainhand. This measures the root anchor only. Native dismissal, child layout and stacked invites need separate checks. |
| Quick Keybind | In two live sessions the 450-unit window centered at 1523.8 on the full canvas while Mainhand centered at 2072.4. The frame reported one stock CENTER anchor, offset (0, 150), protected, and not user-placed. The protected-frame guard correctly yielded. Quick Keybind redirection remains unsupported on this build. |
| Basic Message Dialog | Blizzard's unprotected `BasicMessageDialog` was opened by a local test helper. While visible, its CENTER point changed from UIParent BOTTOMLEFT at (816.0, 217.8) in frame units to its original CENTER point with no explicit relative frame and zero offsets in the single window. Re-spanning reapplied the same Mainhand anchor while the dialog remained visible. |

**Full client restart on the same package.** The test used OpenMap 0.8.13 and
Blizzard's separate backpack with Baganator and MoveMyBags disabled. A local
helper could open the backpack during baseline preparation. Only the read-only
observer was loaded for the two relaunches. Neither used a reload or panel
input. Process 4936 entered the world in a single window with all four panels
closed, then applied the span. Process 17876 applied the span at character
selection. Both restored the following in-world bounds, matching baseline
process 8808 to the observer's 0.1 UIParent-unit precision.

| Panel | Settled x, y, width, height |
| --- | --- |
| OpenMap | 19.0, 1313.0, 1064.0, 603.0 |
| Separate backpack | 637.6, 142.4, 178.0, 305.0 |
| Character | 33.5, 885.5, 631.0, 484.0 |
| Collections | Closed, with saved x, y of 99.81, 1614.29 throughout |

In all three processes the backpack reported x, y of 2835.6, 70.0 during
`PLAYER_LOGOUT`. Both fresh logins recovered the in-world workspace position.
The observer recorded zero bridge registry errors. This run refreshes the
workspace-restart receipt.

**Native separate-backpack Escape on the same package.** Two live sessions
used Baganator and MoveMyBags disabled. In Ironforge, the first Escape
closed the trainer greeting and kept the trainer selected. The second
cleared the target, and the third opened the Game Menu. Ordinary Inspect
then received 12 equipped items for a nearby player in Blizzard's left panel
slot. A second request showed Inspect early, before the equipment response,
with all five native panel slots empty and Inspect absent from the special
window list. That request also received 12 items and held Offhand's window
Escape binding. In both Inspect cases, the first Escape dismissed the frame
and the second cleared the player target. The visible backpack stayed at
(637.6, 142.4) in every recorded spanned sample of the three sequences.
The observer sampled every 0.25 seconds and on target or equipment events
during the Inspect run. It recorded no blocked or forbidden addon actions in
that session. Combat, flight paths and equipped bags 1 through 4 remain open.

**Viewport measurements.** On the same 4000 × 2560 span, a post-hook counted
calls to `Viewport:GetMetrics()` and an independent OnUpdate counted rendered
frames. The map stayed closed. The main panel, bag and map visibility were
sampled four times per second. Only complete stationary windows with the
recorded visibility were included. An earlier attempt to close the panels
programmatically was superseded by workspace restoration and excluded from
the closed-panel result.

| Observed state | Seconds | Frames | Calls | Calls per frame |
| --- | ---: | ---: | ---: | ---: |
| Map, Character and backpack closed | 36.347 | 2,717 | 6,328 | 2.33 |
| Backpack open, map and Character closed | 24.188 | 1,767 | 9,431 | 5.34 |
| Character and backpack open, map closed | 24.264 | 1,875 | 9,978 | 5.32 |

One separate batch of 32 consecutive metrics reads took 1.338 ms. The call
counts include every caller. Individual caller cost, steady-state allocation,
and the effect of caching or throttling still need controlled comparisons.

The combined Lua suite exercises loss and regain of bag control, bounded bag
reopen attempts, stable open-state persistence, combat drag release, cleanup
after errors, deferred Edit Mode loading, scaled Social panel placement, and a
large UIParent child count. The mock performance fixture observes 600 metric
reads and zero bag anchor or proxy layout writes over 600 steady frames.
These are operation counts. Client CPU time and allocation rates still need
measurement.

Before promoting the candidate, exercise equipped bags, a flight path and
in-combat Escape. Release a map drag across combat entry, then confirm its
saved monitor after a full client restart. Record reporter acceptance separately.

For the remaining performance leads, collect idle, bag-open, panel-open and
addon-load traces with the actual bridge mix. Compare metric calls and
allocation, Edit Mode preset copies, duplicate panel repairs, drag setup per
addon load, chat bubble discovery and child-scan cost. Trial local metric
reuse and a bag throttle first if the traces justify them. Check native
panel, container, map and Edit Mode callbacks on this build before replacing
polling. Measure third-party bags separately because their transitions can
bypass Blizzard callbacks.

### Six additional addon bridges on Forever 71139

The packaged `bridges-dev1` runtime at `ebfc5ee` ran with these six public
addon builds loaded together. Companion 2.1.9-beta.4 alternated a single window
and a 4000 × 2560 span with Mainhand on the right. A temporary observer recorded
visible bounds in UIParent units and sampled each bridge's error state. All six
registered and reported zero registry errors across 15 settled layout samples
in four in-world sessions. BugGrabber recorded no errors for those sessions.

| Tested addon | Live observation | Remaining gameplay or input check |
| --- | --- | --- |
| [Beastfinder 2.3.0](https://www.curseforge.com/wow/addons/beastfinder/files/9775459) | The vendor's sample beast card appeared 170 units below the top of Mainhand, centered at x = 2072.4. Reopening the sample in a single window restored its native top-center anchor. | An actual discovery and a player-dragged card. |
| [EasyFishing 2.9.6](https://www.curseforge.com/wow/addons/easy-fishing/files/9804083) | Settings followed Mainhand. Passing a localized skill-up message to the vendor and bridge listeners displayed the vendor's unnamed 300 × 40 popup. Its center moved from (937.5, 1010.0) to (2072.4, 911.7), then back on unspan. | A server-issued skill increase and the secure cast button in combat. |
| [Forever Ledger 0.30.0](https://www.curseforge.com/wow/addons/forever-ledger/files/9813335) | The open 620 × 330 Customers window kept its top-right offset of (−260, −160) relative to Mainhand. Unspanning restored the same offset against the single window. | Dragging and reopening Customers with an existing player profile. |
| [Gathercraft 0.2.4](https://www.curseforge.com/wow/addons/gathercraft/files/9868925) | The 780 × 640 main window followed Mainhand. In one settled spanned sample, 1,511 of 1,515 registered Gathercraft world-map pins were parented to the bridge holder and zero directly to UIParent. | Displayed pin interaction and a farm-run summary. |
| [MobInfo2 12.1.10](https://www.curseforge.com/wow/addons/mobinfo2/files/9854767) | Invoking the actual MI anchor's mouse-leave handler saved the spanned offsets in MobInfo2 and Offhand. A fresh login recovered (−4, −200) in the single window and (−4, −1048.8) against the spanned UIParent. | Physical hover and a player-moved anchor with a populated mob tooltip. |
| [RareScanner Forever 1.60.1.13](https://www.curseforge.com/wow/addons/rarescanner/files/9825582) | The vendor test alert centered on Mainhand. Reset saved (920.0, 130.3) in button units. A fresh process recovered (650.0, 128.0) in its single window and the saved spanned position on re-span without another reset. | A real rare detection, combat deferral and an independently dragged profile position. |

**Custom window positions.** A controlled placement at (−77, 53) relative to
the windows' original anchor points put their tops above Mainhand in the
unusable part of this mixed-height layout. A live `SetPoint` trace identified
the generic void rescue at `Core/SeamRedirect.lua:869` as the code that
recentered EasyFishing Settings, Gathercraft Main and Forever Ledger Customers.
Customers then had a CENTER anchor instead of its vendor TOPRIGHT anchor.
In a separate run the observer assigned visible BOTTOMLEFT anchors to
Gathercraft Main (144, 224), EasyFishing Settings (168, 248) and Customers
(192, 272). Each retained its measured bounds across single window, span and
return. A Gathercraft title-bar drag reached the vendor's drag-stop handler
but ended at its default position. Physical drag persistence remains open.

## Checks used for every addon change

From the repository root:

```powershell
python -m unittest discover -s tests -p test_compatibility_check.py -v
python scripts/check-compatibility.py --report dist/compatibility-check.json
```

The portable command follows all six client manifests and nested XML loads, rejects
duplicate, missing or external paths, checks Lua 5.1 syntax and runs every Lua
suite in tests. CI runs the manifest/freshness checker and its tests, then runs
all Lua suites through the existing CI step.

These checks catch the duplicate-file TOC warning reported earlier, known
ownership regressions covered by the Lua tests, and stale live evidence. They
do not launch WoW or manufacture a live pass.

Before a live run, compare the installed addon with the checkout. For an addon ZIP built with `-CandidateId`, pass its ID with `--candidate-id`. The comparison covers the manifests, their load order, and the implicit key bindings.

```powershell
python scripts/check-compatibility.py --skip-lua-tests --installed 'C:/Games/World of Warcraft/_forever_/Interface/AddOns/Offhand'
```

The installed-source comparison allows generated ForeverState, CompanionTopology
and window coverage data. The window coverage file must exist because its
packaged placeholder opts the addon into measurements. A mismatch exits with a
failure so a mixed local install cannot be silently described as this branch.
Reconcile the intended build before testing. Preserve deliberate changes from
other branches; do not overwrite the entire installed addon as a shortcut.

### Forever party invites

Run `python scripts/test-forever-party-invites.py` from the repository root.
The [runner](../scripts/test-forever-party-invites.py) verifies the source
hashes for 71427 and 71542. The two revisions have identical files for this
path. The [replay](../tests/support/forever-party-invite-replay.lua) runs the
native invite event handler, popup stack and party definition in Lua 5.1.
Frames, click dispatch, timers, combat permissions and server responses are
simulated. Each revision covers four left and right layouts, three scales,
four timing or stacking cases, and Accept, Decline and timeout. The
[normal suite](../tests/forever-native-dialogs.lua) also checks rejected
writes, pool reuse, stale retries, redirection settings and restricted roots.

Before release, receive real direct invitations on a span with automatic
redirection on. Include a left 2560 × 1440 game with a right 1920 × 1080
workspace, then reverse sides and check a taller portrait workspace. Check
visibility on the first frame, during combat entry, while already in combat,
after another dialog appears and at combat end. Verify both buttons remain
within Mainhand and stay put, including Blizzard's short Decline delay.
Confirm real acceptance, decline and expiry in separate trials. Check for
blocked actions, taint and Lua errors. If displaced, capture the State and
Invite placement lines of `/offhand diag full` while visible. Record whether
the prompt moved after combat. A blocked root can retain its native position
until combat ends. These live checks remain open.

### Forever battleground invitations, leave confirmation and map

The same runner verifies [PVPHelper.lua](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_LFGUtil/Mainline/PVPHelper.lua#L327-L481) and runs its queue confirmation, display and response handlers through the native popup stack. Each revision covers 30 simulated cases across both sides of a 5120 × 1440 span at 70%, five timing or stacking conditions and Enter, Leave Queue or expiry. The replay cannot establish which frame is loaded or writable in the running client.

Check a real Warsong Gulch invitation outside combat. Confirm both buttons appear wholly on Mainhand and stay there. Respond normally. If displaced, capture **Invite placement** from `/offhand diag full` after responding, before reloading. The last sampled `PVPReadyDialog` anchor remains in memory for the session. Record if that line is absent. Repeat during combat when possible.

The tester confirmed correct queue placement on the 5120 × 1440 span with Mainhand on the right. The small [leave confirmation](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_StaticPopup_Game/Mainline/GameDialogDefs.lua#L1259-L1290) uses a separate pooled dialog. The runner checks 32 leave cases per revision across landscape and portrait layouts, both sides, combat, stacking and late anchor resets. Yes and Cancel are simulated. Check that the confirmation appears directly on Mainhand in game. Cancel is sufficient to check placement.

Start with Blizzard Map & Quest Log open on the workspace showing the current city. Leave it open through both loading screens. Confirm the map changes to the battleground on entry and to the player zone on return. Check its artwork, breadcrumb, window bounds, quest pin interaction, blocked actions and Lua errors. A different map selected manually should stay selected. If the view sticks, capture `/offhand diag panels` while the map is stale. Leaving the city map unchanged throughout does not verify the return.

On build 71542 the player and displayed IDs diverged on entry after a reload. A single manual request switched the visible map from Stormwind (1453) to Warsong Gulch (1460). The revised candidate checks after layout restoration and allows up to five samples over eight seconds outside combat. It reads the displayed ID and retries an unanswered battleground request at most once. In **World Map follow**, check the source, destination, displayed ID, sample count, request count and result alongside **World Map view**. Capture the report before another transfer or reload. A confirmed ID still needs a visual and quest pin check.

On the [revised local Beta 55 candidate](BETA55-RECOVERY.md#open-map-after-reloading-the-two-way-candidate), the tester confirmed the open map automatically changed to Warsong Gulch after a slight delay and later reported completing the return, combat confirmation and raid roster checks. There was no separate report on quest pin clicks or the first visible frame of the leave confirmation.

### OpenMap update checks

The [Beta 51 checklist](BETA51-QA.md) covers both OpenMap 0.8.19 modes,
the workspace alignment check and the opt-in diagnostic commands. The
[Beta 53 restart](BETA53-LIVE.md) covers the upgrade to 0.8.19.2.

The synthetic cases in [openmap-recovery.lua](../tests/openmap-recovery.lua) and [map-scale-settings.lua](../tests/map-scale-settings.lua) exercise changes a future provider could make while retaining the same API and saved fields. One provider saves the whole window width with the quest pane open. Another saves the map body width while the pane grows from 300 to 375 units. A third adds only half the pane width. For that third provider, the tests check that recovery, Auto-Fit, drag completion and the scale control preserve its saved layout. They also cover a pane awaiting a deferred resize, a cold hidden map, and a repackaged build with the same version number. These are simulations. The Forever restart record identifies the version used in-game.

Run `python scripts/test-openmap-providers.py` to replay the window code from OpenMap 0.8.15 through 0.8.19.2 with the current Offhand bridge. The runner downloads each reviewed `Window.lua` at its exact upstream revision, verifies its SHA-256 and runs it in Lua 5.1 with simulated WoW frames. It starts with the same saved width in each version. It checks that the map and quest pane fit together after moving to portrait Offhand, that repeated pane toggles and map reopen preserve the saved dimensions and anchor, and that a late span uses the right footprint at 75% scale. For 0.8.19 through 0.8.19.2 the replay runs both width settings, starts with the quest pane closed and switches the preference while open. The 0.8.16 replay also acquires two docking holds, checks that recovery yields after the first holder releases, and confirms that placement resumes after the last release. The old Beta 48 candidate passed the 0.8.15 replay and failed the 0.8.16 move. Both pass with the corrected candidate. [Replay](../tests/support/openmap-provider-replay.lua) · [Reviewed sources and runner](../scripts/test-openmap-providers.py)

Use `--check-latest` on that command when preparing a release. It checks GitHub for the newest stable OpenMap release with a Forever ZIP. Promotion PRs from an addon release-candidate branch to main run this check. An unfamiliar release prompts review before its code is added to the replay. To update coverage, inspect the vendor change, add the reviewed revision and digest, and give the replay an expected result based on the vendor behavior. Keep coverage for players upgrading from the older saved format.

The installed-addon check below also compares OpenMap's version, manifest and five Lua files with the provider used in the live restart test. All six files from the December 12 installation matched the published [OpenMap 0.8.18 Forever ZIP](https://github.com/openmap-world/openmap/releases/tag/v0.8.18). If those files change, repeat the affected OpenMap checks on Forever. For a size or position change, compare the entire map with its quest pane visible, toggle the pane, reopen the map, and check the saved position and size after a restored-window login and a span at character selection. For changes affecting Escape or resize handling, use the corresponding interaction tests. Record the observed result before updating the live evidence. [Restart record](../tests/compatibility/forever-workspace-restart.json) · [OpenMap window implementation](https://github.com/openmap-world/openmap/blob/c57b2f83c0ed986cc2c2aefb5cff3a64d1e4faee/OpenMap/Map/Window.lua)

### DefaultUI++ update checks

[The DefaultUI++ update guide](DPP-UPDATES.md#reviewing-an-update) covers
the stable Forever file check, verified stock replay, read-only ZIP
comparison and installed provider check. Release-candidate promotion
compares the published file ID and archive hash and runs the stock replay.
Live action-bar and profile evidence remain separate from those checks.

### Forever release pass

The [Beta 56 notice repeat](audits/beta56-notice.md) covers the active
receipts for `Offhand-v2.1.5-beta.56.zip` and portable Companion 2.1.9 Beta 11.
The [earlier rehearsal](audits/beta56-release.md) used a different addon ZIP.
Both installed scopes passed with fresh sources and unchanged providers.
The [Review 7 chat follow-up](audits/review7-chat-draw.md) covers the preceding
private addon ZIP `desk-review7-fix3` with portable Companion Beta 11.
Both active checks passed with Baganator 879, Syndicator 296, Prat 3.9.117
and OpenMap v0.8.19.2 on Windows Forever 1.60.1.71619. The
[panel](audits/review7-forever/fix3-windows.csv) and [chat](audits/review7-forever/fix3-chat.csv)
samples include the interruption and the fresh process. See also the
[bag handoff](audits/review7-forever/fix3-bag.csv), [rendered text samples](audits/review7-forever/fix3-pixels.csv)
and [earlier fix1 run](audits/review7-forever.md).

The [First Map R6 and Beta 11 pass](audits/first-map-qa10i-r6-b11.md)
covers the preceding private pair. That installed run verified the
backpack and full restart scopes with the corrected executable, a real
interrupted restore and six reference rectangles. The controlled grip
and physical drag limitations are documented separately.

The [original First Map R6 pass](audits/first-map-qa10i-r6.md) covers the
earlier Beta 10 pair. The [panel](audits/first-map-qa10i-r6/panels.csv) and
[Prat chat](audits/first-map-qa10i-r6/chat.csv) measurements cover the three
backpack cases, interrupted restoration, full restart and explicit closures.
Separate [Chattynator](audits/first-map-qa10i-r6/chatty.csv) and
[EllesmereUI](audits/first-map-qa10i-r6/hud.csv) runs cover provider
profiles, HUD creation and rollback. The R6 archive and test installation
passed the fresh-live check on Forever 1.60.1.71619 with OpenMap v0.8.19.2.

The [First Map R4 pass](audits/first-map-qa10i-r4.md) covers an earlier
private package. Its [panel](audits/first-map-qa10i-r4/panels.csv) and
[chat](audits/first-map-qa10i-r4/chat.csv) measurements cover the three
backpack cases, one detached Prat pane, two native panes, interrupted
restoration, closed windows and full client restarts. The exact installed
package passed the fresh-live check on Forever 1.60.1.71619 with OpenMap
v0.8.19.2. The separate three-display and EllesmereUI setup runs used the
stock map. Keep the following older provider results scoped to their builds.

The [QA10i recovery and restart pass](audits/forever-reload-1227/qa10i-recovery.md)
and [workspace measurements](audits/forever-reload-1227/qa10i-workspace.csv)
cover the earlier QA10i ZIP. Two detached Prat panes survived interrupted
restore and relaunch. A [Blizzard chat control](audits/forever-reload-1227/qa10i-native.csv)
matched both panes and their tab positions through reload and relaunch.
A separate Chattynator test used a second saved pane.
The [QA10g map pass](audits/forever-reload-1227/qa10g-map-scale.md) records
one window coverage file warning during a bag handoff. It did not recur in
the follow-up. Physical cross-screen drags and display removal remain open.
See the [QA10f onboarding pass](audits/forever-reload-1227/qa10f-onboarding.md)
and [earlier measurements](audits/forever-reload-1227/qa10f-workspace.csv)
for the preceding candidate.

The [earlier Companion and loop retest](audits/forever-reload-1227/visual-qa10e-loop2.md)
covers the provisional guide, its secondary dialogs and detached Prat panes.
See the [workspace measurements](audits/forever-reload-1227/visual-qa10e-loop2.csv)
and [chat measurements](audits/forever-reload-1227/visual-qa10e-loop2-chat.csv).

The [30 December Beta 56 upgrade retest](audits/forever-reload-1227/visual-qa10e-upgrade.md)
covers the corrected notice order, backpack handoff, interrupted restore, manual
and automatic re-span, and separate Prat and Chattynator sessions. See the
[workspace measurements](audits/forever-reload-1227/visual-qa10e-upgrade.csv)
and [chat measurements](audits/forever-reload-1227/visual-qa10e-upgrade-chat.csv).
Those results describe the preceding ZIP.

The [30 December recovery and drag retest](audits/forever-reload-1227/visual-qa10e-recovery.md) verified the fix for overlapping recovered windows. It repeated the backpack and restart checks with two detached Prat panes and measured frame travel using the installed drag callbacks. The report separates assisted movement from a hand-operated drag. See the [workspace measurements](audits/forever-reload-1227/visual-qa10e-recovery.csv) and [interaction measurements](audits/forever-reload-1227/visual-qa10e-recovery-chat.csv).

The [30 December workspace motion pass](audits/forever-reload-1227/visual-qa10e-motion-r2.md) covers the revised private add-on and Companion. Both backpack and restart checks were repeated after correcting the profile diagram opacity. See the [live samples](audits/forever-reload-1227/visual-qa10e-motion-r2.csv) for panel geometry and restoration timing.

The [30 December detached chat follow-up](audits/forever-reload-1227/visual-qa10e-interactions.md) used the earlier visual QA10e ZIP. Opposite-screen Prat windows survived a full restart. Explicit closure persisted, while minimization reset on reload even in the native control. Physical controller input, combat and real NPC sessions are still pending.

The [30 December visual QA10e pass](audits/forever-reload-1227/visual-qa10e-release-check.md) verified the three backpack cases, interrupted restoration, full restart and explicit Character close on the same ZIP as the new onboarding step headings. The report includes the observer retry and [measured panel positions](audits/forever-reload-1227/visual-qa10e-release-check.csv).

The [30 December QA10e pass](audits/forever-reload-1227/qa10e-diagnostics.md) repeated all three backpack cases, interrupted workspace restoration and a full exit and relaunch. It also compared the dynamic Help report and slash command with independent frame measurements. See [running the Help checks](BRIDGE_UPDATES.md#running-the-help-checks) for the copy workflow and limits.

The [30 December QA10d pass](audits/forever-reload-1227/qa10d-discord.md) repeated the backpack, interrupted restore and full restart cases on right Mainhand. It also checked RestedXP reset and custom anchors, Titan Panel short bars, windowed World Map sizing and EllesmereUI with aim alignment on and off. The report separates live measurements from the simulated stacked display tests.

The [30 December QA10c pass](audits/forever-reload-1227/qa10c-validation.md) repeated the backpack and workspace restart checks on Forever 1.60.1.71619. It also compared the first Character open with OpenMap present and the first visible frames of Books, Manners and DungeonsForever on both Mainhand orientations. See the [workspace samples](audits/forever-reload-1227/qa10c-workspace.csv) and [provider rectangles](audits/forever-reload-1227/qa10c-providers.csv).

The [30 December QA10a pass](audits/forever-reload-1227/qa10a-workspace.md) verified the three backpack cases, interrupted restore and full restart on Forever 1.60.1.71619. Verify that overlapping windows remain visible in the expected order as well as checking their bounds. [Measurements](audits/forever-reload-1227/qa10a-workspace.csv)

The [29 December QA9t pass](audits/forever-reload-1227/qa9t-workspace.md) verified the three backpack cases, interrupted restore, full relaunch and explicit closes on Forever 1.60.1.71619. [Panel measurements](audits/forever-reload-1227/qa9t-workspace.csv)

The [December 22 Beta 55 results](BETA55-RECOVERY.md#december-22-release-check) distinguish the packaged release checks from local ElvUI profile tests.

For candidates with [Offhand Layouts](EDIT-MODE-LIBRARY.md), track the Edit Mode
library checks separately from backpack and workspace restart evidence.

On the combined addon ZIP, run the automated checks above, verify the archive and compare its extracted payload with the Forever installation. Record the ZIP SHA-256, client build, addon providers and relevant settings with the live results.

1. With Baganator disabled, open the Blizzard backpack on Offhand. Enable Baganator for the test character and reload. Verify that its backpack opens on Offhand before any bag input. If the Game Menu closes the bag on Forever 71346, use chat with the bag still visible and the merchant closed. Run `/run C_AddOns.EnableAddOn("Baganator",UnitGUID("player")); C_AddOns.SaveAddOns()` and then `/reload`. This saves the addon selection using the [current character GUID](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_AddOnList/AddonList.lua#L10-L27). If blocked, use the AddOns menu to restore the original selection and leave the handoff pending.
2. With the keep-open bag-key option enabled and combat over, press the bound bag key while the Baganator backpack is open. Check that the backpack stays visible at its Offhand position.
3. Close Baganator explicitly and reload. Check that the bag stays closed and that the bound bag key opens it on Offhand. Restore the player's original settings and open windows.
4. Run the existing [workspace restart check](../tests/compatibility/forever-workspace-restart.json) against the relevant combined source. Compare the saved map, backpack, Character pane and detached chat positions before a full client restart and after re-spanning, and check that closed windows stay closed.

Record observed outcomes and any new UI errors or blocked actions. Use the [backpack receipt](../tests/compatibility/forever-backpack-release.json) for the three backpack cases. Omitted outcomes remain pending. The [historical native backpack Escape recording](../tests/compatibility/forever-native-real-escape.json) remains available for investigations of that behavior.

Before promotion, pass the tested ZIP and the actual Forever installation. Include the candidate ID when the installed manifest carries a private QA label.

```powershell
python scripts/test-openmap-providers.py --check-latest
python scripts/check-compatibility.py --require-fresh-live --package $addonZip --installed $installedOffhand --candidate-id $candidateId
```

The release checker selects the two active scopes above. It compares their normalized UTF-8/LF source fingerprints. With `--package` it also checks that both the backpack and restart runs recorded the exact ZIP SHA-256. New observations from a matching run renew a stale scope. Ordinary CI reports pending or stale live checks separately from automated failures.

For feature investigations, exercise the affected behavior in the live client.
The Beta 45 reporter archive already has recorded trainer, separate-backpack,
workspace-restart and Second Monitor Panels results. Adding a diagnostic line
to the shared slash-command file changes that file's fingerprint. The resulting
release reminder alone does not expand a manual window coverage test into
another walkthrough of those interactions.

On November 25 the release owner confirmed the two Forever live gates on
Offhand 2.1.5-beta.42 and Companion 2.1.9-beta.4. The native separate-backpack
Escape check and workspace restoration after a full restart both passed. The
retest's exact client build was not included in the report. The scoped
fingerprints match candidate 3daee6c and the Beta 42 release ZIP. The local
installation separately matched the scoped files, while its version markers
still showed Beta 41 and Companion 2.1.9-beta.3.

The previous Beta 41 verification covered candidate 0320aef with Companion
2.1.9-beta.3 and included live Forever Barbershop confinement. Earlier measured
runs are recorded in [Beta 40 QA](FOREVER-BETA40-RELEASE-QA.md) and
[Beta 39 QA](FOREVER-BETA39-RELEASE-QA.md).
Outdoor zone map following (native Blizzard map + OpenMap 0.8.13) and
multi-page book turning also have separate Nov 24 live runs on Forever `1.60.1.71037`
([MAP-ZONE-FOLLOW-QA.md](MAP-ZONE-FOLLOW-QA.md) and the book section below).
Reporter-side live confirmation on vertically stacked DaylightUI setups and Retail
Barbershop remains separate from this Forever release pass.

## Beta 45 closed-panel placement

On Forever 1.60.1.71139, the packaged addon and Windows Companion
2.1.9-beta.5 ran on a 4000 × 2560 span. With Character and Collections
closed, two physical drags moved the blue Character preview by the full
pointer displacement, first 23 pixels right and 63 down, then 26 right
and 84 down. Clicking alone left the preview in place. The Collections
outline stayed at its saved position. Cancel restored the initial position.
After Apply, opening Character with its native binding placed its top-left
corner within 0.001 UI units of the saved point. The run recorded zero
BugGrabber errors and zero blocked or forbidden actions.

## Beta 45 manual workspace height reporter test

A separate Linux report on Beta 44 r2 shows the bottom of a quest tooltip
cut off on a top-aligned, shorter left workspace. The settings panel shows a
4472×1368 remembered window. Beta 44 r2 used its full height for the workspace.
The Forever quest-row fixture in `tests/forever-tooltip-clamp-native-baseline.lua`
models a 316-pixel gap underneath the workspace. It checks the native clamp
through tooltip show and hide and tests resizing, UI scale, and side changes.
On November 29 the Windows Forever client ran the packaged
`workspace-height-1` candidate. Only the WoW window was repositioned.
The Win32 intersection of its 2880×1900 client area with the right display
gave visible workspace bounds of x=1440..2880 and y=370..1810. The operator
hovered the same real quest row at the same cursor position (2345, 398).
Before calibration its tooltip extended 49.65 px below the monitor.
**Measure Offhand height** recorded y=371..1809, and the next hover cleared
the bottom edge by 12.00 px. After a UI reload the two edges persisted and
the tooltip remained visible. Escape cancelled a new measurement, and the
full-height reset removed the crop. The original WoW window style and bounds,
addon and WTF were restored. BugGrabber counters were unchanged, and the
taint and FrameXML logs had no new writes during this run. This was a
right-hand workspace on Windows.
The reporter's shorter left-hand Linux monitor still needs a field check.
If a tooltip still clips there, run `/offhand diag tooltip capture` and
hover the same row. [Live quest tooltip before, after and after reload](evidence/forever-manual-quest-tooltip-physical-edge.png)

## Beta 45 Second Monitor Panels reporter test

The second reporter screenshot shows “SegundaPantalla: 1.1.3 loaded” in
the right-hand chat pane, immediately below Offhand's startup
message. This is the addon's internal name. The reported 3640×1920
WorldFrame also explains the horizontal displacement. Its center is at
x=1820, 540 physical pixels to the right of the intended Mainhand center
at x=1280. The bounds report by itself cannot identify which addon changed it.

On Forever 1.60.1.71139, the development build showed the warning in the
wizard and `/offhand diag` with Second Monitor Panels 1.1.3 loaded. Both
warnings cleared after disabling it and reloading. On the local 4000×2560
span, the bounds check changed from MISMATCH to PASS with the same Companion
layout. The regular calibration intro and the window-placement recovery page
were both exercised.

The packaged Beta 45 `workspace-height-1` archive repeated the enabled and
disabled test on the same Forever build. With Second Monitor Panels 1.1.3
loaded, the visible wizard warned and `/offhand diag` printed one warning.
After disabling only that addon and reloading, the wizard cleared the
warning, diagnostics printed no warning, and WorldFrame matched the planned
`(1440, 6, 2560, 1440)` Mainhand rectangle. The enabled run was in window
placement recovery. Reproducing the original reporter's precise right-hand
portrait layout and post-reload timing remains a field check.

## Interpreting Windows display alignment

On the local test PC, Windows reported a 2560×1440 primary display at
(0, 0) and a 1440×2560 display to its left at (−1440, −1114), in desktop
coordinates with Y increasing downward. Along their common edge, the top
edges differ by 1114 px and the bottom edges by 6 px. The shorter monitor
fits entirely within the taller one's vertical range. Aligning either edge
would relocate the unused corner space without reducing the 4000×2560 span.
The same distinction applies to left and right edges in a stacked layout.
Windows exposes the monitor rectangle and its work area separately.
[Windows monitor coordinates](https://learn.microsoft.com/en-us/windows/win32/api/winuser/ns-winuser-monitorinfo)

In Windows Companion 2.1.9-beta.4 the alignment message checked only the
top edges of the planned Mainhand and workspace. Companion source candidate
`654d263` compares the physical displays before spanning and reports its
result in Setup and Display Diagnostics. Its DPI-aware display reader on
this PC reported the 6-pixel bottom difference and that the combined height
was already at its minimum. The advisory covers two selected monitors,
including partial workspaces. A layout with no shared edge, or a stagger
adding more than 8 pixels of avoidable height or width, suggests checking
Windows Display Settings. The 8-pixel threshold controls advice, not window
placement. The addon test ZIP uses the existing Companion.

The Windows screen capture used the candidate's real Setup form with game
polling disabled and isolated preferences. The local display pair produced
the six-pixel message. For a second capture the preview supplied a 120-pixel
stagger in memory and the form offered edge alignment. Both messages fit
under **Windows Display Settings** and matched **Copy Display Diagnostics**.
An early offscreen screenshot helper briefly opened a .NET error dialog
before exiting. The two images came from the subsequent visible
form, which exited normally. [Local hardware](evidence/windows-companion-alignment-local.png) · [120-pixel stagger](evidence/windows-companion-alignment-120px.png)

For a manually positioned window, compare its drawable client rectangle in
desktop coordinates with each actual monitor. Intersect first, then express
the intersections relative to the client using Offhand's bottom-left origin.
Compare the result with the configured Mainhand and workspace rectangles.
This can detect a window moved at the same size and avoids counting title
bars or deliberate partial workspaces as bad Windows alignment. A manual
window-size match alone cannot establish physical coverage. For an addon-only
setup with clipped content, use **Measure Offhand height**. WoW's window-size
query supplies dimensions; it does not give this query a desktop origin.
[Forever video API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/VideoDocumentation.lua)

### Manual window coverage

Leave the Windows Companion running with background monitoring enabled and
select the local WoW client. Auto-span can stay off. Move or resize the window
manually, let Companion observe the new position, then type `/reload` in WoW.
Open `/offhand wizard` or `/offhand diag` to see the measurement from that
UI load. Repeat the reload after moving a window, even if its size stays the same.

Companion uses the drawable client rectangle, excluding title bars and borders,
and supplies the physical monitor rectangles in coordinates relative to that
window. Offhand checks the union of the monitors. For a remembered layout it
can identify a clipped Mainhand or workspace and report the affected edges in
physical pixels. The comparison is read-only. Existing placement, calibration,
and viewport ownership continue to govern where Offhand puts content.
[Win32 window coordinate conversion](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-clienttoscreen)

The `window-coverage-1` addon and Companion candidate `e977906` ran on
Windows Forever 1.60.1.71139. The 2880×1200 drawable area kept its window
decorations. Mainhand occupied the left 1440 pixels and the workspace the
right 1440. The operator moved the same window and independently measured
its intersections with both monitors. The visible wizard and the ordinary
`/offhand diag` command agreed in all three positions after a reload.

| Window origin in desktop pixels | Mainhand | Workspace | Whole window in diagnostics |
| --- | --- | --- | --- |
| (−1440, 390) | Bottom 144 px | Bottom 150 px | Bottom 150 px |
| (−1440, 80) | Fully visible | Fully visible | Fully visible |
| (−1440, −80) | Fully visible | Top 80 px | Top 80 px |

Before a reload, Offhand retained the explicitly labeled last-load result.
An expired measurement requested a fresh reading. An initial preview left
its observation on disk after exit. The corrected candidate withdrew it on
normal exit, including when WoW was still running. Early measurements of
diagnostic output were repeated after correcting a temporary observer error.
On the next UI load following a clean exit, diagnostics reported that
Companion had supplied no measurement and the wizard dropped the old
warning. The final paired run recorded no new BugGrabber errors, FrameXML
log writes or taint log writes. The game window was restored before exit.
The user's installed addon, WTF files and Companion settings matched their
pre-test checksums, and the Store Companion was restored.
[In-game wizard](evidence/forever-manual-window-coverage.png) · [Measured results and diagnostic text](evidence/forever-manual-window-coverage.json)

#### Production beta packages

On November 29 the public-form Offhand 2.1.5-beta.45 ZIP and ordinary Windows
Companion 2.1.9-beta.5 executable repeated the three positions above on Forever
1.60.1.71139. With auto-span off, the wizard and `/offhand diag` agreed on
all three readings. After moving the same-size window, the display retained
its last-load reading until `/reload`. Exiting the portable Companion cleared
the measurement, and diagnostics reported its absence on the next UI load.
The observer recorded no new BugGrabber errors, FrameXML writes or taint writes.

| Tested artifact | SHA-256 |
| --- | --- |
| Addon ZIP, 111 files | `af3a694fed121c24e735e77a557de8824a7dc76eba8a6431a19e9ace6b5627e0` |
| Windows executable, file version 2.1.9.5 | `9789d67a14d9154efc0c080d232900113c1f44ca64f50111ec19645b3f0aa787` |

The Windows portable ZIP and unsigned Store submission package 2.1.904.0
contain that same executable. The live run used the portable copy. At the time of that run,
the historical Escape and workspace-restart receipts flagged `Core/Init.lua`.
The four-line window coverage print in the diagnostics command was its only
difference from the build those receipts covered.

The 111-file Beta 45 archive had an issue with panels taller than their workspace.
A Lua replay of `CanvasPersistence.ClampWorkspacePoint` with a
workspace from y=316 to y=1368 placed a 900-unit panel at y=1356, leaving
the intended margin. For a 1200-unit panel the same call returned y=1528,
putting the panel's top edge 160 units above the workspace. In the integrated
Beta 45 source, the narrow-workspace fixture verifies that an oversized
panel keeps its top edge 12 UI units below the top of the workspace.
Which native panels reach this size in game remains an open question.

## Beta 43 reporter checks

The local source review used Forever 1.60.1.71139, OpenMap 0.8.13, and
Baganator 868. The reporter screenshots did not identify exact versions.
The November 25 receipts cover earlier source. Record the test build and
current BugSack and taint results for the following checks.

| Report | Live check |
| --- | --- |
| Character scale | Place Character on Offhand, set 35% with the slider and numeric field, reopen the window, and reload. Move it to Mainhand and check that it returns to native scale. |
| Detached chat and phantom windows | On the affected character, use Prat with Chattynator unloaded. Create and undock a Guild window. Capture `/offhand diag chat` before and after opening and closing the Game Menu on Mainhand. Repeat on Offhand and with Prat inactive. Close and minimize the window in separate attempts, then check that Escape and reload respect those actions. Check that an inactive docked tab cannot show another background behind the active tab. |
| Baganator | Keep an open Baganator backpack on Offhand with the bag-key option enabled. Use B and Escape before and after bank, auction, or merchant interaction. Compare Hide Bag Bar Forever enabled and disabled on the same character. Capture `/offhand diag panels` in the failing state before reloading. Repeat in combat and after combat, then move the backpack to Mainhand and check that its normal binding returns. |
| OpenMap FPS | Keep client settings, character, map zoom, location, route and background addons constant. Sample frame times on the same route with OpenMap unloaded, loaded with its map closed, open with follow off, and open with follow on. Record OpenMap's FPS limit and whether the map was centered on the player. |

On Forever 1.60.1.71139, searching in `/offhand` for `openmap follow` and
`character scale` found the corresponding sections from Display & HUD. Enter
opened the OpenMap section, and selecting the Character result switched tabs
and scrolled to its scale control. An unmatched query showed an empty state,
and Clear restored the active settings page.

The Character slider and numeric entry both accepted 35%. The native frame
reopened at 0.35 scale on Offhand after `/reload`. Offhand's Mainhand placement
restored the frame to 1.00 while the preference stayed at 0.35. The original
Offhand position and 100% preference were restored after the test.

On Forever 1.60.1.71139 with Prat 3.9.117, Offhand's Mainhand placement put
the detached message frame in Blizzard's Escape-close list. The first Escape
hid the message frame, cleared its native shown state, and left the tab visible.
The candidate keeps native chat frames out of that list when applying a
Mainhand position. In the corrected live run, the first Escape opened the
Game Menu and the detached chat stayed visible. Switching between docked
General and Combat Log and opening the Game Menu showed only the active tab's
background with Prat loaded. The reported phantom background remains unreproduced.
[Forever panel-manager source](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua#L1106)

The Ironforge bank check with Baganator 868 and MoveMyBags 1.7.0 kept the
manually opened Offhand backpack visible before, during, and after the bank
interaction. Escape closed the bank, cleared the target, and opened the Game
Menu. The sequence passed with Hide Bag Bar Forever 1.0.126 loaded with its
optional bag mover off, and again with the addon unloaded. Blood's recurring
flicker and lockout still need a reproduction.
[Hide Bag Bar Forever 1.0.126](https://www.curseforge.com/wow/addons/hide-bag-bar-forever/files/9821887)

With Hide Bag Bar Forever unloaded, the same Baganator backpack stayed visible
through the Shaman trainer's greeting and training list with the bag-key ignore
option enabled. Physical B left it open. Escape closed the training list,
cleared the trainer target, and opened the Game Menu on successive presses.
A frame-by-frame check recorded zero updates with the backpack hidden.

On the same Forever build and mixed-height layout, right-clicking a nearby
level 26 player's portrait and choosing View Talents opened a populated
Shaman talent tree on Mainhand. Escape closed it, and the same menu action
reopened it with the same allocation. The reported failure remains unreproduced.

### Native separate-backpack Escape on Forever 71139

On November 29, the 112-file production Beta 45 ZIP ran with portable
Companion 2.1.9-beta.5 on a 4000 × 2560 span. Ordinary Inspect in the
left slot and early-shown Inspect outside the native slots both received
equipment. The first physical Escape closed Inspect, and the second
cleared the player target. With no target, Escape opened the Game Menu.
The separate backpack stayed on Offhand at (637.62, 142.38), size
178 × 305, across 3,558 ordinary Inspect samples, 2,913 early Inspect
samples and 842 menu samples. Those observations recorded zero BugGrabber
errors or blocked or forbidden actions. The trainer was out of interaction
range and the greeting never opened. That sequence still needs a qualifying
run on this build, so the full Escape receipt retains its earlier fingerprints.

On November 29, the packaged Beta 45 `workspace-height-1` candidate ran
with Store Companion 2.1.9-beta.4 and the native separate backpack.
Escape closed the real trainer gossip and retained the NPC target. The next
Escape cleared it. Both ordinary Inspect in the left slot and early-shown
Inspect outside the native slots returned player equipment and passed the
same two-key sequence. With no target, Escape opened the Game Menu. The
backpack remained visible at its original workspace bounds in all 9,532
qualifying samples. The observer dropped no rows and recorded no blocked
or forbidden events or BugGrabber errors. Baganator and MoveMyBags were
unloaded. An initial attempt outside trainer interaction range was excluded.

On November 27, the installed Beta 43 candidate matched the checkout. The
test used a 4000 × 2560 mixed-height span with Store Companion 2.1.9-beta.4,
Blizzard separate bags, and Baganator and MoveMyBags unloaded. The first
Escape closed the Ironforge Shaman trainer's gossip window and kept the
trainer selected. The second cleared the target. Native `/inspect` on a
nearby player returned equipment in the left panel slot, and the two Escape
presses closed Inspect and cleared the target in the same order.

For the early-show case, a local test command showed Inspect for the same
player before requesting equipment. With equipment visible, all five native
slots were empty. The test removed Inspect from the special-window list and
verified Offhand's window Escape binding before pressing Escape. Inspect
closed first, then the target cleared. The backpack remained visible on
Offhand throughout all three sequences at `(637.62, 142.38)` with size
`178 × 305` in frame units. A further Escape opened the Game Menu.
BugGrabber session 1136 showed no stored gameplay UI errors. A separate
query for the BugSack UI produced a diagnostic-command error. The taint log
had last been written on November 21 and did not cover this run.

#### Combined candidate with the popup placement change, November 27

On the same Forever build and span, the combined candidate also closed the
trainer greeting before clearing the target, and closed ordinary Inspect
before clearing the player target. The Game Menu opened with no target.
The backpack stayed visible and stationary across 41,421 sampled frames.
The early-open attempt in that walkthrough lacked a complete capture after
each press, so the sequence was rerun with a frame observer.

The rerun received real equipment data with Inspect outside all five native
panel slots, absent from the special-window list, and using Offhand's window
Escape binding. The screenshots and saved trace captured each press.

| Input | Inspect | Target | Game Menu | Separate backpack |
| --- | --- | --- | --- | --- |
| First Escape | Closed | Selected | Closed | Visible |
| Second Escape | Closed | Cleared | Closed | Visible |
| Third Escape | Closed | Cleared | Open | Visible |

The backpack stayed at `(637.62, 142.38)` with size `178 × 305` in all
2,053 sampled frames. BugGrabber session 1153 recorded zero errors in the
rerun. The original profile, HUD and installed addon matched their pre-test
hashes after both sessions. All receipt-scoped source files matched between
the two runs and the checkout when the receipt was updated.

## Workspace restoration after a full restart

A player's open map, bags and other eligible workspace panels must return to
Offhand when the workspace becomes available. A one-screen login must preserve
that choice until the player spans WoW. A saved position alone must leave a
closed panel closed. Interaction windows such as NPC gossip require a new
interaction.

Beta 38 commit `2fdb2d4` used the UI reload flag to request a native map
open and recover separate bag IDs on Forever. A fresh login did not set that
flag. The delayed display-size handler performed ordinary layout without
the reopen request. Single-screen recovery could also interpret a hidden map
or bag as a player close. The current code keeps the request until the first
usable workspace and preserves the last spanned visibility through recovery.

`tests/forever-workspace-restart.lua` exercises the real logout, entry and
display handlers with fresh frames and fresh addon state. The saved tables
cross the simulated restart. The suite covers both span timings and mixed
open and closed windows. Existing provider suites cover separate bag IDs,
external map ownership and explicit closes.

For release QA, quit with the map, backpack and Character open on Offhand
and a fourth saved panel closed. Relaunch from Battle.net, log in on one
screen, then apply the span. Check all four panels before touching a key or
reloading, and inspect BugSack for the session. Record the actual bag and map
providers and Companion build. Repeat for changes to Companion window spanning
as well as relevant addon changes. The restart receipt fingerprints the tested
addon sources. CI checks its freshness on pull requests to main. The live run
used OpenMap and combined bags. [November 23 restart results](FOREVER-BETA38-BAG-MAP-QA-20261121.md#full-client-restart-with-the-span-applied-after-login-on-november-23).

### Beta 43 full restart on Forever 71139

On November 27, Noggaholic quit the spanned client normally with OpenMap
0.8.13, the separate Blizzard backpack, and Character open on Offhand.
Collections had a saved position and was closed. WoW exited, then the release
owner relaunched through Battle.net and logged in on one screen. The three
workspace panels were closed at login. Store Companion 2.1.9-beta.4 applied
the saved 4000 × 2560 span with Mainhand on the right. The three workspace
panels reopened at their pre-exit bounds without `/reload` or a panel toggle.
Collections stayed closed. BugGrabber session 1138 contained zero stored errors.

| Panel | Frame bounds after spanning, as left, bottom, width, height |
| --- | --- |
| OpenMap | `19.05, 1313.00, 1064, 603` |
| Separate backpack | `637.62, 142.38, 178, 305` |
| Character | `91.36, 487.14, 631, 484` |

After the readings, the temporary open panels were closed. The original
combined-bag preference, Baganator and MoveMyBags were restored and verified
after a cleanup reload. The taint log did not cover this session.

### Both restart timings on the onboarding candidate, November 27

Noggaholic Naux ran three distinct Forever 1.60.1.71139 processes using Store Companion 2.1.9-beta.4. The first process quit with OpenMap 0.8.13, the separate Blizzard backpack and Character visible on the left portrait workspace. Collections had a saved position and was closed. On the first relaunch, all four were closed in the single window until **Span WoW Now**. On the second relaunch, Companion spanned WoW at character selection before **Enter World**. Both relaunches used a read-only observer and received no panel commands or UI reloads.

| Panel | Before quitting | Span after login | Span before world entry |
| --- | --- | --- | --- |
| OpenMap | 19.05, 1313.00, 1064, 603 | Same | Same |
| Separate backpack | 637.62, 142.38, 178, 305 | Same | Same |
| Character | 33.45, 885.48, 631, 484 | Same | Same |
| Collections | Closed | Closed | Closed |

Bounds are frame left, bottom, width and height in UI units, measured to two decimal places. The canvas was 4000 × 2560 on all three runs. BugGrabber sessions 1153 through 1155 recorded zero errors. The taint log predates the test. The original 383 settings files and 110 installed addon files matched their pre-test hashes after restoration. The HUD choices were left untouched.

The manual/FancyZones guide-placement candidate repeated both cold relaunches on Noggaholic Naux. The baseline process (29764) exited with the three panels open. Process 6640 entered the world in a single window with all four panels closed, then spanned. Process 35184 spanned at character selection before entering the world. Both read-only sessions reproduced every bound in the table, preserved the saved Collections position and left Collections closed. Neither relaunch used a UI reload or panel input. The isolated BugGrabber log recorded zero errors in the three sessions. This rerun refreshes the workspace-restart receipt only.

### Both restart timings on the Beta 45 reporter archive, November 29

The `workspace-height-1` archive ran on Forever build 71139 with Store
Companion 2.1.9-beta.4. The test marked the settled panel bounds, then
exited the client normally (PID 38004). The next client (PID 10760)
entered the world at 2114×1353 with all four panels closed. Spanning to
4000×2560 restored the three open panels. A third client (PID 18644)
spanned at character selection and restored the same panels on entering
the world. Neither relaunch used a UI reload or panel input.

| Panel | Settled bounds on the original span and both relaunches (left, bottom, width, height in UI units) |
| --- | --- |
| OpenMap 0.8.13 | `19.05, 1313.00, 1064, 603` |
| Native separate backpack | `637.62, 142.38, 178, 305` |
| Character | `33.45, 885.48, 631, 484` |
| Collections | Closed with the same saved position on both relaunches |

The backpack briefly moved to its default anchor during exit teardown.
Both cold restarts recovered the settled pre-exit position to 0.01 UI units.
The observer dropped no rows and recorded no blocked or forbidden events
or BugGrabber errors during the relaunches. After testing, the original
addon and settings files matched their pre-test hashes.

### Both restart timings on the production workspace package, November 29

The 112-file addon ZIP (`31d94002d981fb09372bd51fcd0291f65a1b62e3b6450047619dc760e09938e6`)
ran on Windows Forever 1.60.1.71139 with portable Companion 2.1.9-beta.5,
file version 2.1.9.5. Process 53280 exited with the settled OpenMap 0.8.13,
separate backpack and Character bounds shown in the preceding table.
Process 40060 entered the world at 2114 × 1353 with all four panels closed.
Spanning to 4000 × 2560 restored the three open panels. Process 29164
spanned at character selection and restored the same three after world entry.

Both relaunches matched the baseline bounds to 0.01 UI units without
a UI reload or panel input. Collections stayed closed and retained its
saved position (99.81, 1614.29). The backpack moved briefly during exit
teardown. All three sessions recorded zero dropped observations, BugGrabber
errors, blocked actions and forbidden actions. The restart receipt matches
the package source. The trainer Escape case remains open on this build.

## Forever bag scope recorded through November 18, 2026

The rows below describe the local candidates reviewed in Offhand PR #129.
They do not claim that published Beta 36 includes those fixes. Earlier
provider traces and source studies are retained in the shared knowledge
project, knowledge/offhand-forever-bag-compatibility-20261117.md.

| Provider and tested version | Verified behavior | Remaining scope |
| --- | --- | --- |
| Native, Forever 70959 | Separate/combined target-clearing Escape; B and Shift-B toggles; window-first Escape; real NPC gossip and player inspection with the separate backpack on Offhand | Other equipped bags, combat, flight paths, other clients |
| Native, Forever 71037, `43b419e` | Separate backpack with real NPC gossip, native and early-opening Inspect. B closed the open backpack during player-operated combat. | In-combat Escape, other equipped bags and flight paths |
| Forever Bag Mover 0.8.0 | Vendor-saved Offhand placement; B/Shift-B using the same action; separate/combined Escape with special-window and native-panel fixtures | Actual NPC/inspection with that modifier enabled; conflicting vendor/Offhand positions |
| FlareUI 6.11, Bags active | Target-clearing Escape, explicit B close/reopen; OneForAll on/off | Full suite combinations and real interaction callbacks |
| Baganator 862 | First Escape target clearing, explicit close/reopen; earlier verified Options and restart persistence | Flight paths, combat, every layout/profile combination |
| Bagnon 12.1.11 | Offhand placement/reachability, target-clearing Escape and explicit B | Every optional module/profile combination |
| ArkInventory 3.12.17 | Target-clearing Escape and explicit B | Every rules/profile/module combination |
| BetterBags 0.9.5 | Classic and Next small Escape and explicit B | Next full Escape and other modes |
| BagSmith 1.9.0 | Offhand placement, target-clearing Escape and explicit B | Other replacement settings/profiles |
| ElvUI 16.01 | Target-clearing Escape, explicit B, Options, Mainhand dismissal control | Other full UI module combinations |
| DaylightUI Bags 1.9.3 | Target-clearing Escape and explicit B | Other full UI module combinations |
| DaylightUI replacement Spellbook, Talents and Trainer (Forever) — **placement resolved** | Moonweaver, build 71037, DaylightUI 2.2.3, Companion 2.1.9-beta.2, local development add-on, November 23. Naeluna Swiftmend's training list stayed visible with 184 services through Span and Restore. Spellbook and Talents remained reachable in both layouts, with zero BugSack errors in those checks. The parked native frames had 0.001 relative scale. The visible replacements retained normal scale. | Spanning with the trainer list open triggered a DaylightUI NPC repaint error at `Npc/Window.lua:380` (missing `choices`). Reproduced with the Offhand add-on disabled. The owner closed the placement report after live verification on Moonweaver. Moonweaver had zero talent points. Spending points and purchasing training were outside this placement check. [Report](https://discord.com/channels/1491522138371391691/1573894857351503973) |
| EllesmereUI Bags 9.8.9 | Target-clearing Escape and explicit B; another vendor-registered window retains priority | Detached reagent window and other full UI modules |
| AdiBags | No Forever live pass recorded | Identify a compatible Forever build or fork before claiming support |

Flight paths remain deferred. The 71037 combat result covers the native
backpack toggle. OneForAll
independence is directly verified for native separate/combined, FlareUI and
representative Baganator controls. Do not infer that every provider combination
was rerun with OneForAll disabled.

Actual NPC and inspection results:
[November 18 QA](FOREVER-BAG-ESCAPE-QA-20261118.md).

The November 21 retest reproduced early target clearing when Inspect was
visible outside both window registries. The corrected package passed that
case, ordinary portrait-menu inspection and real NPC gossip.
[November 21 native backpack retest](FOREVER-BAG-ESCAPE-QA-20261121.md).

For Moonweaver's Beta 39 tests with the native map and separate bags, see the
[November 23 release checks](FOREVER-BETA39-RELEASE-QA.md).

For out-of-combat Escape with an empty target, separate satchel placement,
Baganator and OpenMap reload behavior on the public Beta 38, Discord
`178bf64` and the local candidate, see the
[Beta 38 comparison](FOREVER-BETA38-BAG-MAP-QA-20261121.md).

For the crafting Escape handler, expanded Spellbook, and isolated Bagnon,
BetterBags, Bagnaros and Baganator checks on build 71037, see the
[November 21 Forever QA](FOREVER-CRAFTING-BAG-ESCAPE-QA-20261121.md).

### Inventory tooltip crossing the display boundary — resolved

Nin reported that an item tooltip crossed onto Mainhand while hovering a bag on Offhand. In live Forever testing with Baganator 854, the entire Hearthstone tooltip stayed on Offhand with the slot center about 37 physical pixels from the split. Beta 38 includes the tooltip placement fix. The owner closed the report on November 23 based on local verification. Nin's exact setup was unconfirmed at closure. [Discord report](https://discord.com/channels/1491522138371391691/1571130196268945538)

## Preserve the baseline when changing compatibility

- Add a regression case for the reported failure and a control for the behavior
  that must remain intact, such as explicit B/X close, Mainhand dismissal,
  another window's Escape priority, or feature disable.
- Keep provider adapters narrow. Verify frame identity, parent and capabilities,
  yield when they do not match, and avoid native item ancestry or shared secure
  dispatcher mutation. Unknown provider versions need a fresh check.
- Retest affected providers and one neighboring provider after shared-controller
  changes. Include OneForAll on/off when its interaction is relevant.
- Keep bag opening by the player separate from automatic vendor opening.
  Test the actual interaction reported by the user. A fixture alone cannot
  establish NPC, merchant, inspection, combat or flight behavior.
- Capture observer activation, timestamps, before/after state, position,
  effective visibility and current blocked/forbidden errors. Reject missing
  samples and expired traces. Keep names, GUIDs and private chat out of receipts.
- Combine the reviewed fixes on an integration candidate and test that exact
  ZIP with existing SavedVariables before release. Record the candidate ID and
  ZIP hash. Keep a known working package available for rollback.
- Promote narrow results into additional component receipts for maps, panels,
  tooltips, chat/HUD and topology as those scopes are verified. This initial
  bag receipt does not certify those other areas.

Required CI checks and a staged beta rollout are useful additional release
controls. Repository hosting settings and publication behavior were not changed
by this work.

## Forever error and quest-progress text

On November 21, 2026, a clean `71d6ae4` simulation of the reported
5118 × 1347 manual span placed `UIErrorsFrame` 60 UI units below the top
of Mainhand. Blizzard's native top inset was 122. The fix preserves the
frame's own top offset when switching its reference from UIParent to Mainhand.

Live QA used Forever 1.60.1.71037 and Companion 2.1.9-beta.1. With Offhand
disabled, the native inset measured 122. The packaged fix measured 122 with
Mainhand on the right using Companion geometry, on the left using a manual
half-width layout, and after returning to one window. Horizontal center
error rounded to zero in each case. Red error and yellow information previews
used Blizzard's event handler with the same two messages on each layout.
Toggling seam redirection, reloading the UI and scaling the message frame to
80% preserved the inset. An explicit anchor to the minimap survived realignment.
BugSack recorded zero new errors. The reporter used build 70959. Actual quest
progress and raid encounters remain outside this measurement.

### Books and readable items on Offhand

The [Discord book report](https://discord.com/channels/1491522138371391691/1573966761651470457) did not specify the WoW flavor or build. Before the correction, the Lua panel fixture reproduced both the lost native reading interaction after a workspace drag and an empty reader reopening from a stale saved flag. The archived Blizzard 9.2.7 ItemTextFrame XML calls CloseItemText on hide. The corrected fixture keeps the native panel slot and saved position, clears the old open flag and waits for the next book interaction. The lifecycle fixture also checks logout while the reader is visible.

**Passed on Forever 1.60.1.71037 on 24 November 2026.** Moonweaver opened *Bloody Note* in Shen'dar Highlands with the Companion span active. Page one and the Next button were visible on Mainhand. The player dragged the title onto Offhand, confirmed that turning the page changed the text, then closed and reopened the note at its saved spot. BugSack had zero entries in session 1014.

The player reloaded with the note open. At 04:20:04 the observer found the reader hidden, its open flag clear and its saved position intact at (705.52, 980.38) in workspace coordinates. After the player interacted with the note again, the 04:20:13 sample showed page one visible on Offhand with the same saved position. BugSack recorded zero entries in session 1015. The installed addon matched the checkout with runtime commit `8f7cef2`. The note was left open.

An earlier Forever check with Store Companion 2.1.9-beta.2 also exercised migration of a stale open flag. A local observer supplied the flag and a workspace position to the reload routine. The routine cleared the flag, kept the reader hidden and retained the position, with zero current-session BugSack errors.

## Combined Beta 45 Windows testing package

The candidate starts at Beta 44 revision 2 (`0512f58`). It brings together the paired workspace and window coverage work (`29f5550`), the Forever bridge and scanner integration (`833e9c7`), and the CoA 3.3.5a build 12340 addon and Windows Companion changes (`1c94e9d`). It also includes the display clarity guide, workspace geometry callbacks and diagnostics from the local development checkout. The macOS and Linux companions have independent versions and test packages.

To build the complete ZIP from this branch on Windows, run the following from the repository root.

```powershell
.\package.ps1 -Version 2.1.5-beta.45 -CompanionChanged -CompanionVersion 2.1.9-beta.5
python scripts/verify-addon-archive.py dist/Offhand-v2.1.5-beta.45.zip --revision HEAD --checksums dist/checksums-sha256.txt
```

Use `dist/Offhand-Complete-v2.1.5-beta.45.zip` for paired testing. Record its SHA-256 when reporting results, since earlier partial candidates display the same version numbers. Before in-game QA, run the compatibility checker with `--installed` pointing to the installed Offhand folder. Both full-restart paths passed on Forever 1.60.1.71139 with the `d48ef3c` package. Native backpack Escape still has a prior-build receipt.

### DaylightUI breath bar and addon inventory

Kintrok reported a saved breath bar half off Mainhand on scanner-dev6 with two 2560×1440 displays. Kintrok's local bridge change restored the bar after a DaylightUI layout write and reload. In a Lua fixture using the installed DaylightUI 2.2.6 `GameMovers.lua` and `EditMode.lua` with a simulated client, the original combined build (`b2fe343`) wrote TOP/TOP at X = −1950.4 and DaylightUI still considered the layout stale. The revised bridge wrote X = −975.2 from the same saved handle and DaylightUI accepted it as current. The placement regression also covers stock anchors, seam crossings, scaled handles, Mainhand on the right, vertically stacked displays and single-screen mode.

The inventory fixture checks the eight base DaylightUI windows, two Bags windows and one AuctionHouse window while scanning is off. It also checks exact folder exclusion for Offhand and precedence for a manually remembered window. The 11 global names were checked against installed DaylightUI 2.2.6 source. Live confirmation on the revised package is pending for the underwater bar and inventory on the reporter's profile.

#### Moonweaver live check, November 29, 2026

Moonweaver ran Forever 1.60.1.71139 with Offhand Beta 45 (`d48ef3c`), DaylightUI 2.2.6 and Windows Companion 2.1.9-beta.5. The installed-source comparison returned zero differences. The complete testing ZIP had SHA-256 `fa334b84871eeb9d4cd00f57de762415097362393f9dd38e0d9f27dcbaaf5e46`. The 4000×2560 span used a 1440×2560 portrait workspace on the left and a 2560×1440 landscape Mainhand on the right, with their bottom edges six pixels apart.

After the DaylightUI layout write and reload, Moonweaver swam underwater under player control. The saved breath-handle X was +548.57 UI units. The active native timer retained that TOP/TOP offset, and both its labelled bar and the visible DaylightUI skin fit inside Mainhand. With scanning off, Find Addon Windows listed 82 of WoW’s 83 addon folders and omitted exactly `Offhand`. The browser showed eight base DaylightUI windows, two under `DaylightUI_Bags` and one under `DaylightUI_AuctionHouse`. The same counts by owner persisted after loading DaylightUI, when the inventory listed 84 of 85 folders.

The underwater and inventory captures recorded zero Lua errors. A truncated QA cleanup slash command produced one syntax error after the captures. Cleanup restored the original active Edit Mode layout at index 5 and the three original custom layouts, and removed the temporary test layout. Earlier live runs had already exercised trainer gossip, ordinary Inspect and early-shown Inspect with the native backpack open, so this session skipped repeating Escape. The backpack and full-restart receipts remain unchanged by these two checks.

### Full client restart with portable Companion Beta 5

On November 29, Moonweaver tested both full-exit and Battle.net relaunch paths with the same `d48ef3c` package and portable Companion executable (SHA-256 `dfcc8f5c1133d70739c798cc574fd09d712c542c685a77f0f7ab28c21362a5d0`). With OpenMap 0.8.13 and the separate Blizzard backpack, the settled bounds below matched in the baseline process (PID 52684) and after both relaunches. Baganator and MoveMyBags were unloaded.

| Window | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| OpenMap | 19.05 | 1313.00 | 1064.00 | 603.00 |
| Backpack | 637.62 | 142.38 | 178.00 | 305.00 |
| Character | 33.45 | 885.48 | 631.00 | 484.00 |

The measurements are in UIParent units. Collections stayed closed with its saved position at (99.81, 1614.29). Baseline session 4 recorded the spanned positions at row 11. The first relaunch (PID 24060) entered the world in a 2114×1353 window with all four panels closed (session 5, row 3). After spanning, row 6 recorded the restored positions before logout. That was a passive sample because the slash marker did not register. The second relaunch (PID 24680) spanned at character selection and restored the same positions on world entry (session 6, row 5). Neither relaunch involved panel input or a UI reload. Windows measured the same 4000×2560 client and visible monitor bounds for all three spanned checks.

The qualifying observations recorded zero Lua errors, blocked actions or forbidden actions, and the three sessions dropped zero rows. In an excluded setup, MoveMyBags placed the backpack on Mainhand. A QA helper also triggered an unrelated Blizzard UI error during setup. OpenMap was present throughout. These observations refresh the [workspace restart receipt](../tests/compatibility/forever-workspace-restart.json). The separate backpack Escape receipt retains its earlier test date and source fingerprints.

### November 30 paired Beta 45 and Companion Beta 5 restart test

Both full exits and Battle.net relaunches passed on Forever 1.60.1.71139 using the November 30 Windows candidate and portable Companion 2.1.9-beta.5. The baseline had OpenMap 0.8.13, Character and the separate Blizzard backpack open on the portrait workspace. Collections was closed with its position saved. The test used an isolated copy of the account settings with MoveMyBags and Baganator disabled.

| Companion span timing | Observed result |
| --- | --- |
| After world entry | PID 17200 entered the world at 2114 × 1353 with all four panels closed. Companion spanned at 29.786 seconds after login. The three panels matched the baseline by 31.301 seconds. |
| At character selection | PID 50160 reported 4000 × 2560 at login and world entry. The three panels matched the baseline by 2.964 seconds after login. |

The restored rectangles in UIParent units were OpenMap (19.05, 1313.00, 1064.00, 603.00), backpack (637.62, 142.38, 178.00, 305.00) and Character (33.45, 885.48, 631.00, 484.00). Collections stayed closed at saved position (99.81, 1614.29). The observer captured 40 state samples across the baseline and both relaunches, with zero dropped samples, Lua errors, blocked actions or forbidden actions. Neither relaunch used panel input or a UI reload. An earlier setup launch returned to Reconnect before world entry and was excluded.

The separate native backpack Escape test still needs a class trainer and an inspectable player in range on this build. The next run refreshed the [workspace restart receipt](../tests/compatibility/forever-workspace-restart.json).

### November 30 map candidate cold restart and Prat

On Forever 1.60.1.71139, addon candidate `db221ab` and portable Companion 2.1.9-beta.5 restored OpenMap 0.8.13, Character and the separate Blizzard backpack after two full Battle.net relaunches. The baseline, late-span and early-span processes recorded 25, 8 and 6 panel observations respectively, with zero Lua errors, blocked actions, forbidden actions or dropped observations.

| Span timing | Four-panel result |
| --- | --- |
| After world entry | PID 17176 entered at 2114 × 1353, with OpenMap, Character, backpack and Collections closed. The 4000 × 2560 span appeared at 13.699 seconds after login. The three open panels matched the baseline by 14.725 seconds. |
| At character selection | PID 45392 was already spanned at login and world entry. The three open panels matched the baseline by 1.850 seconds. |

The restored UIParent rectangles were OpenMap (11.90, 1307.06, 1064, 603), Character (33.45, 885.48, 631, 484) and backpack (637.62, 142.38, 178, 305). Collections remained closed with its saved position (99.81, 1614.29). The backpack moved during exit teardown on all three runs. [Workspace restart receipt](../tests/compatibility/forever-workspace-restart.json).

Prat 3.9.117 loaded during both relaunches. Before exit, native ChatFrame4 was visible and undocked on the portrait monitor at (295.70, 679.30, 430, 120). Offhand saved its top-left at (295.70, 799.30). At the following single-monitor login, the window was still visible and undocked, but its Offhand save had disappeared. Applying the span left it at (181.93, 417.93, 430, 120). The character-selection restart inherited that state. A second temporary tab remained docked. The reporter’s two-detached-tab arrangement still needs independent acceptance.

### Paired Forever restart with preserved detached chat on 404feb4

The previous Default profile contained an undocked Prat window at (295.70, 679.30, 430, 120). On 404feb4, the client retained its saved Offhand position through equal-revision Companion recovery, Blizzard’s startup chat reconstruction and a later span. The four values give the lower-left corner, width and height in UIParent units.

Two independent full launches then used identical copies of the newly saved account settings, character settings and native chat cache. Prat 3.9.117 was loaded on both. Native slot 4 stayed visible and undocked on Offhand at (219.51, 1157.01, 430.00, 120.00), with the saved top-left rectangle (219.51, 1277.01, 430.00, 120.00). The second tab was detached on Mainhand at (2268.28, 522.35, 430.00, 120.00), with saved position (2268.28, 642.35).

| Span timing | Observed result |
| --- | --- |
| After world entry | PID 25664 entered at 2114 × 1353 with the four workspace panels closed. Companion spanned at 12.500 seconds after login. OpenMap, Character and the backpack matched the baseline by 14.083 seconds, and the chat measurements matched after the span. |
| At character selection | PID 48400 reported 4000 × 2560 at login and world entry. The three open panels matched the baseline by 2.835 seconds. The chat measurements matched on the same baseline. |

After the early-span observations, physically dragging the Mainhand test tab back to the native General dock removed its Mainhand position and preserved the detached Offhand tab. The Character panel covered the latter tab. An identity-checked native `FCF_Close` closed that disposable slot, removed only its Offhand position and left the Mainhand tab docked.

Collections stayed closed with its saved position. The 41 panel observations recorded zero Lua errors, blocked actions, forbidden actions or dropped samples. [Workspace restart receipt](../tests/compatibility/forever-workspace-restart.json).

## Questie and Hunter target checks on Forever, November 30, 2026

On build 1.60.1.71139 with Questie 12.15.0 and
QuestieDB 1.1.6, an old Offhand Mainhand position moved the Ctrl-dragged
tracker back when Character or Spellbook opened. Escape then hid it. The
Beta 45 follow-up gives Questie ownership of its tracker root. On the same
profile the tracker kept its Questie anchor through Character, Spellbook,
backpack, the Game Menu, Return to Game and a UI reload.

On Zephras Isle, a stock tracked quest opened details and pinged its pin
with the map already open, with Offhand enabled and disabled. Disabling
Blizzard quest POIs hid the pin even though selection, details and ping
still updated. Questie’s title selected the quest and opened its zone.
Its round focus button changed the supertracked quest.

With EllesmereUI Unit Frames 9.9.6, `/offhand diag panels` reported the
target frame hidden with no target and visible when the test Druid targeted
self. The affected Hunter and vendor profile still need a live capture.

## CurseForge follow-up, November 30, 2026

| Report | Beta 45 candidate regression | Live evidence still needed |
|---|---|---|
| Error on leaving the world | The transition callback skips unrelated frames before reading visibility. An unreadable value retains the previous panel or bag state. The regression reaches the final save with restricted, throwing, visible and hidden controls in the same transition. | Reload and exit on the client that recorded five secret-boolean errors. The report did not identify its build. |
| Equipped bags vanish on a new character | A stale workspace record can no longer hide the native BagsBar on Restore or move it when spanning again. Offhand also yields separately positioned MoveMyBags containers during recovery. | Compare the two character layouts on Edit Mode exit and respan. Separately verify the reagent bag's independent position on reload and relog. `/offhand diag panels` includes native bag-control visibility, alpha, parent and bounds. |
| Controller buttons operate an open panel | The Forever workspace Back override now requires the native SmartNavigation Back binding. The regression preserves competing bindings and checks the secure release on combat entry. `/offhand diag debug` includes base and effective button bindings at combat entry, pointer position and reticle position. | Verify the player's binding and ability with an open panel. Stacked native unit hover requires a hardware test. |
| Setup slowdown | An unrelated CVar event no longer rebuilds the placement page. Displaying the saved seam value no longer rounds it or applies the full layout. Window-mode events and manual edits still update the UI. | Measure frame times during the reported calibration loop and after closing setup. The separate 9 FPS report needs the name and units of its resource counter. |
| Curator screens disappear | Generic popup and registered-panel recovery preserve frames sized by multiple anchors. A full-canvas overlay modeled on Curator retains both corners on a mixed-height layout. Single-anchor windows still recover. | Open the affected Curator screens on a spanned Forever client and confirm they retain native size. |
| Angler's Journal book opens partly outside a display | Versions 1.5.0 and 1.5.1 use the same fixed-size book and allow it to open in a gap between displays. The bridge checks the book on open and layout changes, preserves custom positions and returns its original anchor when that corner is usable again. | Open the journal on the affected display layout, check that the entire window is readable, then Restore and check its position and Escape behavior. The reporter's version and client are unknown. |
| A map jumps on a mixed-height span | `/offhand diag panels` records the World Map window, displayed map ID, native zoom, player map ID and both the Zone Map and its drag tab where the client exposes them. A Lua regression covers restricted values and older clients with missing methods. | With the affected map open, compare the output immediately before and after the first jump. Record the triggering action and whether the border, the displayed map, or the view inside it moved. |

The November 30 CurseForge tests used simulated frames and input. The source
fingerprints for earlier Forever Escape and full-restart evidence changed.

### Live OpenMap 0.8.15 cold restore with an oversized vendor window

On Forever 1.60.1.71139, the private Beta 45 candidate `cf-live-qa3` and
Windows Companion 2.1.9-beta.5 passed both cold restart timings with
OpenMap Auto-Fit enabled. Two earlier launches restored the vendor's
1202 × 720 window at full scale. Its right edge extended 152.35 physical
pixels beyond the 1440-pixel portrait monitor. The earlier 1064 × 603
vendor preset fit and had masked the failure.

With the same oversized vendor settings, the repaired baseline and both
relaunches used scale 0.892798. On a 4000 × 2560 physical canvas, the
map's left edge was 14.72 pixels from the portrait edge and its width
was 1408.50 pixels. The post-login span restored the panels 1.07 seconds
after the first spanned observation. With Companion already spanned at
character selection, the panels returned by 2.96 seconds after login.
Character, the separate backpack and the two visible undocked Prat
3.9.117 tabs returned to their measured positions. Collections stayed
closed with its saved position. The 22 panel samples across three full
launches recorded zero Lua errors, blocked actions, forbidden actions or
dropped observations. [Fresh paired restart receipt](../tests/compatibility/forever-workspace-restart.json).

In a separate timed delivery test on this build, native General and a detached
Prat tab both handled six private time-played replies at five-minute intervals
through minute 25. Both tabs appended all twelve system lines and remained
visible at the bottom of the chat history. In the Offhand-disabled control
they handled all five replies through minute 20 before a realm disconnect at
21 minutes 23 seconds. Delivery on the reporter's channel remains unverified.

All four equipped bags opened and closed separately. A clean Edit Mode
enter/exit, a Companion Restore and a respan kept the native bag bar,
backpack and equipped-slot controls visible on Mainhand. This was an existing
character with a deliberately stale Offhand bag-bar record. A new character
on the reporter's native layout and the independently moved reagent bag
still need testing.

## Gamepad map and bag report, December 2, 2026

The reporter withdrew the vendor-exit bag closure. Their remaining symptoms were the map closing when speaking to an NPC, needing a mouse click to resume gameplay after opening a panel or closing the NPC window, losing left-stick autorun, and missing tooltips. The report identified Gamepad mode but omitted the client build, addon version, controller provider, and tooltip target. The investigation used the Beta 47 addon and the Forever 1.60.1.71139 UI source.

| Symptom | Finding | Physical controller check |
|---|---|---|
| Map closes on NPC interaction | Blizzard registers the compact World Map, gossip, quest and merchant windows in the left panel slot. Showing a new occupant can hide the old one. The Gamepad adapter leaves this transition under native control. [Map registration](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_WorldMap/Blizzard_WorldMap.lua#L135) · [NPC panels](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIParentPanelManager/Mainline/UIPanelWindows.lua#L18-L25) · [Slot replacement](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua#L386-L395) | Open the compact map on Offhand, release focus, then talk to a gossip or quest NPC. Record whether the map is visible and which window holds the left slot. Repeat the failing interaction with Offhand disabled. |
| Mouse click needed to resume gameplay | Opening a panel takes controller focus. Closing an NPC window can focus a surviving panel. Beta 47 recognizes generic navigation Back but misses the map, quest-list and combined-bag footer bindings. The candidate routes their top-level Back press through Blizzard’s native focus binding while an eligible workspace panel has focus outside combat. [Focus after closing a panel](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_GamepadSharedUtility/FrameControlsManager.lua#L498-L536) · [Map footer](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_WorldMap/Blizzard_WorldMap.lua#L1192-L1233) · [Bag footer](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua#L3531-L3556) | With workspace persistence enabled, open a parked map or combined bag. Press Back (B on Xbox), then open the other panel without touching the mouse. Close an NPC dialog and press Back again if the surviving panel takes focus. Repeat with quest details, a search box, a held bag item, and a player-assigned action. Check that each retains its usual Back behavior. |
| Left-stick autorun unavailable | The gameplay legend shows autorun on the stick press. The focused map uses stick motion to pan and the press for a waypoint. [Gameplay legend](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Gamepad/UI/PersistentInputLegend/GamepadPersistentInputLegend.lua#L332) · [Map controls](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_WorldMap/Blizzard_WorldMap.lua#L1210-L1234) | Test the player’s actual autorun binding with the panel closed, then open and focused, then still open after Back. Check stick tilt and stick click separately, then repeat with bags. |
| Tooltips missing | UI focus disables native free-look hover. A controller-selected bag item and a map pin receive hover through separate UI paths. [Free-look hover](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_GamepadSharedUtility/FrameControlsManager.lua#L897-L901) · [Bag item](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua#L1705-L1750) · [Map pin selection](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_MapCanvas/Blizzard_MapCanvas.lua#L1295-L1313) | Compare the same world unit before opening the panel, during UI focus, and after returning to gameplay. While navigating the UI, select an occupied bag slot and a map pin that normally displays a tooltip. Record which target fails. |

On the private candidate, run `/offhand diag gamepad capture`, close chat, and perform one sequence. Run `/offhand diag gamepad` before reloading to print the result. It samples every 100 ms for up to 30 seconds and keeps up to 32 changes. The header records the client, controller owner and persistence setting. Each line records visible native roots, the left panel slot, focus, effective Back, stick bindings, free-look hover permission and GameTooltip visibility and owner. An unavailable value prints as `?`. A transition between samples can be missed. For a replacement bag or map, also record its name and version.

The Lua regression failed on Beta 47’s map-footer route and passed with the candidate. Nested actions, competing bindings and the secure combat clear are covered by simulation. A matched hardware run is still needed for panel displacement, autorun, visible tooltips and combat input. The existing **Offhand Monitor > Controller controls > Assign Focus Button** option provides a dedicated gameplay/window toggle on released builds.

### Forever hardware results for `gamepad-focus-1`

The private Beta 47 candidate at `cf4fa901` ran on Forever 1.60.1.71139 with native Gamepad UI, an XInput controller, and workspace persistence enabled. Companion 2.1.9-beta.6 spanned a portrait workspace to the left of the gameplay display. OpenMap 0.8.15 was installed.

| Physical test | Observed result |
| --- | --- |
| Baganator 871 on the workspace | B kept the backpack open and stick-click autorun worked. The trace moved from UI focus with free-look hover disabled to world focus with hover enabled. The selected Hearthstone had an item tooltip. The tester saw no guard tooltip. |
| Stock Combined Backpack with Baganator disabled | A selected item showed its tooltip. B kept the bag open and the tester could turn the camera without clicking. |
| Compact map with its quest list focused and bags closed | B kept the map open, the camera turned without clicking, and stick-click started and stopped autorun. The timed trace saw the quest list setup and ended before the tester's Back press. The post-press screenshot showed the map and the gameplay input legend. |
| Speaking to a Stormwind City Guard | The dialogue replaced the open map. The tester had to back away to dismiss the dialogue and could turn the camera afterward. Aiming at the guard with the panels closed also produced no visible unit tooltip. |

With Offhand and Baganator disabled, B closed the compact map. The tester could not initiate a guard interaction with the native map open. With both panels closed, the same guard still had no visible controller-aimed unit tooltip, and B closed the guard dialogue. The candidate dialogue test began with the map open, so the cause of the dismissal difference remains unresolved. Combat input and map-pin tooltips remain untested on hardware.

The compatibility checker ran all 232 Lua suites, validated six manifests and compiled 238 runtime Lua files. All 13 checker tests passed. The earlier Forever native bag Escape and workspace restart receipts require new live runs against this source before release.

With the calibration wizard on step 3, the saved seam remained at 0.36
after a display refresh, and the 95th-percentile frame interval was at most
16 ms both in the wizard and after closing it. An isolated preview of
Curator 1.15.0's crate retained both native corners and full-canvas size
through Offhand's scan. Angler's Journal 1.5.1 loaded, but the selected
character lacked Fishing, which the vendor requires to open the book.

See the [Forever beta.55 temporary HUD test](audits/temporary-hud-qa3/README.md) for resize, reload and return checks. The [QA4 Chattynator retest](audits/chat-return-qa4/README.md) covers the return at a different UI scale with the primary chat panel assigned.

[QA5 on Forever](audits/forever-regression-qa5/README.md) covers the HUD return offer after both disable paths and the narrow Baganator and OpenMap split.
