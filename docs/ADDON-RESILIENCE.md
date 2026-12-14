# Addon resilience

The Beta 51 candidate `forever-02` adds a common set of checks for registered addon integrations and saved third-party windows. It runs on the existing dispatch and placement paths. It adds no background scanner, network request or SavedVariables migration. Older clients retain the features their runtime supports, including inventory-only browsing where placement is unavailable.

## For support

Use `/offhand diag addons` for a count of registered integrations and current-profile rules plus up to 24 observations. Use `/offhand diag addons FolderName` for a specific folder, including aliases declared by a bridge. Filtering ignores case. Try the affected feature first so its checks have run. Metadata versions are included when available. The report stays local and omits raw Lua error text. Registration counts include data and library integrations and do not measure the number of installed or verified addons.

| Observation | Meaning and action |
|---|---|
| `missing` | The last check for a feature could not find a required function. Reopen the feature after the addon finishes loading. Record the method and installed version if it persists. |
| `failed` or `retry in` | An operation threw or the default position did not stick. Capture the original error separately. The next eligible attempt runs automatically on the normal refresh path. |
| `changed` | A window's identity or original anchor disagrees with the rule. Check the owner in Find Addon Windows. Confirm a new placement explicitly if the vendor intentionally changed it. |
| `yielded` | A different position took precedence. Inspect competing movers. Use the normal placement controls to choose a new position. |
| `restricted`, `ineligible` or `layout` | Inspect outside combat on the intended display layout. Check parentage, protected children, window size and active ownership. |
| `saved` or `not-created` | A rule exists. The addon may create the root only when opened. These labels do not certify a working placement. |

## Integration contract

1. [Core/Bridges.lua](../Core/Bridges.lua) registers both callback and data-only integrations with [Core/AddonResilience.lua](../Core/AddonResilience.lua). Bridge contract version 1 is unchanged. Core-dispatched calls record exceptions by addon and operation. A successful call clears that operation's active error. The existing `Bridges.errors` table retains historical errors. False or nil returns are valid outcomes.
2. Only repeated background refresh ticks, map follow and failed placement attempts use retry delays. Three consecutive failures start a five-second pause. Further failures double the delay up to sixty seconds. The normal caller retries after the deadline. Explicit actions, ownership checks, cleanup, bag transactions and release still dispatch. A root replacement bypasses the old placement delay and must pass fresh checks.
3. Use `Offhand.API.HasBridgeMethods(id, feature, provider, ...)` for a feature that needs a particular set of functions. Check at the point of use so lazy initialization or a replacement module can recover. Keep checks for supported API majors, value ranges, ownership, combat, secret values and actual geometry in the adapter. Use stable feature names. An unchanged method signature alone cannot detect a change in units or meaning.
4. [Default anchor fitters](../Bridges/Shared/DefaultAnchors.lua), learned windows, fixed placements and scanner rules check the result of a move. A failed write can restore the old anchor when no replacement exists. A partially written pair can be restored while only the expected first point remains. An outside mover's point wins. Restoration is best effort if the provider rejects the original anchor too.
5. [Learned](../Core/LearnedAddonWindows.lua), [fixed](../Core/FixedAddonWindows.lua) and [scanner](../Core/AddonScanner.lua) records retain the existing identity checks. Source line changes are harmless. A new folder or source file never grants automatic permission to move a different window. Existing exclusions for reserved catalog roots still apply. No automatic renaming, fuzzy matching or promotion from inventory to placement occurs.

A bridge can use a narrow guard before an optional feature.

```lua
if not API.HasBridgeMethods("Example", "placement", provider, "GetBounds", "SetBounds") then
    return
end
-- Validate ownership and coordinate units before using the provider.
```

OpenMap uses separate checks for follow and scaling. Baganator checks the callback registry and skin discovery independently. The shared anchor fitter checks the live frame methods. Vendor-specific methods called internally by an addon or directly from its own hooks do not pass through the core dispatcher. Dedicated adapters and source replays remain necessary for semantic changes. The OpenMap release monitor covers OpenMap only.

## Regression and live QA

- Run `python scripts/check-compatibility.py`, `python -m unittest discover -s tests -p "test_*.py"` and `python scripts/test-openmap-providers.py --warn-latest`. [Registry tests](../tests/addon-resilience.lua) cover independent failures, cooldowns, aliases, missing methods, replacement frames, competing writes and partial pair rollback. [Window tests](../tests/learned-addon-windows.lua) cover source changes, protections, scanner recovery and fixed placement conflicts.
- On Forever, inspect a built-in default alert, a map and a bag provider. Try a manually remembered window, a fixed alert, and a scanner rule. Hide and reopen each, move one through its own UI, switch profiles, unspan and re-span. Check that native controls stay usable, the new position wins and inactive windows remain closed. Compare the filtered report before and after each change.
- Test load-on-demand, combat transitions, controller UI, Edit Mode, replacement roots, and a fresh login with an updated addon. Check errors and blocked actions. Verify inventory-only behavior on a client without placement support. No automated result establishes protected-action safety.
- Follow the [Forever release pass](COMPATIBILITY.md#forever-release-pass). A matching tested ZIP and fresh observations for both active scopes are required. The checker flags older receipts missing the new module.
