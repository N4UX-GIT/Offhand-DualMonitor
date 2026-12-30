# Critical: inaccessible group loot and lower-void popup recovery

## Reporter and scope

Reporter Maillawww confirmed the issue occurs on a legacy Wrath private-server client (original 3.3.5a family; confirm actual build in live diagnostics). After applying an Offhand span, Need/Greed/Pass is inaccessible. Restoring the large game window exposes a stock loot row far below the rendered mainhand viewport. The configurator's Group Loot Roll Reposition and Reset do not recover it. The screenshot shows a top-aligned playable rectangle and a large lower padded void. Treat this as critical because timed loot choices are lost.

Base: `55d9e454a70bc5b096c3c3a6a6104cb567a4170f` (main at investigation). The original report showed 2.1.6 Beta 49; the base was also reproduced with legacy fixtures. Two related but distinct failures:

1. Offhand's group-loot mover previously required `GroupLootContainer` and `GroupLootContainer_Update`, which do not exist in the original Wrath FrameXML. Diagnostics could show four existing numbered rows but a missing presenter, so Reposition was unavailable and Reset could misleadingly return success.
2. Generic upper-void recovery tested `top > gameTop + 2` only. An otherwise eligible popup below `gameBottom` remained in the padded void. This is a shared geometry failure, not unique to Wrath.

## Source evidence

The reviewed archived original 3.3.5a interface files (not executed or bundled):
- [LootFrame.xml](https://github.com/wowgaming/3.3.5-interface-files/blob/main/LootFrame.xml), blob `c6116030e5a6f8ab09f4437b0de68728544ec86b`, lines 253–256 and 516–550: four pre-created 253x84 rows. Row 1 is BOTTOM to UIParent BOTTOM (0,60); rows 2–4 are BOTTOM to the preceding row TOP (0,15).
- [LootFrame.lua](https://github.com/wowgaming/3.3.5-interface-files/blob/main/LootFrame.lua), blob `28fe1b491a6ae1e8355f246f412a4a550286a1c5`: the native row Show/Hide callbacks call AlertFrame_FixAnchors; the allocator operates on the four numbered slots.
- [AlertFrames.lua](https://github.com/wowgaming/3.3.5-interface-files/blob/main/AlertFrames.lua), blob `9a744c7b5e6d13b3f73737b6fb4010b18f0da587`: the alert refresh reanchors dependent achievement/dungeon alerts, not the loot rows themselves.

Local shared knowledge path `D:/Tools/Code/N4UXADDONS/wow-addon-knowledge` was unavailable in this environment. Use it in the project workspace before any further API/taint claim and record source-backed findings there.

## Candidate behavior

- Select legacy static rows only when Offhand detects original Wrath and no modern group-loot container is present. Keep the modern container/pool mover intact.
- Prepare a reversible post-hook on the native alert refresh; support positioning before the first visible roll, sparse/reused slots, normalized saved placement, upward/downward stacks, scale conversion, and preview/reset.
- Move only validated, single-anchor, nonprotected stock rows or rows still owned by this adapter. Verify each anchor, yield to custom/unsafe placements, and restore original anchors on disable/unspan/hidden row or failed placement. Never show/hide live rolls, replace roll scripts, call roll actions, edit roll IDs/timers, or assume modern protected methods are available on Wrath.
- Exclude numbered loot roots and Offhand's preview from generic rescue; exclude loot rows from Canvas draggable panels; diagnostics identify the selected presenter, preparation, moved rows and conflicts.
- Apply the vertical-void detection symmetrically using top and bottom in UIParent units with the existing 2-unit tolerance. Respect real workspace regions, ownership/bridge rules, combat, protection, restricted/secret geometry, native Edit Mode, user placement, single-anchor geometry and gamepad exclusions. Avoid repeated writes for already-centered oversized popups. This does not add horizontal-void recovery.

## Regression evidence (synthetic only)

Executed actual Offhand modules via LuaTeX Lua 5.3 with Lua 5.1 compatibility shims in a partial checkout of the base and candidate. No WoW client/runtime or Windows Companion available.

| Check | Result |
|---|---|
| New fixture: original Wrath lifecycle/ownership, preview/drag/reset, scale/stack, conflict/release and combat mocks | Pass |
| New fixture: Retail, Forever, modern Classic vertical void/physical workspace/ownership | Pass on all 3 |
| Negative control on untouched base, legacy mode | Fails at legacy preview unavailable |
| Negative control on untouched base, modern mode | Fails at LowerVoid was not rescued |
| Existing party-editmode-and-void-rescue, hud-transient-policy, diagnostic-output, retail-transient-ownership Lua suites | Pass |
| Python compatibility checker unit suite | 18/18 pass |
| git diff --check | Pass |
| python scripts/check-compatibility.py | Blocked in partial source checkout (missing Bindings.xml); rerun in full checkout |

The mock cannot prove native clicks, row lifetime, protected state, combat/taint safety or third-party private-server variations. The fixture is an additive suite, not live evidence.

## Required full-checkout and live QA before release

Run in the actual Offhand project using its local Lua and documented tooling:

```sh
lua tests/legacy-loot-and-vertical-void.lua
lua tests/party-editmode-and-void-rescue.lua
lua tests/hud-transient-policy.lua
lua tests/diagnostic-output.lua
lua tests/retail-transient-ownership.lua
python -m unittest discover -s tests -p test_compatibility_check.py
python scripts/check-compatibility.py
```

Use AGENTS.md and docs/COMPATIBILITY.md, verify the installed addon fingerprint with the checker and record the exact client, build, addon version, span topology, scale, enabled addons, and before/after diagnostics. Do not regenerate evidence hashes to imply a live pass.

- **Wrath 3.3.5a / 12340 (verify reporter build):** reproduce the reported top-aligned 1920x1080 + 1920x1080 layout with empty lower canvas, open real loot rolls in a party/raid (including first-ever roll in combat). Confirm all actual clickable choices, timer/expiry, multiple and sparse rolls, need/greed/pass/disenchant if available, native row reuse, UI scale, drag/Reset before first roll and while a roll is visible, saved placement after reload, both stack directions, span restore/reapply and seam redirect toggle. Test native achievement and dungeon alerts arriving alongside loot in both stack directions. For DOWN, confirm the first achievement alert and standalone dungeon alert attach above the top roll when multiple rolls are visible. Confirm the dungeon alert still follows the achievement stack when both show, including after an achievement expires. Repeat with reporter's other addons, and verify placement yields to genuine custom loot movers and protected rows.
- **Retail, Forever, modern Classic builds supported by the checkout:** actual group loot, unchanged modern container/pool path, first roll in combat, preview/reset/reload, stack direction, ownership, no secure-action errors or blocked gameplay. Verify original delete-item popup, other native/generic dialogs, upper and lower void; legitimate workspace above/below game and multi-region gaps; game side/scale boundary; actual protected, multi-anchor, user-placed, Edit Mode and addon-owned panels; gamepad and combat restrictions. Confirm no anchor churn or unexpected panel movement.
- **Release gate:** capture diagnostics including presenter, row mover status and slot rects; collect reporter acceptance separately. Run repository compatibility/release checks in the full checkout; no release or merge until actual target-client checks are completed.

## Full-checkout review and local preflight

Reviewed exact PR head `0df99993cd106c20d00a5bd668b319f98362e567` in a detached worktree. Re-ran the negative controls against an isolated checkout of the specified base. The original working tree has unrelated changes and was left in place.

### Source and simulation

- The shared knowledge project was accessible for this review. Its [historical Wrath source](https://github.com/tekkub/wow-ui-source/tree/c4e0255fc574598428ee1c25f160ab949798bc98/FrameXML) confirms the four numbered rows and the native alert dependency. Fresh reads of the archived `LootFrame.lua`, `LootFrame.xml`, and `AlertFrames.lua` match the blob hashes above. The exact-build knowledge lookup for `original-wrath / 12340` returned unknown. Warmane's extracted FrameXML and in-game diagnostics remain outstanding.
- **DOWN stacking overlap in the original candidate.** At scale 1 two stock loot rows are 84 units tall with a 15-unit gap. The higher-numbered row is physically lower in DOWN mode. Stock `AlertFrames.lua` puts the first achievement alert 10 units above that lower row, and puts the dungeon alert there too when there is no shown achievement. Using actual candidate row placements in the existing Lua fixture and the stock XML dimensions, the 300×88 achievement alert overlaps the preceding 253×84 loot row by 83 units vertically. The 336×80 standalone dungeon alert overlaps it by 75 units. When both alerts show, the dungeon alert stacks above the achievement alert and the achievement overlap remains. The corresponding UP case has no intersection with the preceding roll. This demonstrates rectangle intersection. Live drawing order, hit testing and Warmane behavior remain open. Exercise alerts with UP placement near the top edge as well, where alerts can extend beyond the rows' fit bounds.
- Wrath's stock `DELETE_ITEM` and `DELETE_GOOD_ITEM` use the StaticPopup dialogs. Retail and Forever route their pooled `StaticPopup1`–`4` through dedicated stack placement and exclude them from generic rescue. A generic lower-void mock therefore cannot establish that delete confirmation and cancellation work. Verify with a disposable item and cancel the dialog, including the typed-confirmation variant when available.
- Full checker passed with Lua 5.1 across 6 manifests, 285 runtime Lua files and all 299 Lua suites, including `legacy-loot-and-vertical-void.lua`. All 18 Python checker tests passed. `git diff --check` passed. The base still fails at `legacy preview unavailable` and `LowerVoid was not rescued`.
- The checker requires fresh Forever evidence for **backpack release** and **workspace restart**. Prior receipts are for 1.60.1.71542. The installed OpenMap v0.8.19.2 matches the provider named by the prior receipt. The shared knowledge scan for 1.60.1.71619 also flags FlareUI's shared `AlertFrame`, `GroupLootContainer` and `UIWidgetTopCenterContainerFrame`. Repeat real loot, notifications and objective placement with the stock UI and with FlareUI where installed. The scan reported other provider updates and partial source comparisons. Those reports carry no live verification.

### Installed preflight and live status

The executable versions below were read from disk. The repository checker compared each existing Offhand install with the candidate. All five differed in both `Core/HUDTransientFrames.lua` and `Core/SeamRedirect.lua`. The counts include every path the checker lists, including missing paths. Candidate deployment and in-game build verification did not occur.

| Local executable | File version | Checker differences |
|---|---|---:|
| Ascension (CoA) | 3.3.5.12340 | 214 |
| Retail | 12.1.7.71586 | 286 |
| Forever | 1.60.1.71619 | 36 |
| Classic Anniversary | 2.5.6.71321 | 286 |
| Classic Era | 1.15.9.71313 | 287 |

Desktop preflight saw a 2560×1440 primary landscape display, a 2560×1440 landscape display to its left, and a 1440×2560 portrait display to its right with its top 1120 pixels above the primary. This is host geometry. The active span, display DPI, in-game scale and reporter topology still need live capture.

The reporter's server was identified as **Warmane**. Neither the reporter's in-game build nor their realm was confirmed, and the user has no Warmane client installed. The local Ascension build is a separate client. The user identified **Nog Tester** for testing and currently has no live example that generates a loot roll. No client was started, no installed addon was replaced, and the shared desktop reservation was released after preflight. The requested actual rolls, combat and controller behavior, in-game diagnostics, taint logs, native alert interaction, and reporter acceptance remain pending. Keep the PR draft and release blocked.

### DOWN stacking follow-up

The legacy presenter now redirects a stock direct-to-loot alert anchor to the physically highest roll in a multi-roll DOWN stack. Later achievements and a dungeon alert attached to an achievement keep their native links. The adapter applies the existing protection, single-anchor and ownership checks. UP, one remaining roll, disable and unspan return still-owned alerts to native placement. Alert movement failures leave loot movement independent. Modern clients use their existing presenter.

The Lua 5.1 regression models the original alert dimensions and dependency chain. It exercises standalone dungeon alerts, simultaneous achievement and dungeon alerts, the hidden first achievement root, sparse loot slots, native restoration, a protected alert and a custom anchor. The fixture measures clearance above the roll stack. Each alert assertion independently fails on the original PR head. Live Warmane drawing order, hit testing, taint and high placements near the top viewport edge remain part of the release gate.
