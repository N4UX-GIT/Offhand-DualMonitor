# EllesmereUI anchor audit for Forever

28 December 2026 · Forever 1.60.1.71619 · EllesmereUI 10.2.5 · Offline follow-up to [QA6g](qa6g.md)

The subsequent [live comparison](ellesmere-live.md) found two missed pixel-rounded defaults and covers the first-priority checks below. Apply the [QA6j changes](ellesmere-live.patch) after this audit's patch.

## What changes for players

On two equal side-by-side displays the middle of UIParent is the physical seam. Restricting the world view to Mainhand leaves that coordinate unchanged. For example, in a 5120 × 1440 window the full center is x=2560. The gameplay centers are x=1280 on the left and x=3840 on the right. Centered children of an already moved frame need no further adjustment.

The [incremental patch](ellesmere-audit.patch) translates four additional independent roots when enabled and still at their provider defaults. It preserves each vertical offset relative to Mainhand. Players who moved or linked one of these widgets retain control. Users with the feature off see no new widget. Disabling the Offhand addon and reloading leaves positioning entirely to EllesmereUI, as in [the earlier live pass](qa6g.md).

| Element | Registration | Offset in UI units | Installed source under Interface/AddOns |
| --- | --- | --- | --- |
| Active Stance | EUI_ActiveForm | 0, −200 | Forever Essentials, `EllesmereUIForeverEssentials_ActiveForm.lua` lines 24, 207, 254 and 271 |
| Bobber Indicator | EUI_FishingBobber | 0, −180 | Forever Essentials, `EllesmereUIForeverEssentials_Fishing.lua` lines 42, 98, 278–299 and 761–775 |
| Junk Items | EUI_JunkList | 0, 0 | Forever Essentials, `EllesmereUIForeverEssentials_JunkItems.lua` lines 42, 592, 714 and 878 |
| Waypoint Arrow | EUI_WaypointArrow | 0, +220 | QoL, `EllesmereUIQoL_WaypointArrow.lua` lines 50, 138, 428 and 501–527 |

These are source-confirmed defaults. The new behavior was exercised with simulated frames. Their appearance, timing and possible overlap in the game still need live observation. In particular, test simultaneous indicators and other alerts close to y=+220 or −200. The patch retains the provider's spacing and does not try to rearrange independent widgets around each other.

## How the bridge limits changes

* The Forever bridge checks the installed 10.2.5 core and owning module, the registered key and folder, the feature settings, provider-reported default, and the actual single point relative to UIParent. A change to a saved position, including an explicit save at the current coordinates, takes precedence. Incoming links, including fallback targets, and outgoing links block the move.
* The existing display refresh computes the center difference in both axes and accounts for effective scale. An odd-sized widget can be offset by half a physical pixel, about 0.547 UI units at 1080p and 65%. The bridge remembers the exact original and the last point it applied. It checks ownership, parent and protection again before restoration. It never calls a profile writer.
* The four widgets defer during mouse presses, geometry changes, editing and combat. The two fishing action buttons, individual item controls, cursor and in-world navigation marker have no repositioning code here. No new ticker, child scan or global SetPoint hook was added.
* The warning, loot feed and each additional widget run through separate protected bridge calls. A failed optional getter cannot abort all the other placements. The existing HUD transfer handles action bars and player/target frames separately.

## Other candidates to investigate

| Priority | Evidence in the installed 10.2.5 tree | What to check live |
| --- | --- | --- |
| First | `EllesmereUIQoL_LevelUp.lua` lines 340, 414 and 534–535 create a local toast and set its bottom to UIParent's top center on presentation. | Use the provider preview first. Check entry, settled text and repeated presentations. A reliable handle is needed before moving this anonymous frame. |
| First | `EUI_Chat_Links.lua` lines 102–104 and 248–263 center the copy dialog at (0,60) inside a dimmer. | Check the edit box, keyboard focus, Escape and the clickable area with Mainhand on each side. The private dimmer and keyboard handling make automatic relocation risky. |
| First | `EUI_ActionBars_ExtraBars.lua` lines 74–96 and 536–557 temporarily center a holder while capturing another bar's position. `EUI_ActionBars_XPBar.lua` and `EUI_ActionBars_DataBars.lua` also initialize at the top center. | Compare the first visible frame with settled positions after reload and capture. Inspect the saved bar positions on a disposable profile. The existing linked-bar pass does not cover every extra bar. |
| Next | `EllesmereUIForeverEssentials_ThreatMeter.lua` lines 46 and 1268–1305 use (400,−100) and write positions on drag or resize. Classic Spellbook and Talents use top-left window anchors. | Check with Mainhand left and right, resize, switch profiles and restore. A fixed horizontal offset can put the meter on the wrong display without crossing the seam. |
| Next | `EUI_PlayerAuraBars_CustomBars.lua` line 80, `EUI_DamageMeters_Timer.lua` lines 232 and 268, raid previews, buff reminders, Quickdraw and profile dialogs contain center references. | Separate preview and fallback positions from persistent positions. Check unlinked and linked layouts, auxiliary windows, and optional modules without the full HUD. Use previews where available. |

Several search hits are unsuitable for generic translation. The shard transfer anchor seeds its position from chat, quest details normally follows its tracker, and the navigation marker uses a changing projected position. The QoL cursor helpers follow the mouse. Retail-only features can still have literal hits inside a shared file. Existing support already covers named setup windows, the Unlock toolbar, linked HUD groups, a set of stock indicators, the Loot Feed and the durability warning under their own conditions.

## Repeatable source check

The combined candidate and the Beta 55 worktree contain the script, fixture tests and inventory. Run from one of those roots. The older development checkout contains the patch and this report.

```powershell
python scripts/audit-ellesmere-anchors.py "$addOns" --list
python -m unittest discover -s tests -p test_ellesmere_anchors.py
lua tests/forever-ellesmere-defaults.lua
lua scripts/test-ellesmere-bridge.lua "$addOns/EllesmereUI"
```

Use the full Forever Interface/AddOns directory for `$addOns`. The scan chose Camelot-specific manifests where present and excluded the standard-only Friends and Mythic Timer from 24 installed folders. It inspected 22 manifests and 736 direct Lua entries, excluding libraries and localization payloads. It found 142 literal SetPoint calls and 72 point declarations. These 214 matches include repeated placements, fallbacks and code paths disabled on Forever. Computed anchors, helper calls, string literals and conditional execution limit the accuracy of text matching.

The comparison includes the manifest, module version and a digest of the selected Lua source, so changing a coordinate or resolver without changing the count still flags review. Run without `--list` for a compact check. Exit 1 signals a difference or incomplete suite, and exit 2 signals an input failure. Use `--snapshot <new-file>` outside AddOns to compare a new suite. Review the affected providers, update tests and run live checks before adopting a new baseline. The inventory cannot extend the version checks at runtime.

## Verification and remaining release checks

* The new simulation failed against unchanged QA6g at the first stance anchor. The patched bridge passed both horizontal orientations, stacked displays, 3840 × 1080 at 65%, 5120 × 1440 at 70%, differing child scale, repeated refresh, restoration, user placements, direct and fallback links, version mismatch, protected or reparented frames and injected provider errors.
* A separate local replay used the installed 10.2.5 registration, positioning and saved-position readers with simulated settings and frames. The existing vendor layout resolver replay passed 11,280 cases, 30 customization checks and 16 span-created layouts. That larger replay covers bars and unit layouts.
* The patch applied and reverse-checked against a separate QA6g source copy. Its six manifests passed validation, 304 Lua suites, 18 compatibility checker tests, four bridge audit tests and five anchor audit tests. The Beta 55 development worktree passed 300 Lua suites. The older checkout passed its own 268 suites and 17 checker tests.
* Before release, use temporary profiles with the two optional modules alone and with the full suite. Check both Mainhand orientations, reload, Unlock, explicit save, reset, disable/re-enable, Restore Window and a restart. Compare saved profiles, layout anchors and monitor settings. Exercise the new controls only in safe previews. Retest the existing warning, feed, tracker, linked actions and unit frames. Run the normal combined-package release checks with fresh live evidence.

No live client, installed addon, monitor settings or saved profiles changed during this audit. No new package was released.
