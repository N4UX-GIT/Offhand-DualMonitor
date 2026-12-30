# Handling addon updates on Forever

## Findings and design

The [QA7d investigation](audits/forever-reload-1227/qa7d-release.md) measured 520 pixels of overlap after Chattynator 250 → 251. Publisher files 10366901 and 10688436 have identical API/Main.lua and Display/Main.lua after newline normalization. Display/Main.lua saves a window's point and dimensions on resize. We can adjust a native clamp without writing either value. A new release number alone should never disable that option.

EllesmereUI files 10637894 and 10675455 show the opposite risk. Between 10.2.5 and 10.2.6 Unlock Mode added handling for explicit chat screen points on discard. A saved center choice can look exactly like a wizard default. Never infer permission from coordinates alone. [EllesmereUI's plugin API](https://github.com/EllesmereGaming/EllesmereUI/blob/main/PLUGINS_API.md) versions public capabilities separately. Existing Offhand integrations also depend on private registrations, callbacks and linked positions, outside the scope of a [public semantic version contract](https://semver.org/).

Use [feature detection](https://developer.mozilla.org/en-US/docs/Learn_web_development/Extensions/Testing/Feature_detection) for reversible operations. Validate ownership, methods, user intent and current geometry together. Revalidate on the existing refresh cycle, release only adjustments we still own, and retry when the provider is ready. Do not remember permissions by version alone. For operations that can write a profile, move a chain, identify anonymous widgets or change saved anchors, require a feature-specific review. Keep existing safety guards for combat, input, Edit Mode, handoff and logout.

## Implementation plan

| Step | Recommended model and effort | Reason | Dependency | Acceptance check |
| --- | --- | --- | --- | --- |
| 1. Compare installed and archived sources by feature | Sol Medium | Distinguish harmless rebuilds from changed semantics | Forever 1.60.1.71619 and the QA7d baseline | Identify affected files on real upgrade pairs and a same-version edit |
| 2. Challenge write boundaries | Astra High | A transient point can become a persistent edit | Step 1 | Review consent, unknown versions, mixed modules and cleanup independently |
| 3. Change the two affected bridges | Sol Medium | Keep checks beside the code that owns each operation | Steps 1–2 | A compatible unseen Chattynator can use approved Gamepad insets. Named, registered visual defaults can survive a compatible EllesmereUI update. Unsafe features remain restricted |
| 4. Automate update triage | Sol Medium | Give maintainers a focused list of changed dependencies and retests | Step 1 | Compare local sources without executing them, distinguish source and metadata drift, report partial installs, and fail a strict check on drift |
| 5. Validate and stage privately | Sol Medium | Separate source replays, simulated changes and real interactions | Steps 3–4 | Run Lua, checker, bridge audit and publisher replays. Compare installed files. Record the live scopes actually exercised, preserve profiles and remove test-only files |

## Review rules

* Chattynator Gamepad fit requires the primary window, a nonempty profile and approval for this placement. On an unfamiliar version require the known handler and child relationships. Leave zone serialization, point changes, local scaling and provider recovery on reviewed paths.
* EllesmereUI named defaults require consistent module identity, existing named frames, known default and live points, and no links or explicit position. Keep chat, linked bars, captured rows, private hooks and anonymous frames on reviewed module sets. Evaluate the core and the particular module together. Keep transfer and profile editing on their previous separate reviews.
* Maintain a source inventory per feature. File changes request inspection. Metadata changes request a version review. Neither grants write permission. Before advancing a baseline review additions, deletions and relevant diffs, replay the installed provider and exercise the affected paths in the target client. Keep release receipts separate.
* For other bridges, prioritize high-impact failures found by the same comparison. Reuse the ownership and cleanup tests before promoting any operation to version-independent behavior. Do not relax editor, save or import paths from the results of a visual-only test.

## Chat startup checks

Record the primary frame at world entry, loading screen dismissal, and each of the first updates. Include enough time to catch the deferred EllesmereUI saved-position pass. A steady final screenshot can miss a one-update return to the old point. Check keyboard reload, Gamepad reload, mode return, both workspace sides and the single window. Log coordinates and scale only. A geometry trace cannot show which updates reached a physical display.

Replay a reviewed Chattynator keyboard zone only on the first entry with an exact Companion rectangle. Leave other panels on their ordinary display timer. For EllesmereUI check the wizard point, module versions, independent ownership, hidden state, custom screen point, sizing and pending edits before fitting chat. Recheck after the provider positions its panels and completes its deferred saved-position pass. Stop early correction after the second update, even when the provider is unavailable.

## Checking an update

The regular compatibility command automatically compares tracked local providers when the installed Offhand path is under `_forever_/Interface/AddOns`. The JSON report has a `provider_updates` section. For an offline copy, pass the AddOns directory to the standalone tool. The scan never loads provider code.

```powershell
$addons = "C:/Games/World of Warcraft/_forever_/Interface/AddOns"
python scripts/bridge_updates.py $addons --strict
python scripts/check-compatibility.py --installed "$addons/Offhand" --report dist/compatibility.json
```

Use `--candidate-id` with the installed private build. Add `--require-unchanged-providers` to make unexpected changes fail the installed check. A missing optional addon is listed as absent. A missing required core, mixed suite, new tracked module, malformed metadata or changed files requires review. The strict check also fails an empty scan. The normal check reports changes without blocking the investigation. The existing release check remains independent.

The [source inventory](bridge-sources.json) records the observed versions and grouped SHA-256 digests of Lua, XML and TOC files under the tracked folders. It includes files for inactive clients. A digest change can come from a comment or an unused file. Compare the relevant files before deciding what to change. The scanner normalizes newline encoding, a UTF-8 BOM and the primary manifest's version line. It includes file paths, load order and other manifest fields. No provider source, profile or chat content is stored. A matching inventory establishes only source identity.

For an update to a private integration, inspect the affected settings and callbacks, including cancellation, pending work and persistence. Use the real provider version in replays. In the combined Forever QA checkout run the relevant commands below, then check the live return to a single display and both Mainhand orientations. Track skipped cases separately.

```powershell
python scripts/check-zone-providers.py --installed-addons $addons --replay
lua scripts/test-ellesmere-layouts.lua "$addons/EllesmereUI"
lua scripts/test-ellesmere-bridge.lua "$addons/EllesmereUI"
python scripts/audit-ellesmere-anchors.py $addons
python scripts/bridge_updates.py $addons --snapshot dist/provider-candidate.json
```

The zone provider check compares the latest stable file once per publisher project. A new file fails that check while tests for previously reviewed, digest-matched archives continue. Compare an installed addon against its own reviewed version. A publisher upgrade alone never authorizes executing new source.

The snapshot must be new and outside AddOns. Compare it with the checked-in inventory and adopt only the inspected entries. Record the test evidence separately. The optional full-suite anchor audit has its own baseline. A changed runtime source or ZIP still needs the applicable live release checks.

## Running the Help checks

Use `/offhand diag` for the same summary in chat. **Details** or `/offhand diag advanced` adds visible frame bounds. **Capture changes (10s)** or `/offhand diag capture` samples at quarter-second intervals while you reproduce a problem. Stay logged in until the report updates. Reloading clears the history. For a login issue, run the check after the HUD settles. Use `/offhand diag full` for the older extended output.

Open Offhand from its minimap icon. Choose **Help & recovery → Run diagnostics**. The report appears in the same tab. Choose **Select report** and press **Ctrl+C** on Windows or **Cmd+C** on macOS. Paste the text into a support conversation when you are ready. Nothing is uploaded. The report is in English so support can compare results across languages. The controls and guidance use the game locale.

Run the checks while the affected window is visible. After an update, compare a fresh report with the one from the failing session. No addon is enabled, no window is opened, no position is applied, and no profile is saved by the check.

| Result | How to read it |
| --- | --- |
| px from bottom left | Each rectangle gives x,y and width × height in client pixels. W1 is the first workspace. Unused area can come from aim alignment or unequal displays. The client display list alone cannot identify the desktop arrangement. |
| Measured | Visible frames inspected by supported checks. Other windows may exist. Checks pause during combat and Edit Mode. |
| Earlier | Recent changes in this UI session. Movement can be intentional. Observations are sampled, so brief flickers can be missed. |
| Map | The scale owner, Auto-Fit or fixed size and canvas zoom help distinguish window sizing from zooming into the map. |
| Titan and RestedXP | Inspect bar and arrow bounds against the display rectangles. A custom position can be valid anywhere inside a display. |
| Window, Companion, scale and Mainhand | The first rectangle uses UI coordinates. Window size, game x and width use physical pixels. A padded gamepad span can be wider than both displays together. Check an unexpected mismatch against Companion. |
| Registered and callbacks | Offhand counts registrations seen in the session. Some integrations provide only rules. The count can include unloaded providers. |
| Loaded | Recognized active modules and safe version strings. This excludes unrelated addons and can omit aliases. A question mark means unknown or unsuitable metadata. |
| Waiting | A saved rule refers to a window that has not been created. Open that window and rerun the check. Waiting alone is normal. |
| Check | The snapshot found a problem or a placement Offhand yielded to another mover. Reproduce the issue, then rerun. A successful operation clears its current failure. |
| Zero findings | No issue was found in the sampled geometry, registrations, methods, active failures or saved rules. Hidden windows, semantic changes and visual overlap can still need inspection. |

The report uses fixed categories and bounded lists. It leaves out chat messages, character names, saved frame names, raw exceptions and profile contents. It includes matched addon identifiers and versions. Review those before sharing. An omitted tail appears as `(+N)`. An incomplete check hides its previous report.

## Maintaining coverage

1. Add a folder under `Bridges` and register through [the shared API](ADDON-RESILIENCE.md). Load it in every manifest. Use a named owner, protected startup, a separate check per optional feature and the guarded placement helpers. Include a fixture for a changed module, a custom placement and recovery.
2. The local scanner discovers folder names, conventional literal aliases and known module families. Declare dynamically built names in `ALIASES` or add a tested family rule in [bridge_updates.py](../scripts/bridge_updates.py). The scan is offline. First-seen [observations](bridge-observations.json) detect future changes. The [reviewed inventory](bridge-sources.json) takes priority. Never use an observation to authorize writes.
3. The bridge audit checks registration, startup, ownership, manifest parity, placement sites and fixture references. Review exceptional writes individually. Check the generated diff before committing a refreshed [audit](BRIDGE-AUDIT.md). The update tests also insert a same-version source change into a synthetic module for every folder. A new bridge file that reads addon version metadata or uses a recognized version comparison requires explicit review. These source checks cannot infer intent from dynamic Lua.
4. Retain specific version checks for private chat and bag saves, HUD and profile transfers, legacy layout conversions, font ownership and version-dependent map behavior. Test a new provider's actual behavior before expanding those permissions. A missing method can resolve on the next normal call. Replacing a failed handler or frame allows an immediate retry through its usual checks.
5. For a public Forever project, review its project number and file ID and add them to [the publisher list](bridge-publishers.json). The [weekly workflow](../.github/workflows/bridge-updates.yml) checks the first 50 public files per mapped project, filtered to Forever stable releases. Only an explicit `includeBeta` also considers beta releases. A failed listing or no eligible file is unknown. Exit 1 means a changed file and exit 2 means an incomplete check. The workflow reads listing metadata only. It never downloads an addon or updates the baseline. Scheduling requires the workflow on the default branch.

```powershell
python scripts/audit-addon-bridges.py --check
python -m unittest discover -s tests -p test_bridge_audit.py
python -m unittest discover -s tests -p test_bridge_updates.py
python scripts/watch_bridge_updates.py
```
