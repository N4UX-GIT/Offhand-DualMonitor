# Built-in EllesmereUI Bridge

## Native Gamepad UI on Forever 71619

For Align Gamepad Aim, test both workspace sides with the visible game in the middle third. Run `lua tests/forever-ellesmere-gamepad-sides.lua`. With the Classic side bars enabled, check the sole Bar 4 link to SCREEN_RIGHT and the original pair of Bar 4 and 5 captures. Repeat with a deliberate Bar 5 position. Switch to keyboard mode without removing the padding and check clearance from the quest tracker. The bridge keeps the user's visibility choices and leaves saved positions alone.

For a controller-only action display, use EllesmereUI’s Global Settings → Gamepad → Hide Bar When Using Gamepad for the keyboard rows, stance and pet bars. On this client the stock Gamepad UI hides the keyboard micro menu and bags. The Classic right end cap follows the bag bar. An enabled keyboard main bar can obscure the left half of the centered Blizzard XP bar even with Offhand disabled. Test actual visible controls and chat text separately from empty parent frames.

With EllesmereUI 10.2.5, verify the visible text under the separate chat panel. Blizzard's text layer can have zero alpha while the replacement frame is fully visible. On a span the bridge projects the recognized Classic wizard chat above the controller actions, keeps the default durability warning clear of chat and places the optional captured rows near the top. It leaves the controller HUD, bindings and profile data alone. Test the matching wizard point, an intentional workspace save, a separate controller owner and a single window with `lua tests/forever-ellesmere-gamepad-chat.lua` and the alert and numbered bar tests. Repeat the placement checks in the live client.

On the first resize, a previous pixel grid must agree with the three captures and a separate fractional MainBar position. In Gamepad UI, hidden MultiBar5–7 may be parked at TOPLEFT with zero offsets. The keyboard Edit Mode lookup fails for those placeholders. A custom save that snaps to the identical default remains indistinguishable from a capture.

## Optional action bars 6–8 on Forever

EllesmereUI 10.2.5 retains its initial Blizzard capture when the setup wizard hides these rows. When enabled, a stock horizontal row of 12 buttons can straddle the seam. The bridge compares both the native TOP anchor and the saved CENTER point to the capture before moving the visible holder. It leaves the saved profile alone. A custom Y still matters at x=0. The default stack reserves space for the target even while hidden. Run `lua tests/forever-ellesmere-numbered-bars.lua` and check a live resize before reloading. Test both sides, a single hidden row, a custom position on the seam and a return to one window.

Keep the rows together. If the lower band is occupied, use the upper center of Mainhand so the Blizzard swing timer, cooldowns and buff slots remain clear. Check the timer and unit bounds as well as the button edges.

## Forever anchor review

Before accepting an EllesmereUI update, run `python scripts/audit-ellesmere-anchors.py "<AddOns>" --list` on the complete Forever installation. The check compares the manifest and non-library Lua sources with [the reviewed 10.2.5 inventory](../../docs/ellesmere-anchors.json). A missing optional module means the comparison is incomplete. Review source changes even when the number of matches stays constant. Use `--snapshot <new-file>` outside AddOns for comparison. An inventory update does not enable a new runtime version.

Run `python -m unittest discover -s tests -p test_ellesmere_anchors.py`, `lua tests/forever-ellesmere-defaults.lua` and `lua tests/forever-ellesmere-alerts.lua`. Check Active Stance, Bobber Indicator, Junk Items, Waypoint Arrow and custom XP and reputation bars on both sides of a span, through Unlock, reload and Restore Window. Check explicit placements and links before and after. The bridge never edits their saved positions.

On Forever 1.60.1.71619 with 10.2.5 the QA6j live pass measured all six default anchors within half a physical pixel of both gameplay centers. For stance, bobber and reputation the frames were hidden. Always check actual artwork separately. Allow for the provider's pixel rounding when identifying a verified default. Retain the exact original point for restoration. Session checks run independently of the linked HUD after registration and position replay, and defer while the display geometry is changing.

Repeat the level-up preview and copy dialog, check keyboard focus and Escape, then test the cursor-relative link prompt. The bridge observes the provider's toast and dialog presentation functions. It leaves the dimmer, link prompt, message contents and keyboard handlers to EllesmereUI. Extra Action Button and Favor Bar are excluded by the Forever provider, and Encounter Bar belongs to Blizzard Edit Mode.

## Bridge overview

Built-in Offhand bridge for the **EllesmereUI** suite. `Bridge.lua` supplies
facts only (ownership roles, guidance, diagnostics segments and the aura-bar
and DataBars frame rule, the EllesmereUIBags bag facts and the locale key names
of the HUD layout transfer texts; its header lists them).
`Scale.lua` is the former `Core/EllesmereScaleCompatibility.lua` moved behind
the bridge contract, with unchanged behaviour. `Bags.lua` is the former
EllesmereUI bag Escape adapter and persistent-root branches of
`Core/BagPersistence.lua` and its close button finder of
`Core/WorkspaceChrome.lua`, moved the same way as the EllesmereUIBags bag
provider. `Windows.lua` is the former EllesmereUI window fitting of
`Core/PopupBounds.lua` and the chat bubble ownership probe of
`Core/ChatBubbles.lua` (and the onboarding profile backup advice), moved the
same way. `Layout.lua` and `Preview.lua` are the former
`Core/ForeverEllesmereLayout.lua` and `UI/EllesmereLayoutPreview.lua`, the HUD
layout transfer, moved the same way. `Layout.lua`, `Scale.lua` and `Windows.lua`
share one bridge object (registered as `EllesmereUI`) through the bridge
namespace.

## Forever window and span recovery

### Forever Classic reset

EllesmereUI 10.2 gives its Forever Classic preset a shared screen edge.
The bridge recognizes the links from `SETS.foreverclassic` in
`EllesmereUI_LayoutSets.lua`. It moves the two ends of the anonymous
`SCREEN_BOTTOM` strip defined in `EUI_UnlockMode.lua` to Mainhand and asks
EllesmereUI to propagate its links. This keeps the main bar, the two upper
bars, player and target frames, pets and cooldowns in their original
formations, including deliberate overlaps. The strip returns to its
original bounds on a single display or on disable.

The vertical fourth bar follows a separate `SCREEN_RIGHT` edge. When the
Mainhand ends before the right edge or fills only part of the height, the
bridge fits that edge too, provided no extra frame depends on it. The
compact player offset uses the Mainhand height.

The wizard stores the minimap and tooltip as offsets from the centre of
the screen used for setup. Their positions identify that screen's dimensions
so the bridge can recognize the original left and right corner placements.
Individual roots are eligible only at their original offsets. The vendor
retains ownership of the saved positions, links, scaling and text.

For this linked preset, **Fit HUD to Mainhand** offers the unchanged action
bar module to create a new profile through EllesmereUI's import dialog.
The new profile inherits the live links from EllesmereUI's partial import.
Screen-specific temporary offsets stay out of the import. The offline
`tests/forever-ellesmere-classic.lua` fixture checks the 2530 by 1353 reset
reference at 64% scale, right-hand projection, Unlock Mode, profile copy
and return to one display.

### Other wizard choices

Classic Center, Healer Hub, Low Profile and Wide Angle use independent
centres. The bridge checks the active bar arrangement and translates those
roots as a group. A control wider than its destination keeps the vendor's
scale. A smaller control that crosses an edge is brought inside Mainhand.
Choosing Fit copies the original module. The temporary projection stays
out of the saved positions. The Edit Mode card keeps the existing layout
when resuming setup. On new profiles the vendor substitutes Classic Center.

Run `lua scripts/test-ellesmere-layouts.lua <EllesmereUI-folder>` and
`lua scripts/test-ellesmere-bridge.lua <EllesmereUI-folder>` from the
checkout to exercise matching 10.2, 10.2.2 or 10.2.5 provider files.
These offline replays use local provider code and simulated frames.
The 10.2.2 replay reproduced the skipped layout recovery on all 2,256
Forever Classic cases before the version check was updated. It then
passed all 11,280 cases across five presets, including Unlock and return
to a single display. Live measurements below refer to 10.2 unless otherwise stated.

The 10.2.5 HUD check requires matching core, Action Bars and Unit Frames
versions. It enables layout recovery and the bounded startup checks. The
separate version checks for wizard hooks, profile imports, chat, cooldowns
and other modules still apply. The numbered button font check has its own
version list. On Forever 71619 the QA6d test moved the linked bars and both
visible unit frames from the seam to the right monitor. Returning to a single
window restored the original frame positions. See the
[live comparison](../../docs/QA6D-ELLESMERE.md) for scope and measurements.

The [reversed monitor test](../../docs/QA6G-ELLESMERE.md) covers the
10.2.5 Forever Classic opt-in to native Modern preset handling. The
separate Forever Essentials Loot Feed and QoL warning checks require
matching 10.2.5 core and feature modules. They temporarily translate
default anchors and preserve manual positions and the warning's Y offset.

### Older absolute placements

EllesmereUI 10.2 can retain absolute action bar offsets from another window
size. On Forever, two upper bars can collapse into each other on one display.
On a span, those offsets can put the main bar across the seam. The bridge
recognizes the two-row arrangement from the original UIParent anchors,
including offsets that extend outside the window before clamping. On a live
resize EUI can change a bar's anchor from CENTER to BOTTOM or RIGHT. The
bridge compares the two unclamped origins within one UIParent unit so a
pixel-grid adjustment can be recovered while a changed placement wins.

At login and after `/reload`, EllesmereUI ActionBars 10.2 restores saved
anchors during setup and again after visual styling. On Forever, the bridge
checks the HUD on the first timer callback and every 0.2 seconds for 12 more
checks. Chaining the checks keeps the interval from expiring during loading.
These extra checks skip Unlock Mode and stop on disable or logout. They
do not restart on zone changes. Bars may briefly overlap before the provider
registers them or between its restore and the next check.

The ordinary bridge refresh fits the displaced rows around the native menu
and other visible obstacles. A fixed EUI tooltip slot that collides with
the minimap or tracker can be fitted temporarily. EUI still controls the
tooltip and can reapply its saved slot on hover until the next refresh.
Cursor tooltips keep their own behavior. The bridge also checks
the paired right bars, a displaced shard transfer indicator and the first
damage meter at its vendor default. A header drag or resize that saves a meter
position takes precedence. The bridge changes only the offset of a verified
single anchor through `UpdateBridgePoint`. It skips combat, respects profile
overrides and controller ownership, and releases unchanged temporary points
when disabled. The HUD preview still offers the temporary bar positions for
explicit import.

On a span the bridge also checks stock center anchors for EllesmereUI 10.2
alerts, loot rolls, whispers, timers, the character crosshair and the
resource bar parent. Each keeps its vertical offset from Mainhand's center
or top edge, including when the monitors are stacked. Linked or manually
moved alerts keep their own placement. If an event recreates or resets
an alert, it can briefly appear at the span center until the next eligible
refresh outside combat. The provider has no separate spell activation
overlay. Its button glows follow the action bars.

### Blizzard Edit Mode and EllesmereUI Unlock Mode

Opening either editor keeps the temporary HUD positions in effect. Unlock
Mode can show handles for hidden units, pet bars, raid and party containers.
The bridge checks their underlying rectangles before the editor opens and
fits displaced roots without showing the frames. It also checks the resource
cast bar, reminder row, flight timer and Battle.net toast. Outside the
Forever Classic reset, chat keeps its workspace position. Frames linked to other elements stay under the suite's
control. A unit with its own standard cast bar attached directly below it
can move as a unit. The bridge leaves the cast bar attachment to EllesmereUI.

The temporary damage meter position reserves space for the pet handle.
For the older two-row arrangement, the bridge also checks for a
bottom-centred player frame, a right-relative target and the standard
target-of-target position overlapping the player. The different anchors
can put the target across the player on one screen or under a vertical
action bar on a span. The bridge keeps the target and its cast bar in
place. When needed, it fits the player to the left, finds clear space
beside the target for the small frame, and moves the two vertical bars
together. This requires the original positions to match the saved ones.
Custom target-of-target offsets and nonstandard links disable this correction.

EllesmereUI converts the raid container's saved top offset to a distance
from the bottom of the current window. After a resize the bridge checks
both offsets against the same saved top edge before fitting the container
again. A different saved position takes precedence.

EllesmereUI 10.2 hides Blizzard's secondary buff bar viewer at an offset
of (−10000, 10000). Its selection box can still appear in Blizzard Edit
Mode. For that exact hidden viewer the bridge uses EllesmereUI's
`SetEditModeChildInert` helper on the selection box, then restores the
box when editing ends or the viewer returns. It leaves the native viewer,
its anchors and Blizzard's layout data alone. A different initial alpha
or mouse setting prevents the bridge from taking control of the box.

If EllesmereUI reapplies an old position while opening Unlock Mode, the
bridge can refit the root and call the visible mover's `Sync()` to update
its outline and drag origin. Once it detects a drag or selection, the
bridge pauses these adjustments until Unlock Mode closes. EllesmereUI
handles nudging, saving and discarding changes. Recovery never calls its
position save callbacks.

The [window test](../../docs/DPP-WINDOWS-LIVE.md) captured the original issue
on Forever 1.60.1.71542. The [offline regression](../../tests/forever-ellesmere-recovery.lua)
models the full-size window, right-side Mainhand, resizing both ways,
hidden frame recovery, editor entry and a discarded drag. The
[editor captures](../../docs/EDITOR-PLACEMENT-LIVE.md) describe the
failures that prompted these changes. Provider behavior was
checked against the 10.2 package, especially `EUI_ActionBars_Init.lua`,
`EUI_ActionBars_Bars.lua`, `EUI_BlizzardSkin_TooltipAnchor.lua`,
`EUI_DamageMeters_State.lua`, `EUI_UnlockMode_Movers.lua`,
`EUI_UnlockMode_Session.lua`, `EUI_UnitFrames_Unlock.lua`,
`EUI_RaidFrames_PartyLayout.lua`, `EUI_RaidFrames_Reload.lua`,
`EUI_CDM_Blizzard.lua`, `EllesmereUI_SharedHelpers.lua` and the public
`loadPosition` field built by `EllesmereUI.MakeUnlockElement`. These checks
do not establish live protected-button or combat safety.

## DataBars bars

EllesmereUIDataBars creates each bar as `EllesmereUIDataBarsBar<id>`, a movable
child of `UIParent` it places with `SetPoint` only (so it is never user
placed): its saved point, a screen edge or full length, and Unlock Mode moves
and links. A bar without a saved position sits at `UIParent` `CENTER` 0,0,
re-applied on every `ApplyBar`. Offhand's generic popup rescue
(`Core/SeamRedirect.lua`, the 2 s pass) moved any such root at `CENTER` 0,0, or
one reaching above the game rectangle on the game side, onto the centre of
Mainhand, including a bar the player had placed over the minimap. The bars are
now in the frame rule `externalHUD` (pattern `^EllesmereUIDataBarsBar%d+$`),
like the player aura bars, so the rescue, Canvas panel movement and learned
windows leave them to EllesmereUI.

A bar EllesmereUI keeps at its own default goes to the game rectangle instead
(`Windows.lua`, a `Shared.NewAnchorFitter` from
`Bridges/Shared/DefaultAnchors.lua`). On every core refresh (the Forever 0.5 s
tick included) and on geometry changes, on Forever, it takes the bar ids from
DataBars' profile (read through `EllesmereUI.Lite.GetAddon`) and keeps one spot
per `EllesmereUIDataBarsBar<id>`: `CENTER`/`CENTER` at 0,0 with `refit`, so the
vendor's re-apply is followed at once from the bar's own `SetPoint`. The
spot's `default` answers only while the bar is at the vendor default by the
vendor's own test in `ApplyBarPosition`: its `savedPos` has no `point`, it is
not full length and has no valid screen edge for its orientation; it must also
not be linked (`EllesmereUI.IsUnlockAnchored("EDB_<id>")`), and Unlock Mode
must be closed. While Offhand is enabled and spanned such a bar sits at the
game rectangle's centre; when the span ends it goes back to `CENTER` 0,0. A
bar with a saved point or a link, a bar no longer in the profile, and every bar
while Unlock Mode is open are never touched, even when they sit exactly where
the fitter would put them. A protected bar is not moved in combat and gets no
hooks; the next refresh moves it. Nothing is written to EllesmereUI's saved
variables. The fitter and the `externalHUD` rule do not compete: the rule only
keeps core's generic rescue off the bars, and the fitter is their one mover.

## What Scale.lua does

- While Offhand is enabled and the game is spanned (and not in combat),
  EllesmereUI's pixel grid (`EllesmereUI.PP.mult`) follows the live UI root
  Offhand sets, not the scale saved in EllesmereUI's profile. The saved scale
  is never rewritten.
- It hooks `PP.UpdateMult` so every vendor refresh keeps that grid, and
  `PP.SetUIScale` so a scale the player picks in EllesmereUI is followed by one
  full Offhand layout on the next frame that keeps the chosen scale. Several
  slider changes in one frame give one layout; nothing runs in combat, while
  Offhand is disabled or while the game is not spanned.

## How core reaches it

- `RefreshScale()`: called on every full layout pass, right after Offhand
  applies its global UI scale and before the viewport updates, where core
  called the module.
- `Offhand.API.RequestFullLayout(true)`: the layout after the vendor's setter.

It registers on every client before EllesmereUI exists and looks
`EllesmereUI.PP` up on each call, so an EllesmereUI that loads after Offhand is
still hooked.

## What Bags.lua does

- On Forever, while `EUI_MainBagFrame` or `EUI_ReagentBagFrame` is open on the
  workspace, Offhand removes only that root's default registration from
  EllesmereUI's shared Escape proxy and closes the native bags it parks; on
  Mainhand the registration comes back once, and the proxy is shown again if
  the root is open.
- The workspace close button handling finds the backpack's header close
  button (the header child anchored `RIGHT` to `RIGHT`).
- The generic inventory toggles are kept open while `EUI_MainBagFrame` is on
  the workspace.
- Persistent root: `EUI_MainBagFrame` is the first root the bag persistence
  engine tries and is found by its stable name, never by a global-table walk.
  On Forever EllesmereUI restores it itself: its saved open state wins, the
  reagent bag's open state is saved with it (`reagentOpen`), no scripts are
  installed on it (it is observed outside its frame tree), and Escape (after
  its own proxy hid it), the Talents tab of Player Spells and reload reopen it
  through EllesmereUI's own show and refresh handlers. The reload reopen waits
  until EllesmereUI has installed its bag layout. A false
  `EllesmereUIDB.bagsVisible` is the player's own close and cancels any
  restore. On Forever it claims the shared bag toggle; when Baganator claims it
  too, the toggle is never called and the root opens through EllesmereUI's
  scale setup instead. The bag diagnostics end with `EUIOpen=<bagsVisible>`.

Core reaches it through `bagProvider.RefreshEscape(services)` at provider
order 70, after the bridges' own `RefreshBags` (where core called the adapter),
`GetCloseButtons(frame)` for the root it lists in `closeButtonRoots`, and
`GetToggleFrame()`. The bag persistence engine calls, each in `pcall`,
`IsRoot`, `Discover`, `hookScripts`, `GetManagedRoot`, `ClaimsSharedToggle`,
`ExplicitlyClosed`, `Show`, `CapturePosition`, `CanRestore`, `Restore`,
`Resume` and `GetRootDiagnostics` (docs/BRIDGES.md, section 4). It registers
on every client before EllesmereUI exists.

## What Windows.lua does

- On Forever, while Offhand is enabled and spanned and outside combat, every
  0.2 s it fits EllesmereUI's settings window and popups (`EllesmereUIFrame`,
  `EUIFirstInstallPopup`, `EUIStyleChoicePopup`, `EUIConfirmPopup`,
  `EUIInfoPopup`, `EUIInputPopup`) inside Mainhand once per presentation when
  they reach space with no display, shrinking only when they are larger than
  Mainhand. A window that still holds the anchor Offhand gave it gets its own
  anchor and scale back when it hides or the span ends; a later EllesmereUI
  placement wins.
- The Unlock Mode toolbar is kept flush with the top of a display that reaches
  the real UIParent top (its hover handler uses that edge), refitted when the
  span geometry settles, and handed back when Unlock Mode closes.
- Unlock Mode "Center on Screen": EllesmereUI's cog menu action centres an
  element horizontally on `UIParent`, the seam of a side-by-side span. While
  Unlock Mode is open the ticker post-hooks each mover's click and its cog
  button's click (movers are found as children of `EllesmereUnlockMode` with
  `_barKey`, `_cogBtn` and `_openCogMenu`; looked for again only when the
  overlay's child count changes). When a click leaves the cog menu open (the
  child anchored `TOPLEFT` to the cog button's `BOTTOMLEFT`), its one item
  labelled `EllesmereUI.L("Center on Screen")` gets an `OnClick` post-hook;
  EllesmereUI rebuilds the items on every open, so each open is looked at.
  After EllesmereUI's own action, while Offhand is enabled and spanned and
  outside combat, an element it left on `UIParent`'s horizontal centre (within
  one pixel) gets one further `EllesmereUI._unlockNudge` of the game
  rectangle's centre minus `UIParent`'s, converted with `PP.ToPixels` and
  `PP.FromPixels`, then `ReanchorToBar`. The nudge keeps EllesmereUI's stored
  and pending position, its readout and its rule for elements linked to
  another element. Vertical position is untouched (the vendor action is
  horizontal only). Nothing happens when the centres are equal (stacked
  displays), when the menu has no such item or more than one, or without the
  nudge function or pixel helpers. The cog step buttons and the arrow keys
  call the same nudge function, which is never wrapped, so steps are never
  changed. Forever only, like the ticker.
- Chat bubbles: while EllesmereUI's profile enables its bubble styling, the
  Offhand bubble replacement yields (`replacementConflict=EllesmereUI`).

- Onboarding: on Forever, while EllesmereUI can export its profile, the span
  step advises a profile backup (`GetSetupNotes("before-span")`).

Core reaches it through `InitializePopupWindows()`, called once where
`PopupBounds` created the ticker (the ticker starts only on Forever when
EllesmereUI exists at that moment, as before), `OwnsFeature("chatBubbles")`,
`GetSetupNotes(context)`, and `Refresh(reason)` plus a geometry callback for
the DataBars fitter (see "DataBars bars"). It reads `Offhand.API.GetOptionsMetrics()`,
`IsForeverClient()` and `GetText(key)`.

## What Layout.lua and Preview.lua do

The one-time HUD layout handoff between Forever Edit Mode and EllesmereUI
profiles, on the Forever client only (whether or not EllesmereUI is loaded;
`IsAvailable()` checks EllesmereUI when it is asked):

- `Preview(direction)` plans each EllesmereUI mover: `fit` keeps the suite's
  HUD inside Mainhand (linked groups, cast bars, tracked buff bar groups and the
  Gamepad minimap obstacles included), `ellesmere` copies Offhand's native
  Mainhand layout into the profile, `blizzard` copies reachable positions back
  as a separate inactive native layout (`Offhand HUD - Blizzard`).
- `OpenImport(rows)` hands a partial profile (only the changed modules and spec
  buckets, overrides and layout excluded) to EllesmereUI's own interactive
  importer; a newly active profile asks for a reload.
- `Preview.lua` handles native import review and the reload prompt.
  [Shared HUD preview](../Shared/HUDPreview.lua) provides the diagrams,
  selection, paging and blocker help. [Shared HUD geometry](../Shared/HUDGeometry.lua)
  resolves native layout anchors and frame bounds.
- `/offhand ellesmere [preview|import|fallback]` opens the preview.

Core reaches it as `Offhand.HUDTransfer` (registered with
`Offhand.API.RegisterHUDTransfer`): the setup wizard's transfer step, the
Options preview button and help text, the onboarding note, the character
review prompt and the manual layout selection text use the provider's
`text` keys (`Bridge.lua` names them; the locale keys keep their names), its
`addon`, `reloadPopup` and `copyDirection`. The bridge reads the layout source
and saves the fallback through `GetHUDTransferSource` and
`SaveHUDTransferFallback`, and uses `GetControls`, `GetText`, `ShowPopup`,
`GetReloadFunction`, `IsNativeGamepadInterface`, `GetViewportMetrics`,
`GetGeometrySignature`, `GetLayoutFailureText`, `IsEnabled`, `IsInputReserved`
and `Print`. The command runs through `Bridges:RunSlashCommand` at the old
slash branch.

## Evidence

Automated tests pass (tests/ellesmere-scale-compatibility.lua,
tests/baganator-persistence.lua, tests/workspace-close-buttons.lua,
tests/popup-bounds.lua, tests/chat-bubble-scale.lua,
tests/forever-bubble-font-ownership.lua, tests/forever-ellesmere-layout.lua,
tests/forever-ellesmere-blockers.lua, tests/forever-ellesmere-expanded.lua,
tests/mainhand-placement.lua, tests/wizard-autoconfig.lua,
tests/character-setup.lua, tests/bridges-contract.lua,
tests/ellesmere-unlock-center.lua, tests/ellesmere-databars-hud.lua,
tests/ellesmere-databars-default.lua). The [Forever editor pass](../../docs/EDITOR-PLACEMENT-LIVE.md)
checked player, target, bar and handle placement in 10.2. Saving a dragged
position remains untested in the live client. The Unlock Mode test models
EllesmereUI 9.4's cog menu and nudge; a later EllesmereUI that renames the
action, changes the menu's anchor or stops exposing `_unlockNudge` falls back
to its own behaviour.
