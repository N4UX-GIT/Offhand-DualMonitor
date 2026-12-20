# Offhand community review, 20 December 2026

## CurseForge

**The Decursive report exposed a defect in candidate 87.** The working copy
includes a fix and a passing Lua regression. Live verification is still pending.
The other reports concern performance, a crash, Retail item use, mixed display
color modes and existing layout options.

The review covered 4–20 December UTC, including the date of the
[previous review](ISSUES.md#december-4-review-of-curseforge-comments-since-beta-47).
Two passes checked all 17 [public comment pages](https://www.curseforge.com/wow/addons/offhand/comments),
nested replies and edit dates. The [first page](https://www.curseforge.com/api/v1/mods/1696140/comments?page=0)
contained all 15 entries in the period, eight posts and seven replies.
No earlier post had a new edit. The [next page after the last](https://www.curseforge.com/api/v1/mods/1696140/comments?page=17)
was empty. CurseForge displayed 337 comments. The API returned 338 distinct
IDs, including two with different status codes outside the review period.
The discrepancy did not affect the 15 entries reviewed here.

### Decursive tooltip error — fixed in the working copy, live check pending

The [20 December report](https://www.curseforge.com/wow/addons/offhand/comments#c100157006)
traces a hover over the Decursive debuff frame corner to Offhand's LibQTip
acquisition hook. Candidate 87 called `HookScript` on the tooltip itself.
LibQTip-1.0 minor 49 reports that call to the error handler even when the
caller uses `pcall`.

The updated [LibQTip bridge](../Bridges/LibQTip/Bridge.lua) observes the
tooltip's permanent `scrollFrame` child when the root overrides `HookScript`.
It checks the child's parent and native hook method before subscribing.
The [Lua regression](../tests/bridge-libqtip.lua) passed for a missing child,
the first hover and reuse of the same tooltip. It checks for one observer,
two placement requests and no call to the restricted method.

For live acceptance, hover the Decursive corner repeatedly near the Mainhand
edge, dismiss and reopen the tooltip, then repeat after a UI reload. Check
the error log, tooltip content and placement on both sides of the seam.
The [candidate 88 restart and bag tests](HUD-RECOVERY-88.md) covered the
updated package. Decursive was unavailable in the test client.

### Open reports

| Report | Evidence and next check |
| --- | --- |
| [19 December, frame rate fell from over 100 to 40 FPS](https://www.curseforge.com/wow/addons/offhand/comments#c100155668) | A new report of a known symptom. The [Forever performance study](PERFORMANCE-FOREVER-RENDERING-20261211.md) measured a sustained loss that varied with client geometry and render scale. The [DPP setup improvements](FRESH-HUD-LIVE.md) reduced temporary pauses. The reporter's cause is unknown. Compare the same scene maximized and spanned, recording client size, render scale, active addons and frame times after settling. |
| [11 December, crash after an update](https://www.curseforge.com/wow/addons/offhand/comments#c100109125) | The [14 December reply](https://www.curseforge.com/wow/addons/offhand/comments#c100122084) requested the triggering action and Companion display diagnostics. No further public details were visible. The affected build, crash signature and reproduction steps remain unknown. |
| [4 December, housing décor blocked](https://www.curseforge.com/wow/addons/offhand/comments#c100065537) and [earlier consumables report](https://www.curseforge.com/wow/addons/offhand/comments#c100060647) | A [4 December reply](https://www.curseforge.com/wow/addons/offhand/comments#c100066392) confirmed failed bag right-clicks. On 5 December, users described an [action bar workaround](https://www.curseforge.com/wow/addons/offhand/comments#c100067540) and [affected potions and oils](https://www.curseforge.com/wow/addons/offhand/comments#c100072795). The [Retail replay](ISSUES.md#retail-bag-right-click-replay) checked click dispatch. Live Retail verification still needs the item ID, bag provider and mode, build, first taint entry and blocked-action stack before and after reopening the bag. |

### Display and layout questions

| Report | Current behavior |
| --- | --- |
| [14 December, separate single and spanned layouts](https://www.curseforge.com/wow/addons/offhand/comments#c100125300) · [16 December follow-up](https://www.curseforge.com/wow/addons/offhand/comments#c100138399) | [Linked HUD copies](EDIT-MODE-LIBRARY.md#switching-between-one-screen-and-two) support different anchors and optional panel presets. Apply the matching copy after Restore Window or Span WoW Now, then reload if prompted before editing. Editing one Blizzard layout at both sizes changes both views. A fully automatic one-click switch remains outside this workflow. |
| [14 December, mixed HDR and SDR distortion](https://www.curseforge.com/wow/addons/offhand/comments#c100124628) · [16 December community reply](https://www.curseforge.com/wow/addons/offhand/comments#c100137501) | Known limitation. [Companion display troubleshooting](../Companion/Source/Program.cs#L803-L809) detects mixed modes and suggests comparing game HDR settings first, then Windows HDR. Companion cannot correct color output. No reporter confirmation followed. |
| [9 December, vertically stacked landscape displays](https://www.curseforge.com/wow/addons/offhand/comments#c100093490) · [12 December user confirmation](https://www.curseforge.com/wow/addons/offhand/comments#c100114155) | [Stacked displays are supported](../README.md). The reply confirms one user's setup. It does not establish coverage across all combinations of display heights and scaling. |
| [5 December, adding a third display](https://www.curseforge.com/wow/addons/offhand/comments#c100069746) | Standard mode selects two displays. In Windows Companion, choose **Advanced > Workspace layout > Custom areas on separate monitors** for [one game monitor and up to three workspaces](../Companion/Source/Program.cs#L2684). The [three-display test](HUD-RECOVERY-88.md) exercised two workspaces with Character and Edit Mode. |

## Discord

Read-only review of recent visible Offhand General, Support, Testing,
addon compatibility and bug forum activity, followed by a check of the
live results and previous issue notes. Discord links require server access.
This review did not enumerate every archived thread, private conversation
or platform-specific testing channel. No messages were sent.

| Report | Decision and next evidence |
| --- | --- |
| [20 December, unreachable boss container](https://discord.com/channels/1491522138371391691/1551335553449066526/1584098574499582058) | **Partial fix in 88.** A zero-sized boss container no longer raises a spurious warning. The warning for a visible frame mentions clipping and display boundaries. The [regression](../tests/encounter-recovery.lua) covers both. A real boss preview fit on the center monitor with the corresponding Offhand HUD. Check the reporter’s actual layout and a live encounter before closing. |
| [19 December, map shifts on reload, resizing or changing characters](https://discord.com/channels/1491522138371391691/1551335554787057694/1583924256897765567) | **Related OpenMap defect fixed.** A stale Mainhand marker could prevent workspace recovery. In 88 the expanded and collapsed map survived reload and the expanded map survived restart. The exact map provider, character swap and possible MoveAny interaction are unconfirmed. Keep open. |
| [17 December, Character returns from left workspace and missing left label](https://discord.com/channels/1491522138371391691/1551335553449066526/1583236894282485823) | **Width fallback reproduced.** The 757 px window plus 77 px of tabs exceeds 800 px. With 12 UI units of margin on each side at 1.2 scale the minimum is about 863 px. An explicit Character scale of 90% is a possible workaround to test. Both 1000 px regions persisted through reload on three displays. Get the original region sizes and panel scale. Label visibility and chat movement remain separate follow-ups. |
| [17 December, general layout difficulty](https://discord.com/channels/1491522138371391691/1551335553449066526/1583130326962667651) | **Needs details.** Obtain the active layout, Mainhand side, UI scale and Edit Mode screenshot before linking it to the above behavior. |
| [18 December, gamepad focus](https://discord.com/channels/1491522138371391691/1551335553449066526/1583526993973092594) and [window dismissal](https://discord.com/channels/1491522138371391691/1551335553449066526/1583531088633139423) | **Open.** Unfocus helped but dismissal remained inconsistent for the map and backpack until another panel opened. Test a native controller and panel focus alongside Professions and Talents. Keyboard keep-open checks cover a different path. |
| [18 December, JTS quest tracker](https://discord.com/channels/1491522138371391691/1551335554787057694/1583336631312719937) | **Compatibility request.** Identify the addon's frame owner and drag contract before claiming support. No JTS live test here. |
| [16 December, Deeprun Tram span loss](https://discord.com/channels/1491522138371391691/1551335554787057694/1582599213416448031) and [execution timeout follow-up](https://discord.com/channels/1491522138371391691/1551335554787057694/1582907317874331760) | **Open.** Capture client display changes during an instance transition and the first timeout stack. The stationary resize checks and DPP solver costs do not establish the cause. |
| [16 December, readable items on right-click](https://discord.com/channels/1491522138371391691/1551335554787057694/1582869589774176292) | **Open.** Reproduce with the same item, client and bag provider. Keep separate from successful backpack opening and persistence. |

The bug forum also surfaced controller reticle centering, native combat text with unequal heights, EllesmereUI hunter target data, vendor exit and vertically stacked layouts. Only the last has direct stacked-display confirmation in the reviewed CurseForge thread. Keep the other behaviors unverified pending specific reproductions. The visible Testing channel ended with the November [platform directory](https://discord.com/channels/1491522138371391691/1551335556179427348/1575879310332395632).

## Group and loot prompts above Mainhand during combat

**Patched in RC4. Real combat and reporter confirmation remain open.**
The [support channel](https://discord.com/channels/1491522138371391691/1551335554787057694)
report at 16:08 and 16:16 described hearing an invitation while the buttons
appeared in the gap above Mainhand. The report also mentioned requests to join
and loot that binds on pickup. The follow-up requested diagnostics. The last
visible reply anticipated a fix. There was no reporter retest or confirmation
of the client build, exact dialog or monitor geometry.

Forever 1.60.1.71542 places its [native popup stack](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_StaticPopup/StaticPopup.lua#L896-L955)
relative to the entire window. RC2 already moved eligible direct invites in
combat. It waited until combat ended for four related prompts. A rejected
placement could also prevent a later invite on a different frame from moving
during that fight.

The change keeps the stock inset on Mainhand and preserves the links between
dialogs when Blizzard reorders them. A rejected move suppresses retries on
that root for the rest of combat. Blizzard still handles the buttons, dialog
data, timeouts and dismissal. Automatic redirection must be enabled. Protected,
restricted, secret, user-placed and unrecognized anchors do not qualify.

### Offline comparison

The replay ran the pinned Blizzard stack code with simulated frames, permissions,
combat and timers. Each case was checked at show, after the first update, after
a second dialog appeared and after combat. The 3000 × 1920 simulated window had a
bottom-aligned 1920 × 1080 Mainhand and a 1080 × 1920 workspace on either side.
At unit scale the stock top anchor was (1500, 1785), above the game. The corrected
points were (960, 945) with Mainhand left and (2040, 945) with Mainhand right.

| Dialog | RC2 during combat | Patched during combat |
| --- | --- | --- |
| Direct party invite | Mainhand when eligible | Mainhand when eligible |
| Request or suggestion to join | Gap | Mainhand |
| Role selection invite | Gap | Mainhand |
| Bind on pickup | Gap | Mainhand |
| Confirm loot roll | Gap | Mainhand |
| Quest acceptance, separate control | Gap | Gap |

All six reached Mainhand after combat if still open. The
[regression suite](../tests/forever-native-dialogs.lua) also covers different
scales, expired dialogs, failed writes, a change of root during combat, custom
anchors, disabled redirection and single-screen operation.

### Remaining checks

On a spanned client, have a player receive a real invitation and a request to
join during combat. Check that both buttons are visible immediately and that
the native response works. Repeat for role selection and both loot prompts
with an expendable item, including cancellation, expiration where applicable
and a second open dialog. Check for blocked actions, Lua errors and taint.
No response or item action was automated. The [RC4 release pass](BETA54-RC4.md)
included the patch, two out-of-combat neutral popup measurements and a full
client restart. Both measurements placed the popup at Mainhand's horizontal
center. They cannot establish visibility or button behavior during combat.

## Beta 54 RC4 follow-up

The release pass caught an additional persistence issue. Closing Group Finder
with I left its saved open flag set on RC3. On RC4, the keyboard shortcut
and the close button both kept Group Finder closed across reload. Switching
tabs preserved its open state. Shift+P also kept Collections closed across
reload. The [RC4 report](BETA54-RC4.md) records the live scope and limitations.

## Beta 54 RC2 follow-up

The [RC2 report](BETA54-RC.md) covers the default UI after disabling DPP, the DPP chat timing improvement and two live Forever release checks. The Baganator handoff and full workspace restart passed with the tested ZIP. OpenMap, Character and the detached Chattynator window returned to their saved positions on the same character. These runs leave the separate controller, Retail, MoveAny and character-switch reports open. The Decursive fix has regression coverage only.

The [resize control](BETA54-RC.md#isolating-the-resize-pause) reproduced a D3D12 device recovery after opening Collections with Offhand disabled. Closing the journal using its X and reloading before resizing avoided the local pause. This does not establish a cause for sustained frame loss, a crash or the Deeprun Tram timeout. No reporter confirmation or public response is implied.

## Candidate 97 follow-up

The [latest live pass](HUD-RECOVERY-97.md) reproduced the return from DPP to Blizzard with the refresh prompt open. The player and chat stayed on Mainhand. Personal resources and external defensives also stayed there through direct selection of Modern and Edit Mode. The default automatic redirection option was enabled. The separate resize timing observation remains open.

OpenMap 0.8.19.2 retained the expected map dimensions on reload with each value of `widenForLog`. The expanded map also matched after a full restart on the same character. A character change, MoveAny and the original reporter's setup still need separate evidence.

## Candidate 96 follow-up

The [live verification report](HUD-RECOVERY-96.md) covers the DPP cooldowns, the return to Blizzard after disabling DPP, and the Character panel's fit guidance. The reduced-width Character case was simulated. Confirmation from the reporter is still open. An unusually long resize was observed locally and does not establish the cause of sustained low FPS.

### Controller Back

The following describes the current behavior outside combat, based on the code and simulations. Hardware verification remains open.

On Forever, controller B returns you to gameplay and leaves the focused Offhand map or backpack open. To let Blizzard handle B again, open **/offhand → Map & windows → Escape & reopening** and clear **Keep Panels in Offhand Monitor on ESC (Independent Panels)**. This also disables automatic reopening of supported workspace panels after reload. You can keep a separate focus button under **Game HUD → Controller controls**. The map and bag keep-open settings affect keyboard shortcuts.
