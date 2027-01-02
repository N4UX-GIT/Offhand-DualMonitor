# Bridge modules and contract

This document describes the contract between Offhand's core and bridge
integrations (both built-in bridges shipped inside `Offhand/Bridges/` and
optional third-party external bridge addons). The registry and public services
live in [Core/Bridges.lua](../Core/Bridges.lua); when this document and that
file disagree, `Core/Bridges.lua` is authoritative.

Bridge architecture originally contributed by **Kintrok (`@DCtheGeek`)** in
PR #136 and adapted for single-folder packaging inside `Offhand/`.

For the Forever candidate, see [HUD fitting and profile transfer](HUD-PROFILE-TRANSFER.md).
The guided editors operate on the current profile. The transfer preview
creates a separate suite profile or an inactive native layout.

## 1. What a bridge is

A bridge adapts one third-party addon to Offhand. It holds everything Offhand
needs to know about that addon: frame names, hooks into its internals, its
saved settings, and its own map, bag, or layout handling.

No file under `Core/`, `UI/` or `Modules/` (nor `Bindings.xml`) names a
third-party addon: every addon specific lives in `Bridges/<Addon>/`. The core
calls registered bridges at fixed points inside `pcall`, reads the facts they
declare (section 3.1), and offers a small `Offhand.API` service surface. The
final purity scan in `tests/bridges-contract.lua` enforces this, with its
justified exceptions listed in the test (`Locales/*.lua` keep player-facing
text and key names).

## 2. Built-in layout and packaging

Built-in bridges ship inside the single base `Offhand/` addon folder (no
sibling addon folder, no separate TOC, no required `## Dependencies:`, and no
extra `SavedVariables` file):

```
Bridges/<Name>/*.lua
Bridges/<Name>/README.md   (repo docs only; packaging copies only *.lua)
```

Built-in bridge `.lua` files are listed at the end of all six `Offhand*.toc`
manifests (preserving identical load lists across flavors, with the shared
helper of section 6 first and the DaylightUI block last) and check at file
load whether their target addon is present. When the target addon is not
installed or enabled, the bridge exits immediately with zero frames, hooks,
slash commands, or runtime overhead. `Offhand_Forever.toc` may list the target
under `## OptionalDeps:` (never `## Dependencies:`) purely to guarantee load
order when installed.

External third-party addons can still register against the exact same
`Offhand.API.RegisterBridge(id, bridge)` contract (version `1`).

## 3. Registration

Follow the [resilience standard](ADDON-RESILIENCE.md) for every integration.
Use `RegisterAddonData` for facts alone. Use `Shared.Start` for built-in
default anchors and the registry below for other providers. Keep all new
folders in the [checked bridge inventory](BRIDGE-AUDIT.md).

```lua
local Offhand = _G.Offhand
local API = Offhand and Offhand.API
if not (API and API.BRIDGE_CONTRACT == 1 and API.RegisterBridge) then return end

local bridge = { contract = API.BRIDGE_CONTRACT }
function bridge:Refresh(reason) --[[ ... ]] end

local ok, problem = API.RegisterBridge("MyAddon", bridge)
```

`Offhand.API.RegisterBridge(id, bridge)` returns `true`, or `false` and one of:
`"id"`, `"bridge"`, `"contract"`, `"duplicate"`, or `"pattern"`.

If `bridge.catalog` is a table, registering the bridge attaches it under
`Offhand.AddonWindowCatalog[id]` automatically. If `bridge.data` is a table it
is merged as addon data for `id` (section 3.1). If `bridge.mapProvider` is a
table with a non-empty `owner`, it becomes that world map owner's provider for
`Bridges:CallMap` (the first bridge to claim an owner keeps it). If
`bridge.bagProvider` is a table it joins the bag providers (section 4), sorted
by its `order` (unordered last) then registration.

### 3.1 Addon data

`Offhand.API.RegisterAddonData(addon, data)` merges plain facts once into
lookup tables in `Core/Bridges.lua`. It creates no bridge (nothing in
`Bridges:List()`), so it may run unconditionally on every client. It returns
`true`, or `false` with `"id"`, `"data"`, or `"pattern"`. The registry checks
window and frame-rule patterns before publishing any part of the registration.
Runtime pattern errors are recorded under `Offhand.Bridges.errors[addon]`.
A data table merges once. Detector `active` and matcher `verify` callbacks run
under `pcall` after their declarative checks pass. Each must return literal
`true` to match.

A *detector* is a table whose given fields must all pass: `loaded="Folder"`
(IsAddOnLoaded, called directly), `global="Name"` (`_G[Name] ~= nil`), `present="Name"` (either),
`anyOf={detector, ...}`, `forever=true` (Forever client), `active=function()`.
No detector means present.

A *frame matcher* selects a frame by any one of `names={...}`, `patterns={...}`
(on the name), `identity={"Global", ...}` (`frame == _G[Global]`),
`widget={global, key}` (`rawget(_G[global], key) == frame`),
`index={global, key}` (`_G[name] == frame` and `_G[global][name][key] == name`),
`field="key"` (`frame[key] ~= nil`), `fieldTrue="key"` (`frame[key] == true`),
then requires every qualifier: `when=detector`, `parent="GlobalFrame"`,
`verify=function(frame, name)`. A plain string is a name. Name-only matchers
compile into one set.

| Key | Shape | Read by |
| --- | --- | --- |
| `ownership` | Array of `{ role, name, order, detect, ... }`, sorted by `(order, registration)`, unordered last | `Bridges:HasRole(role, accept)`, `Bridges:GetRoleOwners(role, accept)` (names, entries; `accept(entry)`, when given, is the caller's own test of a present entry's facts, called directly), `Bridges:FirstRoleOwner(role)` (name, entry), `Bridges:GetRoleEntries(role)` (every entry, present or not), `Bridges:GetRoleEntry(role, name)` (the first entry of that name, present or not) |
| `frameRules` | `{ [rule] = { matcher, ... } }` | `Bridges:MatchFrame(rule, frame, name)`, `Bridges:MatchName(rule, name)`, `Bridges:GetRuleNames(rule)` (literal names, qualifiers not evaluated), `Bridges:GetRuleWidget(rule)` (the frame the first resolving `widget` matcher holds and that holder's global name, qualifiers not evaluated) |
| `moverFields` | `{ movable = { "field" }, moving = { "field" } }` | `Bridges.IsExternallyMovable(frame)` (a field `== true`), `Bridges.IsExternallyMoving(frame)` (a field set) |
| `catalogs` | `{ [addonFolder] = catalog }` | Merged into `Offhand.AddonWindowCatalog[addonFolder]` (the core file holds only the empty table) |
| `windows.inventory` | `{ [addonFolder] = { "NamedWindow", ... } }` | Lists known public windows under their owning folder in Find Addon Windows, including before their creation. A declaration requires no frame lookup, creates no placement rule, and keeps automatic discovery from repositioning these roots. |
| `windows` | `{ sourceless = { name }, names = { name }, patterns = { pattern }, owners = { addonFolder }, headerDrag = true, openers = { slash = { key }, globals = { key }, methods = { { get = function, key } }, links = { { link, when = detector } } } }` | The addon window Escape adapter (`Core/CanvasAddonEscape.lua`) through `Bridges:IdentifyWindow(frame, name, readSource)`: a `sourceless` name calls that bridge's `IdentifyWindow(frame, name, nil)` before the source is read; a listed name, or a matching pattern (patterns in registration order until one answers), calls it with the source and only when `readSource(frame)` returns one. The first addon listing a name or owner keeps it, and no other bridge is called. `Bridges:GetWindowCloseButtons(frame, owner, name)` and `Bridges:WindowUsesHeaderDrag(owner)` (the root's `header` drags are observed too) ask the bridge listing `owner`. `Bridges:ObserveWindowOpeners(kind, observe)` hooks openers by kind (`slash`, `globals`, then after Offhand's own options, `methods`, whose `get` runs in `pcall`) in registration order; `Bridges:HasWindowOpenerLinks()` (a link's detector passes) installs one `SetItemRef` observer, and `Bridges:IsWindowOpenerLink(link)` tells its links apart |
| `parkedReason` | A string | The reason `Bridges:IsParkedNativePanel(frame)` returns second (and the Gamepad panel status shows) for a panel parked by that addon's bridge or `parkedNativePanel` matchers; `bridge-parked` without one |
| `settings` | `{ [key] = { store = "profile" or "character", legacyKey, default, resetOnCharacterChange } }` | `Offhand.API.Get/SetBridgeSetting`, `Get/SetBridgeCharacterSetting`, `Bridges:GetSettingDefaults()`, `Bridges:GetCharacterResetKeys()`, `Bridges:GetSettingKey(key)` (the stored profile key of the first addon declaring `key`, for a record core reads by its declared name) |
| `guidance` | Array of `{ id, order, addon, when = { [ownersList] = name }, key, fallback, args = 2, suffixWhen = detector, suffixKey, suffixFallback }`, sorted like ownership | `Bridges:GetGuidanceEntries()` (entries, and per entry whether `suffixWhen` passes); `CanvasCompatibility.GetExternalControlGuidance` shows an entry when a `when` name is in that list of `GetActiveExternalOwners()`, as `L[key] or fallback`, formatted with `addon` twice when `args = 2`, plus `" " .. (L[suffixKey] or suffixFallback)` |
| `diagnostics` | Array of `{ slot, order, label, present = "Folder" }`, `{ slot, order, label, value = function() }` or `{ slot, order, label, detect = detector, text, absent }`, sorted like ownership | `Bridges:GetDiagnosticSegments(slot)` (entries, and per entry whether its `detect` passes); slot `minimap`: `label:yes/no` (present) or `label:value` in the minimap visibility report; slot `chat`: present labels joined as `ChatProviders=`; slot `panelPlacement` (entries also carry `frame = "GlobalName"`): ` | label=value` appended to that root's panel placement diagnostics line (`unavailable` when the value fails or is not a string); slot `compat.tail` (value entries): ` | label=value` at the very end of the compatibility diagnostics, after the bridges' `GetDiagnostics` segment (`unavailable` likewise); slots `compact` (after `WorldMapOwner=` in the compact compatibility line), `compat.head` (before `WorldMapOwner=` in the full line) and `compat.map` (right after it): ` | label=text`, where a `detect` segment shows `text` (default `loaded`) while it passes, else `absent` (skipped without one), and a `value` function gets the last external map coordinate font refresh count |

Roles and rules core reads:

| Role or rule | Read by |
| --- | --- |
| `hud.controller` | Every controller site: an owner present means an external controller addon owns the protected controller HUD, so Offhand's native Gamepad placement, controller Edit Mode layouts, learned windows, addon window Escape handling and toggle keep-open stand aside; `Offhand.API.IsControllerOwned()` |
| `hud.actionBars`, `hud.statusBars` | `HUDCompatibility.HasCustomActionBarAddon`, `HasCustomStatusBarAddon`, and the Edit Mode ActionBar and StatusTrackingBar systems |
| `hud.minimap`, `hud.chat` | `HUDCompatibility.HasCustomMinimapAddon`, `HasCustomChatAddon`, and their Edit Mode systems |
| `hud.partyFrames` | `HUDCompatibility.HasCustomPartyFrames` (party and raid frames); the first owner's `noticeKey` is the missing-layout notice |
| `hud.unitFrames`, `hud.groupFrames`, `hud.cooldownViewer`, `hud.objectiveTracker` | `HUDCompatibility.IsExternallyOwnedEditModeSystem`: unit frame systems, party and raid systems (with `hud.partyFrames`), CooldownViewer, ObjectiveTracker |
| `hud.layoutSignature` | The saved HUD layout ownership signature: present owner names joined with `:` in role order (the stored strings depend on it), then `native-status` when an owner with `statusOwner = true` is present but status bars are not externally owned; a new owner matching a `suitePattern` counts as that suite gaining ownership |
| `hud.editModeBlocker` | Edit Mode HUD recovery (`Core/Recovery.lua`) skips its rebuild |
| `report.actionBars`, `report.unitFrames`, `report.chat`, `report.movers` | Owner lists of `CanvasCompatibility.GetActiveExternalOwners()`, in role order, each name once |
| `report.minimap` | The compatibility report's minimap owner (first present owner) |
| `map.owner` | `CanvasCompatibility.GetWorldMapExternalOwner()`: the first present owner owns World Map geometry (the owner names are observable in diagnostics and conflict ids). Its entry's facts: `positionsMap = true` (the owner positions the map: `IsExternallyPositionedWorldMap`), `escapeProtection = true` or `"forever"` (Offhand keeps Escape protection for the map, on every client or on Forever only), `bootstrapsAnchor = true` (Offhand bootstraps only an anchorless shown map), `gamepadNative = true` (under the Gamepad UI a map whose `Maximize` is still Blizzard's is Offhand's), `label` (the report's display name) |
| `map.fade` | `CanvasCompatibility.GetWorldMapFadeAddon()`: the first present owner handles the map's movement fade (Options description from its `helpKey`, zone refocus). Entries with `read` join the Forever workspace map fade override in role order: `read(map)` returns the addon's settings table and, while the addon holds `mapFade` itself, a holder; `key` is the preference set to `opaque` while the map is on the workspace and restored after; `refresh(holder)` re-enables the addon's fader after a release |
| `map.layoutGuard`, `map.blocksCombatAnchorRepair` | The Forever map observer installs the first present owner's position guard (`InstallPositionGuard`, then `UpdateLayout`); a present owner keeps the compact map's combat anchor repair away |
| `map.cameraOwner` | An addon that drives the map camera itself: the Forever map follow runs (through the owner's `UpdateFollow`) and zone changes do not refocus the map |
| `map.integration` | The map integrations diagnostics: every entry in role order, reported while loaded, with the version from the `versionNamespace` table first; then the bridges' `mapAddons` |
| `map.blocksPanelManagement`, `map.blocksSlotRepair` | `CanvasCompatibility.HasPanelManagementOwner()` (native panel origin, cold combat panel loads, combat clamps and anchor repair stand aside) and `HasPanelSlotRepairOwner()` (default native slot repair stands aside) |
| `map.configurationOwner` | `CanvasCompatibility.HasWorldMapConfigurationOwner()`: Offhand's World Map configuration and TBC cursor conversion stand aside |
| `map.coordinateFonts` | Optional independent coordinate-label provider after a live span. The configuration owner retains the first opportunity to refresh the fonts. |
| `panels.externalOwner` | `CanvasCompatibility.ShouldYieldFrameToExternalOwner(frameOrName)`: the first present owner's `frames` (an array of names) keep their own movement, drag, persistence and recovery; `Canvas:RelinquishExternalOwnerFrames()` hands them back |
| rule `diagnosticFrame` | Extra roots in the panel placement diagnostics, after core's own |
| rule `parkedNativePanel` | `Bridges:IsParkedNativePanel(frame)` after the bridges' own `IsParkedNativePanel` callbacks (tested without a name): a native panel the addon parks under its own holder, which core's placement, auto-open, HUD ownership and Gamepad passes leave alone |
| rule `workspaceChrome` | `WorkspaceChrome`: addon windows whose close buttons are hidden while on the workspace, beside core's own names |
| `tooltip.owner` | `PopupBounds`: the first present owner positions tooltips itself, so Offhand's tooltip fitting yields and the diagnostics name it |
| rule `preservePopup` | `HUDCompatibility.ShouldPreservePopupPosition`: automatic popup recovery leaves a matched frame where its addon put it, before the user-placed test |
| rule `externalHUD` | `HUDCompatibility.IsExternallyOwnedHUDFrame`: a matched frame is vendor HUD the generic popup and workspace passes leave alone |
| rule `menuFrame` | Menus centred on Mainhand like the Blizzard menus, after the Blizzard names |
| rule `yieldNativeContainer` | `CanvasCompatibility.ShouldYieldNativeContainer`: for a native container name (`ContainerFrameCombinedBags`, `ContainerFrame<n>`), a match yields its drag, persistence, layout and recovery |
| rule `recoverableGuide` | `HUDCompatibility.GetPreservedAnonymousRoot()` (`GetRuleWidget`): an anonymous addon root that missing-window recovery may bring back, reported under its widget's name |
| rule `vendorGameplay` | `CanvasAddonEscape:IsVendorGameplayFrame(frame, name)`: a frame its addon positions and shows itself; Offhand never saves, gathers or repairs its placement. Its matchers are listed under `preservePopup` as well |
| rule `unsavedPosition` | `Config`: no Forever position record for these names, and their records are scrubbed from every profile (`GetRuleNames`) |
| rule `minimapDiagnosticFrame` | The minimap visibility report: these names follow `MinimapCluster` and `Minimap`, present or not (`GetRuleNames`) |
| `moverFields` | Panel anchor repair, workspace repair and the Forever Game Menu placement: a movable frame's TOPLEFT/UIParent/BOTTOMLEFT write is repaired before render; a moving frame is never repaired |
| `hud.bags` | `HUDCompatibility.HasCustomBagAddon`: a present owner replaces the bags (before a bridge's live `GetBagFrames` and the native-root fallback); an entry with `yieldsToNativeGamepad = true` stands aside on Forever under the native Gamepad interface |
| `report.bags` | `CanvasCompatibility.GetActiveBagOwners()`: present owners in role order (the same Gamepad stand-down), then a bridge's live bag id; the order is part of the `bags-conflict:a+b` id |
| `bags.selfRestoring` | The reload bag reopen stands aside for an addon that restores its own bag roots |
| rules `bagNamespace.openScan`, `bagNamespace.logoutScan`, `bagNamespace.recoveryAnchor` | Replacement bag name patterns of the reload reopen scan, the logout open-state capture and the single-screen recovery bag anchor (three lists that differ on purpose) |
| rule `bagRestorable` | `CanvasBackpackState.IsRestorableRootName`: replacement bag roots that may reopen bags on reload, after the native roots |
| rule `customBagRoot` | Workspace window lock: a replacement bag root of type `bags` whose open state goes to the custom bag workspace record |
| rule `selfManagedBag` | `CanvasCompatibility.IsForeverSelfManagedBag`: on Forever these bag roots own their visibility, layout and Escape proxy, so the generic panel passes leave them alone |
| setting `customBagWorkspacePanels` | The custom bag workspace record (the open replacement bag root's position), read by `Core/BagPersistence.lua`, `Core/CanvasPanelPlacement.lua`, `Core/WorkspaceBehavior.lua` and `Core/WorkspaceChrome.lua` through `Bridges:GetSettingKey`; without that setting there is no record |

Settings live under the same key as before (`legacyKey`, else `key`) in
Offhand's profile settings or `OffhandCharDB`, so nothing migrates. A read of an
unset key gives `default`; an undeclared key, or one of the other store, reads
`nil` and does not write. A character write never creates `OffhandCharDB`.
Profile defaults (`Bridges:GetSettingDefaults()`) join Offhand's own defaults
when the configuration is initialized, so a fresh profile stores them as before.

## 4. Callbacks the core makes

Every callback is optional and runs inside `pcall`:

| Method / Field | When called | Return value |
| --- | --- | --- |
| `Refresh(reason)` | `"layout"` (`Canvas:UpdateLayout`), `"map"` (`Canvas:ConfigureWorldMap`), `"persistence"` (`Canvas:UpdatePersistenceBehavior`), `"tick"` (Forever 0.5s ticker; can run in combat) | Ignored |
| `PrepareTransition()` | Once per reload or logout teardown, before the workspace capture and whether or not it runs | Ignored |
| `BeginSession()` | Every `PLAYER_ENTERING_WORLD` (login, reload, zone change), before any workspace restore | Ignored |
| `RefreshScale()` | Every full layout pass, right after Offhand applies its global UI scale and before the viewport updates | Ignored |
| `VisitResizeFonts(button, font)` | Forever on world entry and display settlement outside combat. Pass owned buttons and their configured key, macro and count sizes to `button`. Pass directly styled font objects, file and configured height to `font`. | Ignored |
| `DisplaySettled(fontRatio)` | After the current display transition. The optional ratio describes matching drift in both reference fonts. | Ignored |
| `InitializePopupWindows()` | Once, when the popup bounds handling initializes (a bridge may start observing its addon's presentation windows) | Ignored |
| `GetSetupNotes(context)` | `Bridges:GetSetupNotes(context)` for an onboarding moment: `"before-span"` (the span step's instructions) | Non-empty string, or `nil`; the answers are joined by a blank line in registration order |
| `OwnsFeature(feature)` | `Bridges:OwnsFeature(feature)`: `"chatBubbles"` in the chat bubble replacement decision, not per frame | Literal `true` when the addon handles the feature itself; `OwnsFeature` returns the first such bridge id (the chat bubble diagnostics' `replacementConflict`), else `nil` |
| `RefreshBags(services)` | Forever bag Escape pass (at bag provider order 60) with `{ UpdateEscapeRegistration, IsEscapeRegistered, CanSuppressVendorClose, IsGameMenuBagClose, IsSettingsBagClose, IsPaused, TrackEnabled, IsSpanned, InputReserved, CanOpenBagsFromAddon, IsFrameOnWorkspace, CloseParkedNativeBags, KeepsIndependentPanels }` | Ignored |
| `GetDiagnostics()` | Compatibility diagnostics report | Non-empty string or `nil` |
| `GetDebugDiagnostics()` | `/offhand diag debug` only, printed as `<label> diagnostics: <text>.` | `label, text` (both non-empty strings; `text` may be an array of strings, one line each) or nothing |
| `GetOwnershipConflicts(context)` | `CanvasCompatibility.GetOwnershipConflicts()`, with `{ mapOwner, mapLabel, positionsMap, bagOwners, SyncsWorldMapMover() }` (`SyncsWorldMapMover` asks the map owner's provider, Forever only) | Array of conflict tables (`id`, `kind`, and the fields `FormatConflictMessage` reads), each with an `order`; core sorts them with its own: the map owner's contract notice at 10 and the multiple bag addon conflict at 30 |
| `GetMoverDiagnostics(context)` | The full compatibility diagnostics line, after the map owner's part, with `{ mapOwner, positionsMap, SyncsWorldMapMover() }` (on every client) | Non-empty string, appended as ` | text` |
| `RefreshAddonOptions(getMetrics)` | Forever: every popup layout pass and after combat; `getMetrics()` returns the options metrics (nil while Offhand is off or not spanned), read at most once per pass | Ignored |
| `ShouldPreserveSingleScreenPosition(frame, metrics)` | Single-screen recovery for saved workspace panels | Literal `true` to preserve vendor placement |
| `GetBagFrames()` | Workspace bag toggle check | Table of bag frames |
| `IsEditModeActive()` | Before learned-window selection or refresh | Literal `true` to pause Offhand selection |
| `IdentifyLearnPlacement(frame, name, file)` | Learned-window opt-in check for cataloged bridge frames | Role string matching `bridge.catalog[role].learnPlacementFile` |
| `IdentifyWindow(frame, name, source)` | Addon window Escape and learned-placement checks, only for a name or pattern in the bridge's `data.windows` (section 3.1); `source` is the lower-case source location with `/` separators, or `nil` for a `sourceless` name | `owner, role` (an addon folder in `Offhand.AddonWindowCatalog` and its role), or `nil` |
| `GetWindowCloseButtons(frame, owner, name)` | Workspace close buttons of a root identified for an owner the bridge lists | Array of buttons |
| `RetireStalePlacements(services)` | Each addon window Escape refresh while it is active, before openers are observed, with `{ HasPlacement(name), IsVendorGameplayFrame(frame, name), ForgetPosition(name), ForgetOpen(name) }` over the active profile; open panels are saved once afterwards if one was forgotten | Ignored |
| `IsExternallyOwnedFrame(frame, name)` | `HUDCompatibility.IsExternallyOwnedHUDFrame`, so generic popup rescue and panel movement skip a vendor HUD root the bridge places itself | Literal `true` to keep core away from the frame |
| `IsParkedNativePanel(frame)` | `Offhand.IsBridgeParkedPanel(frame)`: panel placement, auto-open, HUD ownership and Gamepad destination passes, before the `parkedNativePanel` rule | Literal `true` while the addon parks that native panel under its own holder (the bridge's `data.parkedReason` is reported) |
| `RefreshTransientFrames(phase)` | With the Mainhand transient passes: `"hook"` (discovery) and `"position"` (placement, ahead of core's own popups and alerts) | Ignored |
| `GetSettingsContributions(slot)` | `Bridges:GetSettingsContributions(slot)` for an Options slot (`map`, `alerts`, `recovery`, `help:EDIT_MODE`, `mapScaleTitle`, `mapDescription`) | Array of `{ id, kind, text, tooltip, get, set, onClick, shown, width, height, order }`; entries without an id are dropped, the rest sorted by `order` then bridge order. Slot `mapScaleTitle` renders `kind = "suffix"` entries (`text` after the Map Scale title, `help` as its tip), `mapDescription` `kind = "prefix"` entries (`text` and a space ahead of the map description) and `kind = "fallback"` entries (off Forever, the first whose `addon` is loaded and enabled replaces the default description with `text`) and `map` `kind = "button"` entries (24 high, below the description, each `height` (default 30) under the previous, `tooltip` titled `text`, `onClick()`) and `kind = "check"` entries (with `get` and `set`; checkboxes below the buttons while `shown()`, when given, is true, titled `text` with tooltip `tooltip`, each row `max(28, wrapped text at 530 + 10)` high), each only while `addon` is loaded and enabled for the character and the World Map owner is `owner`. Slot `alerts` renders `kind = "check"` entries (with `get` and `set`) as checkboxes below the redirect option, titled `text` with tooltip `tooltip`, each row `max(height, wrapped text at width + 14)` high (defaults 32 and 600). `addon = "Folder"` shows an entry only while that addon is loaded and enabled for the character, and that addon's `ADDON_LOADED` refreshes the card; `help` is added to the card's help while the entry is shown |
| `mapProvider` | `Bridges:CallMap(owner, method, ...)`: one `pcall` into the provider of the owner the caller resolved. Methods core calls: `UpdateFollow(map, state)` (every 0.5 s while a `map.cameraOwner` is present and the map shown; `true` once handled, else core clears `state.u`), `GetScaleRange()` (`max, step` of the map scale setting), `ReadScaleOption()` (Forever: `option, settings, value, key`; Map Scale calls `option.set({key}, value)`), `HandlesExpandedMap()`, `CanRecover()`, `Recover(workspace)` (`moved, reason`), `ReportRecoveryFailure(reason)`, `ObserveUserDrag(map)`, `HandlesFullscreen()` (standard UI), `GetContractConflict()` (Forever: a conflict table), `FormatConflict(conflict)`, `SyncsWorldMapMover()`, `GetOwnerDiagnostics()` (Forever: appended as ` | text` after the bag part of the compatibility line), `RefreshCoordinateFonts(map)` (after a live span and outside combat, the `map.configurationOwner` returns the number of refreshed labels, including zero. When it provides no count, the distinct `map.coordinateFonts` provider may handle the refresh), `InstallPositionGuard(map, state, services)` and `UpdateLayout(map, state, shown, maximized, services)` (owner of `map.layoutGuard`; the map state fields `layoutGuard`, `layoutOpened`, `layoutPending` and `layoutPlacement` are shared with the observer, and services are `NativeGamepadOwnsMap`, `ShouldYieldWorldMap`, `IsDragging`, `GetWorkspaceMetrics`, `GetSavedMapPositions`, `IsPosition`, `ForFrame`, `FitWindow`, `GetPanelPhysicalPlacement`, `ResolveWorkspacePosition`, `ClampWorkspacePoint`) | The method's own results; nothing when absent or failing |
| `bagProvider` | Functions called without `self`. `RefreshEscape(services)`: the Forever bag Escape pass, one `pcall` per provider in provider order, with the bridges' own `RefreshBags` at order 60 (`Bridges:RefreshBags`). `CancelEscape()`, `PreserveThroughEscape(services)` (Offhand's `ToggleGameMenu` post-hook) and `PreserveThroughPanelShow(panel, services)` (its `ShowUIPanel` post-hook): `Bridges:NotifyBagProviders(method, ...)`, each in `pcall`. `toggleActions` (binding action names) and `GetToggleFrame(action)` (that action's window; with `nil`, the provider's inventory window for the generic inventory toggles, by provider order around the bridges' `GetBagFrames` at order 60): the workspace toggle keys, inside their own `pcall` (`Bridges:GetBagToggleActions()`, `Bridges:GetBagToggleFrame(action)`, `Bridges:GetBagProviders()`). `closeButtonRoots` (names) and `GetCloseButtons(frame, name)`: `Bridges:GetBagCloseButtons(frame, name)` for the workspace close button handling. Persistent workspace bag roots (the engine in `Core/BagPersistence.lua`, each call one `pcall` through `Bridges:CallBagProvider(entry, method, ...)`, which returns `true` and the first result, or `false`; "first" means the first provider in provider order whose answer is true): `IsRoot(name, frame)` (the provider owning a root, also its pruning and `BagPersistence.IsSelfAnchoredRoot(frame, name)` for `selfAnchored = true`, which `Core/CanvasPersistence.lua` uses to leave the root's native Escape registration and title-drag anchor alone), `IsRootName(name)` (the provider's root family by name alone: stale records under a child name are pruned, a visible root without a rectangle keeps its saved open state, and a saved root of it is not restored through Escape while the shared toggle is contested), `Discover(register, deep, services)` (`register(name, frame)` returns whether it registered; `deep` only in the lifecycle pass after login and after the provider's own `loadAddon` load when it sets `deepDiscovery = true`; every other pass, the ticker's included, must be constant-time), `InstallCallbacks(services)` (at `PLAYER_LOGIN` and on its `loadAddon`'s `ADDON_LOADED`; the result is kept in `BagPersistence.callbacksInstalled[id]`), `hookScripts` (absent or `true`: the root's `OnShow`/`OnHide` are hooked; `false`: never, for a root in a protected focus path; a function `(name, frame)`: only on a literal `true`), `dragStopCapture` (`true`: on Forever its `OnDragStop` also triggers a capture), `IsDirectEscapeRoot(name, frame)` with `escapeOrder` and `escapeSource` (a root that keeps its own native Escape registration; tried in `escapeOrder`, it can leave that registration while open on the workspace, and the Escape observer labels the pending restore with `escapeSource`), `CloseParkedBags(services)` (after a capture pass in which its root left the registration, in `escapeOrder`), `panelTransitions` (`"all"` or `"options"`: the panel transitions its saved root is reopened through), `ClaimsSharedToggle()` (its addon replaced `ToggleAllBags`; with two claimants the toggle is never called and the reopen needs the exact saved root), `Show(name, frame, services)` (reopens the saved root itself: `true`/`false` when handled, `nil` to fall through to `ToggleAllBags`), `GetManagedRoot()` (the root name the provider restores itself through its own paths, or `nil`: its saved open state wins, it gets no workspace position record, Escape after `CloseSpecialWindows`, the Talents tab and reload go through `CanRestore(frame, services)`, `Restore(frame, position, services)` and `Resume(name, frame, services)` (`"wait"` retries), and `CapturePosition(position, frame, services)` adds to its open snapshot), `ExplicitlyClosed(name)` (the player closed the saved root; its open snapshot is forgotten), `GetRootDiagnostics()` (appended as ` | text` to the bag diagnostics) and `GetPanelDiagnostics(services)` (Forever, `/offhand diag panels` and `debug`: printed as `<bridge id> diagnostics: <text>.` through `BagPersistence:GetPanelDiagnostics()`). Flags read through the root family (`IsRootName`), first in provider order: `rebuildsAnchors = true` (a root out of its Escape registration stays out while it has no rectangle, during the addon's rebuild) and `reportsRootHide = true` (on Forever the addon reports its root's hide: a native `CloseAllBags` and an unpaired Escape do not pair a reopen for it). `RoutesInventoryBindings()` (the addon routes the stock inventory bindings, the numbered bag keys included, through its root): the workspace toggle keys follow that provider's visible root (`IsRoot`) for those actions (`BagPersistence:GetVisibleBindingRoot()`, called directly inside their `pcall`) and run one deep discovery when the bag key option turns on (`BagPersistence:RoutesInventoryBindings()`). Discovery runs while workspace panels persist or, on Forever, while the bag key option is on. Services add `IsPreservingPanelShown`, `HasSharedToggleConflict`, `OpenSavedRoot(name)`, `RegisterRoot(name, frame)`, `Discover(deep)`, `GetRoots()` (read only), `GetSavedRecords()`, `GetSavedPosition()` (the saved open root and its position), `DiscoverEnabled()` and `KeepsBagToggleOpen()` | Ignored, a frame, or an array of buttons |
| `slashCommands` | `Bridges:RunSlashCommand(cmd, arg)` calls `slashCommands[cmd](arg)` of the first bridge naming `cmd` | `RunSlashCommand` returns `true` when a bridge claimed `cmd` (even if it failed) |
| `mapAddons` | Map integration diagnostics | Array of addon folder names |
| `addons` | `Bridges:ListForAddon(folder)`: the bridge registered under the folder's id, then every bridge whose `addons` lists it, in registration order. Find Addon Windows (`AddonScanner`) lists every such bridge's `defaultAnchors` as COVERED under that folder and counts the folder as bridged, for a bridge whose id is not its addon's folder | Array of addon folder names; entries that are not non-empty strings are dropped, and a malformed field is ignored (never a registration failure) |
| `catalog` | Registered into `Offhand.AddonWindowCatalog[id]` | Catalog table (supports `suitePrefix` and role entries) |

On Forever, a bag provider can implement `OpenNativeHandoff(services)` to reopen a Blizzard backpack that was open on Offhand before the reload. Offhand calls this when the provider is the sole replacement bag owner. Return the visible backpack frame so Offhand can restore its position, `"wait"` if the provider is still initializing, or `nil` to end the request. The provider's open operation must leave an already open backpack visible.

A provider can implement `OpenAfterCombatClose(frame, hiddenAt, services)` to restore its own backpack after combat in Forever Gamepad UI. `hiddenAt` is the `GetTime()` value from the Offhand root’s hide. The provider must match its combat-close event before opening the backpack. The core checks workspace persistence, placement and visibility again after lockdown ends.

On Forever, `OpenAfterGamepadReload(services)` opts a sole handoff provider into workspace capture and passive reopening in native Gamepad UI. It follows the return values of `OpenNativeHandoff`. Leave other focused panels alone and preserve character control. The stock keyboard bag keys can use the keep-open preference for this provider's visible workspace root. Gamepad inputs remain separate.

## 5. Public services (`Offhand.API`)

Added by `Core/Bridges.lua`:
- `Offhand.API.BRIDGE_CONTRACT` (`1`)
- `Offhand.API.RegisterBridge(id, bridge)`
- `Offhand.API.GetBridgeNamespace(id)`: private shared table per built-in bridge so multi-file bridges do not pollute `Offhand.*`
- `Offhand.API.GetBridgeStorage(id)`: persistent account-wide storage table under `OffhandDB.bridges[id]`
- `Offhand.API.FlushBridgeStorage()`: flushes Forever's profile snapshot before `ReloadUI()`
- `Offhand.API.GetGameRect()`: live Mainhand game rectangle in `UIParent` units (`left, bottom, right, top, width, height, screenWidth, screenHeight, isSpanned`)
- `Offhand.API.GetGameAnchorDelta(point, savedBounds)` returns the horizontal and vertical offsets that move a stock UIParent anchor to the same point on Mainhand. For a saved placement, pass its complete `{left, bottom, width, height}` rectangle in UIParent units from the bottom left. A saved rectangle wholly on Mainhand, or any anchor on an unspanned window, gets zero offsets.
- `Offhand.API.MatchesFrameRule(rule, frame)`: whether a frame rule the bridges declared (`data.frameRules`, for example `"preservePopup"`) matches the frame; a bridge that moves windows by a general rule (a library bridge) asks before moving one another bridge keeps in place
- `Offhand.API.OwnsWorldMapPlacement()`: whether Offhand currently owns compact world map placement
- `Offhand.API.GetGroupLootSpot(height)`: center `x, y` for group loot roll slots on the game rectangle, or `nil` when unspanned
- `Offhand.API.IsPopupRedirectEnabled()`: whether Offhand is enabled with its popup and alert redirection on; a bridge that re-anchors a vendor's alerts releases them when this is false
- `Offhand.API.GetMainhandPixelHeightRatio()`: Mainhand's game pixel height over the physical window height while spanned, else `1`; a bridge multiplies a vendor's native frame scale by it
- `Offhand.API.GetOptionsWindowHelpers()`: the generic addon options window fitting helpers of `Core/PopupBounds.lua` (read only): `CanLayoutAddonOptions`, `ReadWindowPoint`, `SetWindowPoint`, `OwnsOptionsPoint`, `FitAddonOptions(frame, state, metrics, id)`, `FitPaddedWindow(frame, state, metrics, id)`, `GetOptionsBounds`, `FrameBounds`, `Fits` and `PublicNumber`; `nil` before that file loads
- `Offhand.API.QueuePopupBounds(frame, getAttachedFrame, fitScale, spillOnly)`: queues a tooltip-like frame for Offhand's popup bounds pass, which fits it inside the game rectangle once shown; `true` when queued. With `spillOnly` it moves the frame only when the pointer is on the game monitor and the frame crosses an edge of the game rectangle (one wholly elsewhere, wholly inside or larger than the game rectangle stays put)
- `Offhand.API.RegisterAddonData(addon, data)` and the settings services of section 3.1
- `GetHUDLayoutActions()` contributes optional settings actions. A bridge can return `Offhand.API.HUDEditorActions(editor)` to add its editor to both Recovery & Preview and the wizard HUD step. The editor provides a display `name` and functions `Available()`, `Open()` and `IsActive()`. Opening must report success and the active state immediately. Optional `Update()` and `Finish()` manage editor-specific controls. Expose the same active state through `IsEditModeActive()` so window selection yields during native editing.
- `Offhand.API.OpenHUDEditor(editor, resume)` starts a guided session on user request. It requires an enabled span and checks for combat, input reservations, display transitions and other editors. The optional callback receives true after a normal close or false on interruption. An editor can run without an Edit Mode layout or transfer provider. See the [Forever editor checks](COMPATIBILITY.md#suite-hud-editors).
- `Offhand.API.RegisterHUDTransfer(provider, selector)` requires a provider id. A single provider is exposed directly as `Offhand.HUDTransfer`. A second provider without a selector is still rejected. Built-in suite adapters in [HUDProfiles.lua](../Bridges/Shared/HUDProfiles.lua) supply a shared selector that routes to the available provider or asks the player to choose. Core reads `IsAvailable()`, `ShowPreview(direction, onDismiss)` (its presence adds the setup wizard's transfer step after the HUD step, with the same step number, sizes and order as before), `HasPendingReload()`, `PromptImportReload()`, `addon` (the folder whose load and enable state show the Options controls and whose `ADDON_LOADED` refreshes them), `reloadPopup` (its import reload popup gets Offhand's controller-safe popup), `copyDirection` (the preview direction that copies Offhand's native layout into the suite) and `text` (locale keys by name: `title`, `stage`, `wizardIntro`, `wizardBody`, `wizardSelect`, `wizardReload`, `wizardExisting`, `wizardSelectManual`, `setupDesc`, `finishCurrent`, `finishReload`, `importReady`, `savedInactive`, `busy`, `previewDesc`, `helpBody`, `characterReview`; a missing name shows empty text)
- HUD transfer services: `GetHUDTransferSource(geometryOnly, targetSizes)` (the Mainhand Edit Mode layout to transfer, read only), `SaveHUDTransferFallback(context, rows)` (saves the rows as a separate inactive native layout: `true, name` or `false, reason`), `GetGeometrySignature(rect)`, `GetLayoutFailureText(reason)`
- Map services: `GetViewportMetrics()` (the live viewport metrics, enabled or not), `GetWorkspaceRegion(metrics)` (the workspace region those metrics resolve to), `KeepsWorkspacePanelsOpen()` (false only when the player turned workspace panel persistence off)
- Core state, read as core reads it: `IsEnabled()`, `IsForeverClient()`, `IsInputReserved()`, `IsControllerOwned()` (an owner of the `hud.controller` role is present), `IsGamepadUIEnabled()`, `IsNativeGamepadInterface()`, `IsGeometryTransitionActive()`, `IsLoggingOut()`, `GetExternalMapOwner()`, `GetOptionsMetrics()` (viewport metrics while enabled and spanned, else `nil`)
- Core actions: `Print(fmt, ...)`, `GetText(key)`, `ShowPopup(popupKey, textArg1, textArg2, data)`, `RequestFullLayout(preserveScale)`, `RefreshWorkspaceChrome()`, `RegisterDynamicChromeFrame(name)`, `GetReloadFunction()`, `GetControls()`

Existing geometry services (`Core/MainhandGeometry.lua`): `GetMainhandFrame`,
`GetMainhandRect`, `GetGeometryRevision`, `RegisterGeometryCallback`,
`UnregisterGeometryCallback`, `AnchorToMainhand`.

### Offhand workspace geometry

Call `Offhand.API.GetWorkspaceRects()` once for the current layout and register
with `Offhand.API.RegisterWorkspaceGeometryCallback(owner, callback)` for later
changes. Registration alone does not send an initial notification. The callback
receives an ordered list of rectangles, a reason string and a session revision.
Each rectangle includes `id`, `isPrimary`, `left`, `bottom`, `right`, `top`,
`width` and `height` in UIParent units. An empty list means no active workspace.

Changing a region's bounds, order, ID or primary status triggers a notification
even when Mainhand stays in place. Identical layouts are quiet. Each subscriber
gets its own copy. Combat defers delivery until the layout can be applied.
Read the revision with `Offhand.API.GetWorkspaceGeometryRevision()`. Return
`false` to unsubscribe or call `Offhand.API.UnregisterWorkspaceGeometryCallback(owner)`.

## 6. Default-anchor bridges and the shared helper

Many addons place a window, button or alert with one anchor on `UIParent`'s
centre, top, bottom or a corner. Under a span that is the seam between displays
or the far display. `Bridges/Shared/DefaultAnchors.lua` holds the common
handling so such a bridge is a short table of frames plus whatever is special
about its addon. It loads ahead of every bridge, creates nothing by itself, and
fills `Offhand.API.GetBridgeNamespace("Shared")`:

| Member | Purpose |
| --- | --- |
| `Available(addonName)` | Contract version 1, the Forever client, and the addon loaded. A bridge returns at file load when this is false |
| `IsForever()`, `IsLoaded(addonName)` | The two tests behind `Available` |
| `GameRect()` | `left, bottom, right, top, screenWidth, screenHeight` from `Offhand.API.GetGameRect()`; the whole screen when not spanned |
| `IsSpanned()`, `PointDelta(point)`, `Near(a, b)` | Geometry helpers. `PointDelta` is how far a point of the game rectangle is from the same point of the screen |
| `NewAnchorFitter(spots)` | `spots` maps a frame's global name to the addon's own default anchor `{ point, relativePoint, x, y }`. Returns a fitter with `Refresh()`, `Fit(name)`, `Holds(name)`, `Count()` and `moves`. A spot may carry `get = function()` returning a frame that has no global name (the key is then only a label; `get` runs in `pcall` and may return nil) and `when = function(frame)`: a frame still at the addon's own spot is moved only while it returns literal `true`, and a frame the fitter already holds keeps following the layout. `fitter.spots` is read on every refresh, so a bridge may add spots at run time |
| Spot `default = function(frame)` | Returns the addon's own default offsets `x, y`, for an addon that works them out (from the screen size, say). Replaces `spot[3], spot[4]` in every fit; runs in `pcall` on every fit; a frame is not moved unless it returns two numbers |
| Spot `delta = "TOP"` | The point of the game rectangle whose shift applies instead of `spot[2]`: an addon anchoring `TOP` to `UIParent` `BOTTOMLEFT` at half the screen width stands for the top centre |
| Spot `refit = true` | For a frame the addon re-anchors on every update: the frame's own `SetPoint` is post-hooked once (not for a protected frame), so the fitter fits it again at once. `fitter.refits` counts the moves made from that hook |
| Spot `saved = { read, write }` | For an addon that saves the window's current anchor (on mouse-up, hide or logout). `read(frame)` returns the offsets the addon has saved for this point pair (or nil), `write(x, y, frame)` stores offsets as its saved ones. See `KeepSaved` |
| Spot `saved = { matches, write }` | For an addon that saves something other than the anchor offsets (`GetLeft` and `GetTop`, `GetCenter`). `matches(frame)` runs in `pcall` and returns literal `true` while the stored value is what the addon would save of the frame as it stands (the bridge compares the stored numbers with the frame's own measurements). Replaces `read`, and wins when both are there; `write` is still required |
| Spot `also = { { point, relativePoint, x, y }, ... }` | Further default anchors the addon gives the same frame (a reset that centres it, presets). Each entry may carry its own `default` and `delta`. The frame is matched against the spot, then each entry in order: the first whose points equal the frame's anchor and at whose default (or where the fitter last put the frame from it) the frame stands is the one fitted, held, counted and given back by `KeepSaved`. `when`, `refit`, `get`, `saved` and `onShow` stay on the spot. Malformed entries are skipped. `fitter.moved[frame]` is `{ x, y, entry }`, no third field for the spot itself |
| `fitter:Watch(name)` | Hooks the spot's frame (once) and fits it; returns `Fit`'s result. `Refresh` does this for every spot |
| `fitter:Add(name, spot)` | Stores and watches a spot learned at run time; `true` when added, `false` when the name is already there or the spot is not `{ point, relativePoint, ... }` |
| `fitter:KeepSaved(name)` | While the fitter holds the frame and `saved.read` returns the offsets the fitter last gave it, writes the addon's own default offsets back through `saved.write` (counted in `fitter.saves`) and returns `true`. A window the player dragged is never touched. `Refresh` runs it for every spot with `saved`; a bridge may also call it from a post-hook of the addon's save function (an addon that saves at logout). `Count()` has no side effect, `Holds(name)` forgets a frame that moved |
| `NewPopupStack(nameOf, spot, max)` | For an addon's own pooled dialogs `<Prefix>1`, `<Prefix>2`, ... whose head sits at one spot on `UIParent`, the rest under it. `nameOf` is the prefix or `function(i)` returning the name (in `pcall`; anything but a string ends the scan), `spot` is `{ point, relativePoint, x, y }` (default `{ "TOP", "TOP", 0, -135 }`), `max` defaults to 16. Returns an anchor fitter that follows `IsPopupRedirectEnabled`, with `Learn()`: every dialog made so far, up to the first missing name, is added with `refit = true`. `Refresh()` learns, then fits. Only a dialog anchored to `UIParent` at the spot moves |
| `NewPairFitter(spots, enabled)` | `spots = { [name] = { { point, relativePoint, x, y }, { point, relativePoint, x, y } } }`: a frame the addon anchors with exactly two points on `UIParent` (`TOP` and `BOTTOM` for a full-height strip, `TOPLEFT` and `BOTTOMRIGHT` with insets), which the anchor fitter skips. The frame moves only while it has exactly those two points, in either order, each at its default or where the fitter last put it; each is shifted by its own point. A spot may carry `get` and `refit = true` (a half-written pair, one point, is not fitted). `Refresh()`, `Fit(name)`, `Watch(name)`, `Holds(name)`, `Count()`, `moves` and `refits` as on the anchor fitter, so `Describe` works on it |
| `NewRectFitter(frames, id)` | `frames = { [label] = "GlobalName" or { name = "GlobalName" or get = function, regions = { "key", ... } } }`: frames the addon fills `UIParent` with (`SetAllPoints`). While spanned each is anchored to the game rectangle, when not spanned it gets `SetAllPoints(UIParent)` back; `regions` (keys of textures on the frame) that fill `UIParent` fill the frame instead while it is on the game rectangle. `Refresh()`, `Fit(label)` and `State(label)` give `game`, `screen`, `other` (re-anchored by someone else: forgotten and left alone), `wait` (protected in combat), `-` (no frame, or a bad scale) or `error`; `fits` counts the anchor writes; `Describe(prefix)` is `"<prefix>Label=state ... <prefix>Fills=<fits>"`, labels sorted. Each unprotected frame gets one `OnShow` hook that fits it |
| `HookOnce(owner, method, key, fn)` | Post-hooks `owner[method]` (a global function when `owner` is nil) at most once per owner, method and key; `fn` gets the arguments and runs in `pcall`. `true` when the hook is in place, `false` while the method is not there yet. `key` names the caller; put a library's version in it to hook again after an upgrade. Never compare `owner[method]` with a remembered function instead: two bridges doing that on one function re-hook each other forever |
| `NewParentHolder(name)` | A named 1x1 frame with `Adopt(frame)`: an adopted frame that is sent back to `UIParent` goes under the holder instead |
| `Start(id, bridge, fitter, addons)` | Register the bridge and dispatch protected startup and geometry refreshes. The primary fitter supplies default anchors and the optional addon list supplies folder aliases. |
| `NewOwnedFitter(id, spots, enabled)` | Give each secondary fitter its registration ID so a fault identifies the responsible integration. |
| `Register(id, bridge, fitter, addons)` | Lower-level registration for staged initialization. BigWigs installs its hooks before `Shared.Refresh(bridge, "load")`. |
| `Describe(label, fitter)` | `"<label>=<moved>/<total>"` for `GetDiagnostics` |

The fitter moves a frame only while it has exactly one anchor, on `UIParent`,
equal to the addon's default (within 0.6) or to the spot the fitter last gave
it. The frame is re-anchored to the same point of the game rectangle, with the
offsets converted to the frame's own scale. A frame the player dragged no longer
matches and is left alone. A protected frame is never moved in combat and gets
no `OnShow` hook; the next `Refresh` tries again. When Offhand is off or not
spanned the shift is zero and a frame the fitter moved returns to the addon's
default. Nothing is saved, except the addon's own saved offsets a spot's
`saved` puts back to its default. `also`, `saved.matches`, `NewPopupStack` and
`NewPairFitter` are opt-in: a bridge that uses none of them behaves exactly as
before.

These bridges have no `catalog`, so learned addon windows are unaffected: a
window the player placed with **Addon windows** no longer matches its default
and the bridge stands aside.

Built-in default-anchor bridges (each has a README beside it):

| Bridge | Also handles |
| --- | --- |
| `Bridges/Beastfinder` | |
| `Bridges/BeastTrainingTracker` | Learned abilities, special tames, milestones and Hunter Rank share one notification button. It follows Mainhand when popup redirection is enabled. |
| `Bridges/EasyFishing` | The unnamed skill-up popup |
| `Bridges/ForeverLedger` | |
| `Bridges/Gathercraft` | World-map pins kept off `UIParent` |
| `Bridges/MobInfo2` | |
| `Bridges/Questie` | The My Journey windows, popup stack dialogs, the QuestieTrace consent prompt, map icons kept off `UIParent`, the tracker width cap, quest item tooltips |
| `Bridges/RareScanner` | The button position RareScanner saves on reset |

They were written against the Forever builds of those addons, so `Available`
limits them to the Forever client, where core's 0.5 s `"tick"` refresh exists.

### Bridges for popular Forever addons

Default-anchor bridges of the same kind cover the addons of CurseForge's Forever
top 100 that open windows, alerts or anchors on the seam or the far display.
[FOREVER-TOP-100.md](FOREVER-TOP-100.md) lists every addon of that list with its
status and what the bridges had to leave alone. Each has a README beside it and
a `tests/bridge-<name>.lua` suite, and none has been checked in a live client:
`AllTheThings`, `Atlas`, `AtlasLoot` (AtlasLoot Classic Forever and
AtlasLootClassic Continued), `Attune`, `Auctionator`, `BetterBlizzFrames`,
`BetterBlizzPlates`, `BigWigs`, `BtWQuests`, `CooldownManagerCentered`, `DBM`,
`Decursive`, `EnhanceQoL`, `FojjiCore`, `ForeverAuras`, `ForeverCore`,
`ForeverLevelingBiS`, `Gargul`, `GatherLite`, `GearQuest`, `GlowingBars`,
`HandyNotes`, `HealBot`, `LFGForever`, `MRT`, `MaxDps`, `MiniAuras`,
`MinimapButtonButton`, `NorthernSkyRaidTools`, `NovaInstanceTracker`, `Pawn`,
`Plater`, `Plumber`, `Polestar`, `Prat`, `ShortestPathForever`, `SilverDragon`,
`Simulationcraft`, `SkillUpForever`, `SpeedyAutoLoot`, `Spoken`,
`ThreatClassic2`, `ThreatPlates`, `VuhDo`, `WIM` and `WhatsTraining`.
`Bridges/ForeverDungeonJournal/Anchors.lua` (id `ForeverDungeonJournalAnchors`)
adds the same handling for DungeonJournal's windows beside its existing bridge.

A second round covers addons below the top 100 of that listing (ranks 101 to 200,
read on 2026-12-09) and a few that players asked about, again from source and
without a live check: `Achievements`, `Angleur`, `Capping`, `CraftersJournal`,
`CraftProfit`, `DarkMode`, `DoesItDie`, `DoesItDiePlus` (folder
`UsefulPlatesAndTooltips`), `MountRoutePlanner`, `Myslot`, `PallyPower`, `RareNet`,
`Skillwright`, `SpellActivationOverlay` and `TrainerSpells`. All are plain tables
of spots; `PallyPower` also keeps the addon's saved offsets at its own default
while it holds the header.

Nine more from the same round go beyond a table of spots, each step inside
`pcall` and described in its README: `BooksOnMap` (folder `Books_on_map_Forever`;
keeps the slide-in home of its windows in step), `DungeonsForever`, `Grid2` (the
untouched default of the layout frame only, with its saved position kept),
`Guidelime` and `WhisperMessenger` (saved positions kept at the addon default
while held), `LoreForever` (three alternative spots of its move bar), `OpenXP`
(re-places the item button and target list beside a moved card), `SocialDiary`
(folder `social_diary`) and `TotalRP3` (folder `totalRP3`; its re-centred game
popups are handled by core).

On Forever, [Narcissus](../Bridges/Narcissus/README.md) fits the character
view to Mainhand. Its equipment slots follow an internal guide and its
stat panel has its own scale. Verify the full character view separately
from the outfit turntable. See the [mixed-height live results](FOREVER-INDIVIDUAL-BRIDGES-20261212.md).

DandersFrames 6.2.0 retains its native party and raid containers and
test previews. DandersMover 1.0.0 shares the DandersUI popup with
DandersFrames. TellMeWhen 12.1.6 places untouched groups while locked.
Manners handles its prompt and dialogs. Auctioneer 4.0.16 includes targets
in `Auc-Advanced`, `!Swatter`, `Enchantrix` and `Informant`. ForeverThreat
recognizes distinct layouts for the Loyftwa and Foxfair versions.
See the [individual checks](FOREVER-INDIVIDUAL-BRIDGES-20261212.md)
for the limits of the earlier tests, which excluded Auctioneer.

A third round on 2027-01-01 re-read the top 200 of that listing against their
newest versions, again from source and without a live check. It updates
`BigWigs`, `BooksOnMap`, `CraftersJournal`, `DBM`, `DoesItDiePlus`,
`DungeonsForever`, `EnhanceQoL`, `FojjiCore`, `ForeverDungeonJournal`,
`ForeverLevelingBiS`, `Gargul` (9.0 moved its placement function to
`Gargul.UI.restorePosition`), `Manners`, `NorthernSkyRaidTools`, `Polestar` and
`ShortestPathForever`, and adds four plain tables of spots: `GearscoreForever`
(folder `Gearscore_Forever`), `GoldScout`, `InFlight` and `KiwiFarm`.

Several of them go beyond a table of spots, each inside `pcall` and described
in its README: a full-screen parent or flash fitted to the game rectangle
(`ForeverAuras`, `WIM`, `DBM`, `ThreatClassic2`,
`EnhanceQoL`, `ForeverLevelingBiS`), a post-hook that keeps the
addon from saving the fitted spot as the player's own (`DBM`, `Attune`,
`AllTheThings`, `SilverDragon`), a post-hook on the addon's own placement
function where a tick would be too late (`GearQuest`, `Gargul`, `MaxDps`,
`EnhanceQoL`, `Plumber`, `NovaInstanceTracker`, `GlowingBars`,
`ShortestPathForever`), world-map pins kept off `UIParent` (`GatherLite`), and
one-time searches for unnamed frames that never run from a tick (`BigWigs`,
`MiniAuras`, `ThreatPlates`, `ShortestPathForever`, `NorthernSkyRaidTools`).
`BigWigs` also learns its proximity window from the addon's own
`BigWigs_FrameCreated` message.

### Library bridges

Four bridges adapt a shared library instead of one addon, so they have no target
folder: they register on every Forever client, look their library up through
`LibStub` until it exists, and only post-hook it (re-installing the hook when a
newer copy of the library replaces its functions).

- `Bridges/LibQTip`: LibQTip-1.0 tooltips are plain frames whose side is picked
  from the whole screen width. Each one is queued, as it shows, for core's
  popup bounds pass with `spillOnly` (`tests/bridge-libqtip.lua`). A copy an
  addon registered under another library name is not found.
- `Bridges/LibUIDropDownMenu`: the `L_DropDownList` lists of
  LibUIDropDownMenu-4.0 are queued the same way after each toggle
  (`tests/bridge-libuidropdownmenu.lua`).
- `Bridges/Ace3`: AceGUI `Frame` and `Window` containers and AceConfigDialog's
  windows and confirm popup are unnamed and open at `CENTER` of `UIParent`.
  Each one gets a `get` spot when AceGUI registers it. A window the player
  dragged or resized has other anchors and is left alone
  (`tests/bridge-ace3.lua`).
- `Bridges/LibWindow`: LibWindow-1.1 restores a window against the whole of
  `UIParent` and saves it the same way on drags, clicks and hides. A window
  lying across the seam is moved onto Mainhand; one wholly on Mainhand or wholly
  on another display is left alone. While the bridge holds a window, a save that
  was not a drag is undone so the addon's stored spot stays its own
  (`tests/bridge-libwindow.lua`).

`Bridges/ForeverPlus` is not a default-anchor bridge: it is the former
`Core/ForeverPlusWarnings.lua`, moved behind the contract with unchanged
behaviour. It uses `IsExternallyOwnedFrame`, `RefreshTransientFrames` and
`IsPopupRedirectEnabled`, and registers on Forever before ForeverPlus exists so
a vendor that loads late is still hooked (`tests/forever-plus-warnings.lua`).

`Bridges/ForeverDungeonRoutes` is a default-anchor bridge for Forever Dungeon
Routes' six windows that also lets the route window stand in for the world map
on the Offhand monitor inside a dungeon the addon knows: it opens in the map's
remembered rectangle and on the map's strata while the map is hidden (a plain
`Hide`, out of combat only), the world map key toggles it through an override binding that core's map
key mask stands aside for, and it leaves `UISpecialFrames` while open on the
workspace. Leaving the dungeon gives the world map back. Profile setting
`dungeonRoutesReplaceMap`, `/offhand dungeonmap on|off`
(`tests/bridge-foreverdungeonroutes.lua`).

`Bridges/DialogueUI` is not a default-anchor bridge either: it is the former
`Core/DialogueUICompat.lua`, moved behind the contract, and it is not limited to
the Forever client. It has since gained the frames Dialogue UI creates without
a parent or on demand (reward tooltip, clipboard, quest-complete flyout, group
alert, book vignette). It uses `GetGameRect`,
`GetMainhandFrame`, `GetMainhandPixelHeightRatio` and `QueuePopupBounds`,
keeps its own event refreshes, and offers its long report through
`GetDebugDiagnostics` only. Like the core module it registers before Dialogue
UI exists and waits for the vendor's `ADDON_LOADED`
(`tests/dialogue-ui-compat.lua`).

`Bridges/ProcDoc/Bridge.lua` is the former `Core/ProcDocCompatibility.lua`,
moved behind the contract with unchanged behaviour, beside the folder's data
file. It registers on every client before ProcDoc exists and keeps its own
`ADDON_LOADED` and `PLAYER_REGEN_ENABLED` refreshes, so a ProcDoc that loads
after Offhand is still centred. It runs on `Refresh("layout")` only, keeps its
opt-in under the stored key `centerProcDocOnMainhand` (`data.settings`), offers
it as an `alerts` checkbox and reports `ProcDocCenter=<status>` as a
`compat.tail` segment (`tests/procdoc-compatibility.lua`).

`Bridges/KerzoQuestLog` is the former `Core/CanvasKerzoQuestLog.lua`, moved
behind the contract with unchanged behaviour. It registers on every client
before Kerzo Classic Quest Log exists and looks its root up on each refresh, so
a late Kerzo is still handled; hooks go in on Forever only. It runs on
`Refresh("persistence")` and on `Refresh("tick")` outside a geometry
transition, pauses on `PrepareTransition` and resumes on `BeginSession`. Its
data holds the `Kerzo Classic Quest Log` catalog entry, the `workspaceChrome`
name `KerzosQuestLog` and the character setting `kerzoQuestLogOpen` (stored key
unchanged, cleared on a character change) (`tests/kerzo-quest-log.lua`,
`tests/kerzo-quest-log-reload.lua`).

`Bridges/OpenMap` holds the former `Core/OpenMapRecovery.lua` (`Recovery.lua`) and
the OpenMap parts of the World Map core (`Contract.lua`, `Map.lua`), moved behind
the contract with unchanged behaviour beside the folder's data file. `Init.lua`
registers one bridge on every client with the `mapProvider`, the `map.fade` entry,
the `recovermap` slash command, the World Map card controls and the camera follow
opt-in (setting `followPlayerWithOpenMap`, stored key unchanged)
(`tests/openmap-recovery.lua`, `tests/forever-openmap-follow.lua`,
`tests/map-scale-settings.lua`, `tests/expanded-map.lua`).

`Bridges/EllesmereUI/Scale.lua` is the former
`Core/EllesmereScaleCompatibility.lua`, moved behind the contract with unchanged
behaviour, beside the folder's data file. It registers on every client before
EllesmereUI exists and looks `EllesmereUI.PP` up on each `RefreshScale()`, so a
late EllesmereUI is still hooked. It keeps the pixel grid on the live root while
Offhand is enabled and spanned, and after EllesmereUI's own scale setter asks for
`RequestFullLayout(true)` (`tests/ellesmere-scale-compatibility.lua`).
`Bridges/EllesmereUI/Windows.lua` is the former EllesmereUI window fitting of
`Core/PopupBounds.lua` (settings window, popups, Unlock Mode toolbar) and the chat
bubble ownership probe of `Core/ChatBubbles.lua`. It also moves Unlock Mode's
"Center on Screen" onto Mainhand's centre and fits a DataBars bar that sits at the
vendor default (`tests/ellesmere-unlock-center.lua`,
`tests/ellesmere-databars-default.lua`); the bars are `externalHUD` by frame rule
(`tests/ellesmere-databars-hud.lua`). Its
`InitializePopupWindows()` starts the 0.2 s window ticker on Forever only when
EllesmereUI exists at that moment, as before, and `OwnsFeature("chatBubbles")`
makes the bubble replacement yield while EllesmereUI's bubble styling is enabled
(`tests/popup-bounds.lua`, `tests/chat-bubble-scale.lua`). The suite's files share
one bridge object registered as `EllesmereUI`. Its `GetSetupNotes("before-span")`
is the former onboarding profile backup advice (Forever, while EllesmereUI can
export its profile). `Bridges/EllesmereUI/Layout.lua` and `Preview.lua` are the
former `Core/ForeverEllesmereLayout.lua` and `UI/EllesmereLayoutPreview.lua`, moved
with unchanged behaviour: on the Forever client (with or without EllesmereUI, as
before) they register the HUD transfer provider and the `ellesmere` slash
command, and `Bridge.lua` names the provider's locale keys
(`tests/forever-ellesmere-layout.lua`, `tests/wizard-autoconfig.lua`,
`tests/character-setup.lua`).

`Bridges/DaylightUI/Init.lua` also registers DaylightUI facts on every client, whether or not
DaylightUI was loaded when the bridge loaded (formerly in core): the `parkedNativePanel` matcher for
`PlayerSpellsFrame` and `ClassTrainerFrame` under its live `Win.Followers` holders (Forever only), the
`parkedReason` `daylight-parked` and the `diagnosticFrame` names `DaylightUIBook` and `DaylightUINpc`.

`Bridges/ConsolePort` is a data bridge: it registers through
`Offhand.API.RegisterAddonData` on every client and supplies the roles
`hud.controller`, `hud.actionBars`, `hud.statusBars` and `hud.editModeBlocker`
(while the `ConsolePort` global exists), `report.actionBars` (order 40, loaded
or global) and the `diagnosticFrame` name `ConsolePortCrosshair`.

The HUD and report owners are data bridges of the same kind, one folder per
addon: `Bartender4`, `BlizzMove`, `Carbonite`, `Cell`, `Chattynator`,
`Dominos`, `EllesmereUI`, `ElvUI`, `MoveAny`, `MoveMyBags`, `PitBull4`,
`SexyMap`, `ShadowedUnitFrames`, `Tukui`, `XPerl` and `ZPerl`. Each file's
header lists its roles, orders, guidance and diagnostic segments; the orders
reproduce the lists core used to hold (`tests/bridges-contract.lua` pins them).

Addon windows: `Bridges/DonCore` (Questdon, Leveldon, DonMap), `Bridges/Platynator`,
`Bridges/ForeverDungeonJournal` and `Bridges/Leatrix` (`Settings.lua`) hold the
former vendor parts of `Core/CanvasAddonEscape.lua` with unchanged behaviour
(`data.windows`, `IdentifyWindow`, `GetWindowCloseButtons`, DonCore's
`RetireStalePlacements` and `vendorGameplay` frames, the journal's
`minimapDiagnosticFrame`), each with a README. They register on every client.
The other catalog entries come from data bridges: `ArkInventory`, `Baganator`,
`Bagnaros`, `Bagnon`, `BagSmith`, `BetterBags`, `ClassicUIForever`,
`EllesmereUI`, `ElvUI`, `FlareUI`, `MoveAny`, `OpenMap` (`Data.lua`) and
`RestedXP` (also `vendorGameplay` and `unsavedPosition`).

Popup roots, frame-name rules, tooltip owners and mover fields come from data
bridges of the same kind: `Baganator`, `BetterBags`, `Details`, `ForeverXPBar`,
`MoveMyBags`, `ProcDoc`, `Questie` (`Rules.lua`, beside its Forever-only
bridge), `RestedXP` and `Titan` (`preservePopup`), `EllesmereUI`
(`externalHUD`), `BugSack` and `RedIsFriend` (`menuFrame`), `MoveMyBags`
(`yieldNativeContainer`), `RestedXP` (`recoverableGuide`), `ForeverXPBar`
(`diagnosticFrame` and a `panelPlacement` segment), `TipTac`, `TinyTooltip`
and `TinyTooltipReforged` (`tooltip.owner`, orders 10 to 30) and `OneForAll`
(`moverFields`).

Addon options windows and window mover conflicts: `Bridges/ItemRack/Bridge.lua` and
`Bridges/Questie/Options.lua` (its own id `QuestieOptions`, beside the default-anchor Questie bridge) are the
former ItemRack and Questie options window fitting of `Core/PopupBounds.lua`, with unchanged behaviour. They
register on Forever only, install their hooks from `InitializePopupWindows()` and again on their addon's
`ADDON_LOADED`, and fit through `RefreshAddonOptions(getMetrics)` with the core helpers of
`GetOptionsWindowHelpers()` (`tests/addon-options-bounds.lua`). `Bridges/OneForAll/Bridge.lua` holds the
former OneForAll conflicts and diagnostics of `Core/CanvasCompatibility.lua` (`GetOwnershipConflicts`, orders
20 and 40, and `GetMoverDiagnostics`) beside its `moverFields` data, and `Bridges/Zygor/Bridge.lua` the former
read-only guide frame probe as a `GetDebugDiagnostics` report labelled `Guide frame`
(`tests/canvas-compatibility.lua`, `tests/guide-addon-diagnostics.lua`). Both register on every client.

Bag owners are data bridges of the same kind: `EllesmereUI` (EllesmereUIBags), `MoveMyBags`,
`Baganator` (also the Baginator and BGR spellings, `bags.selfRestoring` and the custom bag workspace
record, stored key `baganatorWorkspacePanels`), `Bagnon`, `AdiBags`, `ArkInventory`, `BetterBags`,
`Inventorian`, `ElvUI`, `Tukui`, `Bagnaros` and `BagSmith` (whose parked native bags count only on
Forever) hold `hud.bags` and `report.bags` (orders 10 to 120 reproduce the former core lists) and the bag
name rules. The former Forever bag Escape adapters of `Core/BagPersistence.lua` are bag providers in each
folder's `Bags.lua`, with unchanged behaviour and a README: `ArkInventory` (order 10), `Bagnaros` (20),
`BetterBags` (30), `BagSmith` (40), `ElvUI` (50) and `EllesmereUI` (EllesmereUIBags, 70, also its close
button finder). `Bagnon/Bags.lua` supplies its toggle binding only. Their bag root persistence
(Baganator, Bagnon and the EllesmereUI bag) is still in `Core/BagPersistence.lua`.

World map owners are data bridges of the same kind: `MoveAny`, `ClassicUIForever`, `OpenMap`
(`Data.lua`) and `Leatrix` (`Maps.lua`, merged under the `Leatrix` id ahead of `Settings.lua`)
hold `map.owner` (orders 10 to 40; Leatrix Maps' owner name is `LeatrixMaps`), `OpenMap`
(`Init.lua`), `MapUtils`, `MapWise` (`Bridge.lua`) and `Leatrix` hold `map.fade` (orders 10 to
40, the first three with their fade readers), and those with `BlizzMove` hold
`map.integration` (the former core order) and the map diagnostics segments, which still print
`MoveAny=absent`, `LeatrixMaps=absent` and `OpenMap=absent`. `Bridges/MapWise/Bridge.lua` is
the former MapWise position guard of `Core/CanvasForeverMap.lua`, and `Leatrix/Maps.lua`
carries the former Leatrix Maps coordinate label refresh as the `LeatrixMaps` map provider of
the `Leatrix` bridge, both with unchanged behaviour and a README.

## 7. Error isolation and tests

See [Addon resilience](ADDON-RESILIENCE.md) for session diagnostics,
operation-specific retries, capability checks, placement verification and
the regression cases required when changing these paths.

Every core-to-bridge callback runs inside `pcall`. Failing bridges stay
registered, record their latest error in `Offhand.Bridges.errors[id]`, and
surface `Bridge:<id>=error` in compatibility diagnostics without breaking
Offhand or other bridges.

Regression suites:
- `tests/bridge-shared-anchors.lua`: the shared helper's fit rule, holder, registration and inert load.
- `tests/bridge-<name>.lua` for each bridge of the popular Forever addons and the two library bridges, with the same cases; `tests/bridge-builtin-load.lua` loads every manifest bridge together, with no addon, off Forever, and with every addon present.
- `tests/bridge-beastfinder.lua`, `bridge-easyfishing.lua`, `bridge-foreverledger.lua`, `bridge-gathercraft.lua`, `bridge-mobinfo2.lua`, `bridge-questie.lua`, `bridge-rarescanner.lua`: each bridge's inert load, default spots, dragged frames, unspanned release and addon-specific parts, on the mock client in `tests/support/bridge-client.lua`.
- `tests/bridges-contract.lua`: registry, storage, dispatch, isolation, public API, and core purity.
- `tests/bridge-daylightui-layout.lua`: built-in DaylightUI bridge inert load, layout, Edit Mode (`Replace` 2.2.3+, `ImportLayout` 2.2.1, and the 2.8.6+ new-profile path via `Profiles.Create` and `EditMode.Install`), scenes, rolls, and legacy `DaylightOffhand` stand-down.
- `tests/bridge-daylightui-map.lua`: DaylightUI world map mover stand-down (mock and optional live vendor `MapMove.lua`).
