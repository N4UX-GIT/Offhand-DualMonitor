# Automatic HUD fitting and profile transfer on Forever

Private Beta 51 candidate on codex/forever04-suite-hud, 14 December 2026. Target **Forever 1.60.1.71346** (16001),
DefaultUI++ 0.8.2 and ElvUI 16.04. The evidence is installed source and
offline Lua replays, plus the [QA1 reporter observations](COMPATIBILITY.md#december-14-reporter-feedback-on-suite-hud-1).
The reporter confirmed [QA5 wizard completion](COMPATIBILITY.md#december-14-suite-hud-5).
The [DPP Setup trial](COMPATIBILITY.md#december-14-defaultui-mainhand-trial-1)
is separate from Offhand's reviewed profile import.

## Guide and wizard preview follow-up

After native preset placement is confirmed, prototype a shared preview
for the guide and wizard. DPP shows a scaled picture with a player model
and separately tries the pack on the HUD during hover. For Offhand, use
the same measured Mainhand rectangle, occupied extents and destination
rows that the review will apply. Show a full-size, click-through outline
on Mainhand while the choice is highlighted, with a pinned preview for
keyboard or controller input. Include a compact overview of both displays.
Distinguish unavailable frames and preserve manual overrides. Clear the
overlay on exit, cancel, combat or geometry change. Revalidate before the
existing review and import. Keep profile activation explicit. Evaluate
a true native trial only where a provider can restore the exact prior
state. This is a design note for later work.

## Existing DefaultUI++ layout

With [suite-hud-6](COMPATIBILITY.md#december-14-suite-hud-6), close DPP
Setup and Move Frames with your preferred profile active. Step 5 handles
the character's Blizzard layout. It can still require creation, selection
and a reload for Blizzard-owned frames. It leaves DPP profiles alone.

In keyboard and mouse mode with DPP as the only eligible suite, Step 6
checks the actual supported frames. When at least one fits and the rest
fit or have unavailable bounds, **Finish Setup** keeps DPP unchanged.
The card shows the profile, layout and counts. [Stock DPP Fit](DPP-UPDATES.md)
can include hidden units with verified anchors. Check them again in play.
The wizard rechecks the recommendation on Finish. You can also open
**HUD preview** to inspect the rows. When a move is needed, review **Fit**
first. A custom position already inside Mainhand can differ from Blizzard
and still fit. **Copy from Mainhand** explicitly requests Blizzard anchors
and can override those positions in a new profile. Multiple suites require
a choice. Controller setup keeps its existing direction and exclusions.

The DPP miniature is a stylized template. Compare the live HUD when
hovering and after applying. The check measures containment of supported
frames, so it cannot detect an unwanted gap or overlap inside Mainhand.

## Trying the candidate

Open **HUD preview** in Recovery & Preview or the wizard. If several suites
are available, select one. The direct commands are `/offhand elvui preview`
and `/offhand dpp preview`. Without `preview` they open the guided editor
which saves changes in the current profile. Use a disposable test profile
for live checks. This build needs no Companion change.

In a standalone preview, choose **Copy from Mainhand** to review
the saved layout. If the layout is missing, **Resume HUD setup** opens
the wizard without importing.

Choose Fit, Copy from Mainhand or the Blizzard fallback. Compare the two
diagrams and uncheck any positions to keep. For a suite import, the first
click opens a confirmation with the selected frames, both profile names
and any filtering. **Back** returns to selection without importing.
**Create and activate** asks the suite to create the new profile. Once
Offhand verifies activation and saved positions, Step 6 offers **Finish Setup**.
If Copy has no moves and at least one confirmed match, choose **Continue
setup** or **Close** to return to **Finish Setup** with the current profile.
Hidden or unavailable frames stay listed separately. Close also works after
Fit finds no moves. Escape, cancelled imports and failed checks do not
confirm a new profile. Standalone previews keep the result on screen. Check the result after a
reload. To go back, open
the suite's Profiles page and select the original name shown in the preview.

| Suite | Fit candidates | Copy in both directions |
| --- | --- | --- |
| DefaultUI++ 0.8.2 | Visible player, target and focus. Stock Fit also checks hidden target and focus, pet and both secondary targets. Eight standard bars, stance, pet bar and the adopted minimap. Compact can estimate the default loose XP strip | Units, standard bars and minimap with matching supported Edit Mode anchors |
| ElvUI 16.04 | Visible player, target, focus, pet, target of target, party, raid, cast bar and action bar movers | Player, target, focus and main action bar |

Treat these as coverage limits. Hidden targets may need to be made visible.
Linked ElvUI movers keep their attachment and follow their selected root.
The preview measures registered frames, so some decorative or dynamically
added elements may extend past their bounds. Manually review overlaps.
The active template alone receives DefaultUI++ placements. Changing its
Screen anchor can override automatic preset positioning for that element.
Check linked elements after import. Native gamepad bars and the DefaultUI++
minimap in controller mode are skipped. Use the guided editor for other
frames, custom bars, unreviewed versions and talent-managed profiles.
The candidate checks new profile names and saved positions immediately.
Reload persistence, live geometry, character assignments and taint remain
unverified.

## Transfer directions

| Action | Input | Result after confirmation |
| --- | --- | --- |
| Fit current HUD | Live suite groups and Mainhand bounds | A new suite profile with selected groups fitted to Mainhand. No generated layout required. |
| Copy from Mainhand | Generated Mainhand Edit Mode layout and measured suite targets | A new suite profile with selected corresponding anchors. Keep the suite's styles and bar contents. |
| Save Blizzard fallback | Measured suite positions and the generated native layout | A separate inactive Edit Mode layout containing supported positions. No suite import. |

These operations transfer **positions**. They do not translate a skin,
bindings, abilities or a whole profile between different addons. Both
reviewed suite import paths select the new profile. Show the destination
name, activation, omissions and a route back to the original before applying.

For DefaultUI++ on Forever, **Copy from Mainhand** centers the stock
menu-relative band on the game display. A single default row above the
band shares its center. Two default bars on the same row are centered
together. Manually positioned UIParent anchors retain their horizontal
offsets within Mainhand boundaries. **Fit** also recognizes older raised
Centered copies when both rows match the stock vertical offsets.
See [scope and update checks](DPP-UPDATES.md).

On Forever, saving or reusing a Blizzard fallback since forever-17 can
retain one pair of layout exports in the character's Offhand settings.
If WoW later loses the generated character layout and selects that exact
account fallback, run HUD setup again. Offhand can recover the personal
anchors if the character, display geometry and frame owners still match.
The normal slot and save checks apply. Login alone never triggers this
recovery. Older saves without the backup cannot recover these anchors.
Starting with forever-18, recovery keeps the saved anchors without fitting
them a second time. The [live ElvUI test](BETA51-QA.md#december-15--forever-18-elvui-recovery)
confirmed an exact match through Reload UI and in the logout cache.
On the next login WoW loaded older character data again. You may need
to repeat the recovery if this happens.

## Shared implementation

- [Registry](../Core/Bridges.lua) and [suite selection](../Bridges/Shared/HUDProfiles.lua)
  expose one transfer interface to the wizard, settings and character setup.
  Availability resolves on demand. An explicit choice applies to one preview.
- [Shared geometry](../Bridges/Shared/HUDGeometry.lua) reads scaled frame
  rectangles, resolves Edit Mode system indices and constructs fallback
  anchors. [Shared preview](../Bridges/Shared/HUDPreview.lua) handles
  selection, paging, diagrams, revalidation and fallback saving.
  EllesmereUI retains its own mapping, import review and reload prompt.
- [MainhandEditMode.lua](../Core/MainhandEditMode.lua) supplies geometry
  alone for fit. Copy uses the generated layout and measured bar sizes.
  Reverse transfer uses SaveHUDTransferFallback and excludes secondary
  anchors. The game owns native layout limits.
- Both new bridges gate transfers by vendor version, availability, input,
  combat and editor state. On confirmation the preview rebuilds the plan,
  compares geometry and active profile identity, then stages the vendor
  payload again. A change requires another review. There is no automatic
  import on login, resize or profile change.
- The suite-specific notes below describe the reviewed contracts and
  remaining validation, including paths that have been deferred.

## ElvUI 16.04

[ElvUI adapter](../Bridges/ElvUI/Layout.lua). Vendor paths are relative to `ElvUI/Game/Shared/`.

- `General/Movers.lua` (GetSettingPoints, SetMoverPoints, GetMoverLayout,
  CreateMover, SaveMoverPosition) exposes `E.CreatedMovers[name]` through
  `ElvUI[1]`. Measure the holder's mover and represented parent. The mover
  overlay may be hidden while the parent is visible. Exclude DisabledMovers.
  Resolve `E.db.movers[name]`, then layout-specific or ALL defaults, then
  the holder's original point. Accept comma and ASCII 31 delimiters.
  Reject unresolved relatives before import. ElvUI otherwise falls back
  to the original point, which can silently defeat the preview.
- Store `point,relativeTo,relativePoint,x,y` using the actual relative
  frame rectangle. `General/PixelPerfect.lua` can center a narrower
  ElvUIParent. Compute the target point minus the relative point, convert
  the delta to mover units and round once. For the reported 4000×2560
  span, the Mainhand center is (2720,720) in bottom-left physical pixels.
  It is (+720,−560) from the full canvas center. Neither delta is a
  universal saved offset. Check effective scales and the vendor parent.
- Begin with ElvUF_PlayerMover, ElvUF_TargetMover and ElvAB_1. Check
  `Defaults/Profile.lua` and `Modules/ActionBars/ActionBars.lua` for
  actual layout and bar mappings. Resolve children such as
  ElvUF_FocusCastbarMover relative to ElvUF_Focus as a group. Retain
  dependent offsets. Defer MinimapMover until the effects of Minimap_PostDrag
  in `Modules/Maps/Minimap.lua` have been tested. NudgeMover operates on the
  current interactive selection and saves immediately.
- The Distributor module's `GetProfileData("profile", activeKey)` returns
  a key and a **filtered** table. Compare the source's non-default values
  to that table before offering a copy. `General/Distributor.lua` and
  `General/Core.lua` preserve generated mover keys but omit unknown settings
  and specific keys including gridSize, general.cropIcon and bags.shownBags.
  Show any losses or block the operation when exact preservation is required.
  Edit only selected movers on a detached table. Use
  `SetImportedProfile("profile", unusedKey, data, false)` only after
  confirmation. Keep private, global, filters and forced overwrite out.
  Check readback because activation has no success return.
- For a lossless alternative, investigate native duplication separately.
  The bundled AceDB-3.0 (SetProfile, CopyProfile) resets the destination on
  copy and copies child namespaces too. `General/Initialize.lua` wires both
  change and copy to UpdateAll. This can apply an intermediate profile.
  Check actual dual-spec availability (`General/Core.lua`, EnhanceDatabase)
  and profile mappings on the target client before enabling either route.

## DefaultUI++ 0.8.2

[DefaultUI++ adapter](../Bridges/DefaultUIPlusPlus/Layout.lua). Vendor paths are relative to `DefaultUIPlusPlus/` unless noted.

- `Core/Bridge.lua` exposes OptionsAPI. Check Modules, Elements, Choice,
  Trying, Unsaved and Profiles. Filter for enabled modules. Elements returns
  keys and labels. Screen reports the full physical canvas. Neither returns
  resolved element bounds. Internal `Layout/Layout.lua` has Placement,
  Elements and AnchorElement. Export includes moved placements and leaves
  untouched template positions implicit.
- Start with unit.player and unit.target. `Core/Units.lua` generates named
  roots such as DefaultUIPlusPlusUnitPlayer. Read bounds without moving
  protected frames. Stock Fit cross-checks hidden units against the
  zone anchor from Layout/Layout.lua and Layout/Zones.lua. The sibling ActionBars module's `Pure/Bars.lua`
  maps bar IDs to bar.* keys and button names. Its `Module.lua` also uses
  unnamed containers. The Minimap module's `Dress.lua` uses an unnamed
  holder. The adapter follows the named first button to its header and,
  for the main bar, the band. It measures the visible band regions to
  include end caps. Compat/Minimap.lua Adopt and factoryBox identify a
  one-unit seat between the minimap and its layout parent. The bridge checks
  both center anchors and parentage. Do not infer names from arbitrary
  frames. For wider coverage request a read-only snapshot of the template,
  element keys, resolved bounds, occupied margins, links, visibility,
  movement restrictions, placements and zones. A vendor method to clone
  with placement overrides would also avoid adapting the text codec.
- `ExportProfile({modules={}, positions=true, size=false})` **still exports
  reduced style**. Decode only the suite's own fresh export. Preserve
  schema marks and addonVersion. Construct a placement-only payload,
  omitting style, modules and interface size. `Pure/ProfileText.lua` and
  `Compat/Encoding.lua` define DUI1, CBOR, Deflate and Base64. Enforce the
  vendor limits including 32,768 text characters, 131,072 decoded bytes,
  depth 10, 4,096 entries and offsets within ±10,000. Confirm codec
  availability and round-trip fidelity on the target build.
- `Pure/Schema.lua` and `Layout/Layout.lua` store Classic under `layout`.
  Centered, bottom, side, focused and compact use `layouts[name]`. Tank,
  healer and damage use role_tank, role_healer and role_damage. Resolve
  the active preset first. Import replaces every supplied top-level layout
  table. Preserve every unchanged element and sibling template in that
  table. Check exact key sets and compare all unselected values separately.
  A preview count cannot detect an omitted sibling.
- Use the five fields zone, point, relPoint, x and y. For a verified
  free-standing root, Screen with BOTTOMLEFT on both sides can represent
  its target lower left. `Layout/Zones.lua` anchors Screen to UIParent.
  The placer snaps offsets and divides by the element scale. Do not
  divide twice. Preserve CenterColumn and Band relationships where known.
- Require CheckImport to report only the planned changed positions, zero
  failures and skips, no missing or changed modules and no interface size.
  Use FreeProfileName and ImportProfile. `Core/Transfer.lua` copies the
  active profile, migrates and validates the payload, removes the style
  size field and calls Schema.AdoptPresets even when style is omitted.
  Check preset markers and content after reload. `Core/DB.lua` CreateProfile
  calls `use`, which can assign the active talent group's profile. Block
  talent-managed transfers until explicit assignment and restoration via
  UseProfile have been tested.

## Reproduction and acceptance

Run from the checkout with Lua 5.1 on PATH and the reviewed suites installed.

```powershell
python scripts/test-hud-profile-providers.py "C:/Games/World of Warcraft/_forever_/Interface/AddOns"
```

Add `--offhand <Offhand-folder>` to run the same fixture against an
installed or extracted build. The fixture and test helper still come from
this checkout. Use only a trusted Offhand build as the runner executes its Lua.

The [runner](../scripts/test-hud-profile-providers.py) pins six files by
SHA-256. The [fixture](../tests/support/hud-profile-replay.lua) uses synthetic
tables, a stand-in codec, no migration list, simulated database operations
and point recording. It reads no player data. Both replays passed. They
reproduce DefaultUI++ sibling loss despite a clean position count, preset
marker changes, invalid offset rejection, ElvUI filtering, mover precedence
and invalid relative fallback. The ElvUI replay uses Offhand's ownership
checks, profile review and fallback writer. It covers a DPP ownership
mismatch, a profile name collision during review, a second Copy after
readback and an account layout quota. Blizzard storage is simulated.
See the [Forever QA record](BETA51-QA.md) for separate in-game results.

For DaylightUI, add `--daylight-addons <extracted-folder>` to the command.
Use the folder containing both `DaylightUI` and `DaylightUI_ActionBars`
from the [2.8.6 Forever archive](https://github.com/dayightt/DaylightUI/releases/tag/v2.8.6).
The runner checks four more SHA-256 hashes before loading the profile and
Edit Mode modules, the bundled layout and the Extra Abilities layout code.
The [DaylightUI replay](../tests/support/daylight-profile-replay.lua) simulates
Blizzard's layout decoder, database, talent slots and reloads. It tests
Keep current, copy, activation, repeat Apply, reuse and capacity on four
screen arrangements. Live placement and persistence require a client pass.

Before promotion, test previews with each suite alone, overlapping
providers, disabled modules, scaled parents, opposite portrait sides and
stacked spans. Compare selected and skipped rows against the physical
screen. Test cancellation and stale confirmation, then use disposable
profiles to check activation, reload, talent changes, fallback layout,
restoration, combat transitions, controller navigation and taint logs.
Retest all three existing EllesmereUI directions and the guided editors.
