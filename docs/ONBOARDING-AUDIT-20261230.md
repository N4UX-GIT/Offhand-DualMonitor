# Offhand onboarding audit and delivery plan

30 December 2026 · Product and engineering review · No changes to runtime behavior

**Let WoW guide setup, give Companion one job, and finish with a usable window on the second screen.** Keep every placement method and every calibration control. Ask for a decision only when it changes the outcome or protects the player's setup.

## Decision in brief

On a fresh Windows installation with two ordinary displays, Companion installed, Windowed mode verified and no current topology, the released in-game route through placement is

**Start setup → Use Companion → Already installed → Place WoW → Reload UI → Confirm and use this layout**

Proposed route

**Set up with Companion → Reload UI → Confirm and use this layout**

This replaces four early in-game actions with one. Both paths require switching to Companion to review displays and span before the reload. The counts exclude installation, desktop actions, conditional HUD work and opening the map. Already confirmed layouts can take a shorter route today. Do not advertise a universal three-click installation.

The most important change comes after those clicks. Give the player an immediate way to open the map where they wanted it, or choose another window. Keep setup complete even if the player prefers to skip the demonstration.

## What was audited

[Released source at 55d9e454](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/55d9e454a70bc5b096c3c3a6a6104cb567a4170f) matches the Beta 55 tag for UI, Core and Companion source. Windows Companion Program.cs matches the 2.1.9 Beta 9 tag. The active checkout is a modified Beta 49 QA branch. All source anchors below refer to the released baseline, audited in an isolated export. Check the current Companion candidate again at implementation time. The four public website pages reviewed matched the exported text.

Primary case is Windows and Forever 1.60.1. [Beta 55 release evidence](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/55d9e454/docs/BETA55-RELEASE.md) covers selected behavior on build 71542. The [November guide study](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/55d9e454/docs/GUIDE-ONBOARDING-UX-20261127.md) used an existing character on 71139. The shared search index reported stale, so I consulted the setup checkpoint note directly and used released code and tests for decisions.

This is a source and journey audit with simulations. No new live client, installer, performance or participant trials. [Positive Offhand feedback](https://www.reddit.com/r/wowforever/comments/1yuamk7/praise_for_offhand_addon/) and [players comparing alternatives](https://www.reddit.com/r/wowaddons/comments/1yvw9jo/wows_interface_on_your_other_screens_where_you/) both mention setup difficulty. They inform the research questions. There is no measured abandonment rate.

## Findings by stage

| Priority | Observed behavior and evidence | Decision |
| --- | --- | --- |
| High | [Homepage](https://offhandwow.com/index.html#setup) describes two parts followed by three stages. CurseForge supplies the addon, the Store supplies the utility, Complete includes both. Installation and placement choices recur in the guide. | Use one checklist from every entry. Distinguish what each download contains and offer an existing-install route. |
| Medium | [Companion guide](https://offhandwow.com/companion.html) and [in-game guide](https://offhandwow.com/in-game-setup.html) contain roughly 2,300 and 4,750 words including navigation and collapsed references. | Keep the reference material. Put the current task, picture and recovery link first. Keep risk and permission information accessible before download. |
| High | Core/Init.lua 1602–1631 opens eligible setup automatically. The website also asks players to type /offhand guide. Locales/enUS.lua 339 introduces terms, exceptions, backup, calibration and loading behavior together. | Explain the result first. Offer the command if the guide is missing. Surface warnings just before the relevant change. |
| High | UI/Onboarding.lua 763–864, 1234–1259 and 1385–1417. Already installed is self-report. A known Windowed state can still require Place WoW. A validated loaded layout already has a shortcut. | One recommended action for fresh eligible users. Put install help beside it. Respect deliberate alternatives and existing progress. |
| High | Companion/Source/Program.cs 7024–7034, 7091, 7939–7949 and 8740–8799. Two displays default on, primary preferred for play. An eligible first launch starts a skippable 13-card tour and suspends polling. Seven cards follow the in-game finish instruction. | Start on the working display preview. Keep the full tour under Help. Preserve the confirmation and 20-second trial. |
| High | UI/Onboarding.lua 788–810, 930–954 and 1044–1071. Companion placement acknowledgement and reload are already combined. The geometry preview can precede activation. | Keep that shortcut and explicit review. Explain temporary distortion before leaving WoW and the expected return action in both apps. |
| High | Core/EditModeLibrary.lua 110–165 stages an original only for eligible single-screen, readable, empty-library cases. UI/Wizard.lua 1202–1336 has provider, capacity, reuse, transfer and deferral branches. | Show the true backup state, affected profile and reason for any further reload. Window restoration alone cannot restore every HUD. |
| High | UI/Wizard.lua 83–134 and 1156–1208. Setup completes before the map is placed. First-calibration scanner users are told to drag the map but offered discovery and Done. | Match the primary action to the promised result. Keep discovery and Done available. |
| Medium | Core/CharacterSetup.lua, Core/Config.lua 912–953 and UI/Onboarding.lua 739–751, 1533–1607 distinguish account setup, character HUD, pause, restart and recovery. | Make Resume, Fix this layout and Return to one screen distinct. A new character should not repeat verified desk setup. |

## Proposed screens and rules

### 1. Download and enter the world

Give the homepage, CurseForge, README, Complete instructions, Store description and Companion Help the same order. Show **Install Offhand in WoW** and **Get Windows Companion** together for Windows users. Explain that Companion places the window and is optional. Provide direct links to the packages, including a clear “Already have both? Enter the world” path. Keep portable and checksum information, manual ZIP recovery, Linux guidance, macOS, FancyZones and manual placement accessible. Separate update instructions from first install.

If Companion opens first, show “Enter the world with Offhand enabled. Start setup in WoW before moving the window.” Offer an addon link, client-folder instructions and a manual check. A running game does not establish that the addon loaded or that a HUD was captured. Defer a bundled automatic installer until evidence shows package acquisition remains a substantial problem.

### 2. Start inside WoW

> **Keep playing here. Put your map on the other screen.**
>
> Use Companion to position WoW across your displays. You can return to one screen later.
>
> **Set up with Companion** · Other ways to set up · Pause
>
> Need the Windows app? Get Companion

Show Game and Workspace with Mainhand and Offhand underneath. Mark example arrangements as illustrations until real geometry is known. Before spanning, show one accurate status such as “Original HUD captured for this setup” or “Make a copy of your current HUD before continuing.” Only say “One-screen layout saved and linked” after verifying the link. Identify separate addon profiles that need their own backup.

Implement this as a presentation change over existing transitions. Resolve the next task from current state and revalidate it again on click.

1. Honor explicit suppression, combat, cinematics, reserved input, pending recovery and the furthest valid checkpoint. Do not convert a deliberate pause or completed setup into a fresh welcome.
2. Respect existing methods, platform restrictions and legacy exceptions. Windows Companion is recommended only where supported. Keep Back, Adjust, Other ways and Resume available.
3. Run the existing method side effects and pre-span CaptureSetup even when skipping pages. Preserve stored page IDs including the current jump over page 5. Keep the download return path. Avoid new persisted flags.
4. Skip the mode page only when Windowed is known, settings closed and geometry stable. Otherwise show the current switch, uncertainty prompt or manual settings help. Never infer physical coverage from canvas width.
5. Preserve Core/SetupPlacement.lua signatures and reload readback. Reject a stale review after display, method or workspace changes. No new desktop communication protocol is required.

### 3. One desktop task

> **Where do you want to play?**
>
> [Game · Display 1] [Workspace · Display 2]
>
> **Span WoW Now** · Swap screens · Identify · Try for 20 seconds
>
> Other layouts · Help and full tour

Use saved identities first. Suggest the existing defaults only for two present, distinct displays and an unambiguous game window. Show the selected client. Keep confirmation, Restore Window and trial expiry. Keep polling active outside the optional tour. Avoid changing automatic span, tray behavior or monitoring settings. After successful placement, show “Return to WoW and click Reload UI.” On failure show the specific remedy instead.

Missing or mirrored monitors, three or more displays, multiple clients, saved custom areas, remote sessions or ultrawide splits retain the existing selector or editor as appropriate. Never substitute the primary display for a missing saved identity. Keep named plans, custom workspaces, diagnostics and language selection available.

### 4. Verify the split and finish applicable HUD work

Before spanning, explain “The game may look stretched until you return and reload.” On return show **Reload UI** or the manual /reload fallback. After reloading, label the proposed split and retain **Confirm and use this layout** and **Adjust alignment and scale**. Name the reason for each reload. The first reads placement. A later one may activate a HUD.

| Situation | Recommended path | Preserve |
| --- | --- | --- |
| No supported HUD editor | Continue to the workspace | Optional seam, alignment and scale |
| Matching usable HUD | Review and reuse the named layout | No duplicate creation or unsolicited refresh |
| Fresh native layout | Create a Mainhand copy with explicit approval | Source layout, preview, selection and defer |
| Library full or capture unavailable | Review existing choices or show copy instructions | No automatic deletion, overwrite or false backup assurance |
| DefaultUI++, EllesmereUI, DaylightUI or other owner | Provider-specific review with destination profile | Explicit import, activation check, inactive recovery, skip |
| Controller, Classic or legacy client | Capability-specific route | Focus, safe input, client exceptions and manual checks |
| Pending scale recovery | Show actual profile and scope | Preview timeout, current percentage and deferral |

### 5. End with a useful window

> **Your screens are set. Try the map.**
>
> **Open map on Offhand** · Choose another window · Done
>
> Change layout · Return to one screen

Replace the existing completion surface in place. Retain discovery, Edit Mode help and any deferred HUD reminder. Never require the map to complete setup. Do not move windows on login or reopen a dismissed prompt.

| Situation | Implementation |
| --- | --- |
| Forever, eligible compact Blizzard map | Reuse Core/ExpandedMap.lua 75–90 and UI/Options.lua 1702–1710. Recheck CanMoveCompact on click and use MoveCompact(true) only for the matching owner. |
| Supported OpenMap | Offer the registered provider action from Bridges/OpenMap/Init.lua 78–79. Say that it saves its position. Respect its fit and failure messages. |
| Existing placement or shared preset | Offer Show or Review. Avoid silent changes to saved positions, profile or other characters. |
| Another owner, maximized map, unavailable controls or combat | Give the appropriate owner settings, manual instruction or retry. Keep Done available. No surprise deferred move after combat. |
| Missing workspace or changed layout | Reopen placement review and preserve completed HUD work. |

**Do not wire the map button to ApplyStarter.** Core/WorkspaceRouting.lua 289–350 can create an active named preset and route both map and character. Keep that option behind its existing explicit review. Offer Undo only when previous visibility, placement, profile and ownership can reliably be restored. Otherwise disclose the change and offer existing controls.

Verify visibility, reachable title bar and bounds inside the usable workspace. When readback is unavailable, ask “Is the map on the right screen?” with a repair option. A click alone cannot prove success. Keep configuration completion, HUD deferral and observed first-window success separate.

### 6. Recovery and everyday use

| Player intent | Route |
| --- | --- |
| Resume | Minimap or /offhand guide returns to the last valid step. Explain that Pause prevents automatic reopening. |
| Swap displays | Identify and swap in Companion, then reapply and reload. Offer side adjustment for manual users. |
| Fix oversized or missing bars | Check pending reload, active HUD, provider profile and saved scale before suggesting recovery. Preserve explicit percentages. |
| Play on one screen tonight | Restore Window or undo manual placement. Offer the linked one-screen HUD where eligible. Explain separate provider steps and session auto-span behavior. Preserve the two-screen plan. |
| Permanently stop | Link the [return and uninstall checklist](https://offhandwow.com/support-uninstall.html). Restore while the controls remain available. Avoid destructive reset. |
| New character | Reuse verified desk geometry and review only that character’s HUD. Respect shared profiles and account preferences. |

## Implementation backlog

Each row is independently reviewable. Keep addon, website and Companion changes on their own release tracks. Update instructions for new controls only when the corresponding build ships.

| Order | Deliverable | Source and acceptance gate |
| --- | --- | --- |
| 0 | Establish baseline and fixture matrix | Run the study below on Beta 55. Record the extra steps caused by install, display selection, HUD and first map separately. Inventory automatic, manual and recovery routes before changing screens. |
| 1 | Align installation copy and fix the final action | Website/index.html, companion.html, in-game-setup.html, README and release copy. UI/Wizard.lua and locale catalogs. First release can link to the correct map controls where direct movement is unavailable. Done, discovery and provider help remain reachable. No new profile or character move from a map action. |
| 2 | Shorten the common in-game path | UI/Onboarding.lua, Core/SetupPlacement.lua tests, Core/EditModeLibrary.lua tests. Reduce the reference path from six actions to three. Every removed page must still perform its required validation, capture and resume work. Keep a fallback to the detailed path. |
| 3 | Replace the automatic tour with the live review | Companion/Source/Program.cs plus desktop tests and translations. First eligible launch reaches the display preview without tour navigation. Tour remains replayable. Validate trial timeout, cancellation, restore, wrong-client prevention and unchanged saved plans. |
| 4 | Consolidate HUD status, return and repair | UI/Wizard.lua, Core/CharacterSetup.lua, Core/EditModeLibrary.lua, UI/Options.lua and support pages. Verify named originals, copy scope, capacity, provider handoffs, shared scale, pause, relaunch and character swap. No unsupported one-click restore claim. |
| 5 | Validate and roll out | Test old Companion with new addon and vice versa. Keep existing method and wizard handlers available for rollback. Revert only the affected presentation change if an owner, placement or recovery regression appears. Do not invalidate saved progress or rewrite profiles. |

**Scope control.** Defer redesign of the geometry engine, changes to the persistence schema, automatic spanning on first run and a new installer. Revisit only if measured failures point there. Preserve keyboard controls, controller navigation, readable contrast, guide resizing, translated text expansion and action labels shared across Windows and WoW language settings.

## Verification plan

**23 focused Lua 5.1 simulations passed** from the isolated release export. Each can be rerun with `lua tests/<name>.lua` from the release root.

- Entry and presentation (10). first-launch-onboarding, ux-onboarding-audit, wizard-autoconfig, setup-placement, setup-visuals, setup-action-style, character-setup, minimap-setup-entry, center-guide, guide-addon-diagnostics.
- Geometry (5). manual-canvas, manual-window-coverage, manual-window-size, manual-calibration-stress, companion-topology.
- Ownership and recovery (8). edit-mode-library, hud-profile-transfer, suite-hud-editors, workspace-profiles, recovery, workspace-routing, forever-ellesmere-wizard, forever-layout-chat-handoff.

**Add tests before implementing.** Trace first launch to first panel with a recorded action list. Assert original capture occurs before span, no unsupported mode is skipped, stale signatures fail, closing and pausing differ, and no map action mutates unrelated state. Reproduce settings-open, reload unavailable, failure to write a checkpoint, changed owner between render and click, canceled transfer, combat transitions and repeated clicks. Add desktop tests for first run without the tutorial, tour dismissal and resumed polling. Check website links and the same button names in both language contexts.

**Live matrix for the implementation candidate**

| Scenario | Required observation |
| --- | --- |
| Fresh Forever, equal landscape screens, game on either side | Correct game center, usable map with reachable title bar, expected HUD, reload, cold restart and return to original setup |
| Mixed DPI and heights, portrait left, stacked, three screens, ultrawide and custom regions | No accidental display selection, clipped controls or panel in unused desktop space |
| Manual and FancyZones, unknown mode, macOS, supported Linux routes, Wrath and Classic variants | No Windows-only dead end, physical confirmation retained, manual reload works |
| Retail and Forever, keyboard and controller, full layout list, shared profiles and second character | No cross-character writes, unwanted profile switch or missing inputs. Native and provider layouts recover correctly |
| OpenMap, Blizzard map, conflicting map owner, HUD suites, in-combat interruption | Expected owner handles placement, no surprise moves, no taint or protected action regressions |
| Companion absent, older version, wrong client, stale topology, hotplug, monitor loss and interrupted reload | Clear next action, no invalid confirmation, existing plan survives and one-screen recovery remains possible |

Before live QA follow shared desktop ownership, reserve the desktop, compare the intended checkout against the actual installed path and preserve competing candidates. For implementation run `python scripts/check-compatibility.py`, `python -m unittest discover -s tests -p test_compatibility_check.py`, existing suites and applicable website and desktop checks. Run reviewed provider replays for OpenMap changes. Before release follow docs/COMPATIBILITY.md, including the combined Forever pass and fresh live evidence against the actual installed path and package. Simulations do not establish live safety.

### Measure success without telemetry

Use separate, desk-matched groups of ten first-time users on the baseline and candidate for a directional pilot. Include a mix of clean and customized HUDs. Use disposable or backed-up profiles. Do not teach the route. Give each participant the same tasks.

1. “Install Offhand and keep your character on the screen you play on.”
2. “Open a usable map on the other screen. Interact with it and return to play.”
3. “Close the game and return. Show where your map opens.”
4. “Play on one screen again with your original HUD, then return to two.”

Record the route, starting mode, helper interventions, wrong turns, application switches, reloads, first usable window, original HUD recovery and next-launch outcome. Record total time from download choice separately from elapsed time after entering the world with both components installed. Include reload waits in the latter. Count abandonment as a failed attempt and report failures alongside successful times.

Proposed pilot targets, not measured results

- At least 9 of 10 complete first map placement unaided. Median time from entering the world to a usable map at most three minutes on comparable two-display Windows desks.
- At most three in-game actions through placement on the reference branch, excluding required HUD approvals. No extra reload compared with the same baseline route.
- All ten can return to the original setup with guidance available. Stop rollout for any lost profile, incorrect owner write, wrong-client span or unresolved restoration failure.
- Report raw counts, observed failure steps and time ranges. A ten-person pilot cannot establish a population conversion rate. Rework the largest observed failure before widening rollout.
