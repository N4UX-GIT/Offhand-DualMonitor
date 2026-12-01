# CoA settings and DragonUI Edit Mode

Targeted client: CoA 3.3.5a build 12340 on Windows, with DragonUI 3.0 and its options addon. The test display pair was a 2560 × 1440 Mainhand on the right and a 1440 × 2560 Offhand on the left.

## Beta 46 feedback on the left portrait workspace

The following observations are from CoA build 12340 with DragonUI 3.0. Candidate changes were staged temporarily. The published addon and the original Offhand settings were restored afterward.

| Report | Result |
| --- | --- |
| Hardware cursor and manual sizing | With Hardware Cursor enabled the candidate explains why the size controls are unavailable. After disabling Hardware Cursor in Video and applying, clicking Medium and Large set `cursorSizePreferred` to 1 and 2. See the visible pointer measurements below. |
| Video Apply collapses the span | Changing Hardware Cursor in either direction replaced the game window while keeping the same process and start time. The 4551 × 2560 window became 2560 × 1440. In the installed Companion, selecting the live CoA entry and clicking **Span WoW Now** recovered the original span, which survived a reload. Changing hardware mode before spanning avoids this interruption. The Companion source now distinguishes a replacement window from a closed process in the picker. |
| Grey background after reload | The affected Classic profile used the Charcoal canvas. A sample from its empty workspace was RGB (62, 65, 74). Hiding the solid fill removed the grey. With the candidate, the sample after reload was (9, 9, 11) for both Charcoal and Classic Stone. |
| Addon Tools opens Panel Layout | The candidate opened the chooser from the settings header. **Browse installed addons** opened the inventory. **Remember a Window** was disabled with an explanation because this client lacks the frame ownership API used by the picker. |
| DragonUI options placement | Opening and reopening `/dui` placed the default panel at Mainhand center (2072.43, 553.14) in UI units. After moving it by (+75, +20), reopening retained (2147.43, 573.14). |
| Target of Target and Target of Focus | In the installed DragonUI, both modules hide their secondary frame when the parent unit is the player. Self-target and self-focus stayed hidden with Show Target of Target both off and on, including when both secondary units existed. DragonUI also checks Show Target of Target for the target frame. Its editor shows placement previews. A non-self unit with its own target was unavailable, so that visibility case remains open. |

## December 1 follow-up on Addon Manager, Escape and cursor size

CoA 3.3.5a build 12340 opens its own `EscapeMenu` with the physical Escape key. Its native **Esc > AddOns** button opened the installed addon list. Players can manage addons here even when DragonUI’s optional Addon Manager is disabled. DragonUI 3.0 assumes that the stock `GameMenuFrame` exists at login. A DragonUI-side compatibility fix could detect the missing frame and use CoA’s native manager. Offhand’s post-release candidate links **Addon Tools > DragonUI modules** to DragonUI’s own Modules page. Under **Interface**, players can change Addon Manager and apply DragonUI’s reload prompt. The shortcut leaves the setting under DragonUI’s control.

On the live candidate, activating the two visible shortcuts in sequence opened DragonUI’s Modules tab. A physical Escape opened the native menu at the center of the 2560 × 1440 window. With the left portrait workspace and a confirmed 4551 × 2560 padded client, the menu center matched the Mainhand center on both axes to within 0.001 UI units. After restoring the original bounds and reloading, Escape opened at the original center. Resizing back alone left the manually confirmed span active until reload. This run used a native window resize and `/offhand coaspan`. It did not exercise Companion’s Restore button or reproduce the tester’s internal 1920 × 1080 resolution.

The tester reported that `/console cursorSizePreferred -1` helped while spanned and `0` helped after Restore. CoA accepted and read back `-1`, `0`, `1` and `2`. With hardware cursor enabled (`gxCursor=1`), the Win32 cursor bitmap measured 32 × 32 on the original window, 32 × 32 at both `-1` and `2` on the resized client, and 32 × 32 after restoring the original window and preference.

In the December 1 software-cursor run, the client started with Hardware Cursor off. A solid-color frame provided the same background on both displays. Windows reported the native cursor hidden. Two captures of the neutral gauntlet at different positions gave matching visible pixel bounds at each setting.

| Software cursor action | Visible pixels |
| --- | --- |
| Select Automatic or Small on the original or spanned window | 31 × 28 |
| Select Medium on either window | 45 × 41 |
| Select Large on either window | 59 × 54 |
| Span from 2560 × 1440 to 4551 × 2560 while retaining Small | 55 × 49 |
| Click the selected Small button in the spanned window | 31 × 28 |
| Shrink the window while retaining Automatic | 18 × 16 |
| Select Small in the restored window | 31 × 28 |

The post-release candidate offers **Display & HUD > Cursor size** on positively identified CoA sessions. Each of the four buttons wrote the expected game preference on a physical click. A UI reload and a plain write of the existing value left the enlarged pointer unchanged. Reselecting the current size in Offhand refreshes the software cursor by changing the preference and immediately restoring the selected value. Opening the settings makes no preference change. The resize used the saved topology and a native window resize, independently of Companion's Restore button.

The shortcut to DragonUI Modules now requires positive CoA identification as well as DragonUI's options entry point and the absence of the stock menu. On Pale Reach, the game mode API reported Freepick on the active Tinker. The native custom-class predicate and the current class ID confirmed the CoA character. Opening **Addon Tools > DragonUI modules** reached the vendor's Modules tab with these checks in place. Legacy Wrath without CoA APIs, classless Hero and non-legacy clients were covered by fixtures.

For the reported HUD positions, the player and self-target were both visible in the unspanned window and after generating the Mainhand preset on the left-Offhand layout. Relative to Mainhand's left edge, the left edges of DragonUI's player and target widgets remained at +10 and +230 UI units. The native player frame rectangle extended 21 UI units to the left in both views. The target frame's left edge was +234 in both. These measurements describe the local preset. The tester's intended positions and affected frame identities are still open.

The tester reports that creating the Mainhand HUD layout corrected most DragonUI positions. The remaining frames need a name from `/fstack` and the active DragonUI position preset. A saved DragonUI profile can restore HUD positions independently of the game’s video resolution. For the resolution case, compare `GetCVar("gxResolution")` before Span and after Restore and reload, and record whether Offhand was turned off in its own settings or unloaded from the client’s addon list. Restore while Offhand is still loaded so it can process Companion’s restored-window observation.

## Player workflow

**Beta 45 Addon Tools.** The published addon and complete ZIPs both include the scanner, picker and Panel Layout code, including entries in the legacy manifest. The shipped scanner initializes only on Forever. The manual learning card and window eligibility check also select Forever, and the header button requires the scanner card. Loading the released modules with CoA, Retail and Forever client flags reproduced their absence on CoA and Retail and their presence on Forever. This accounts for the CoA screenshot even with a valid span. The ordinary Panel Layout tab has separate controls. [Beta 45 release](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.5-beta.45)

The [original scanner PR](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/159) scoped both discovery and its native acceptance tests to Forever. The recurring scan and placement refresh also run inside a Forever-only half-second timer shared with unrelated Forever UI repairs.

On December 1, a Lua 5.1 replay of release commit `dda8d0b` bypassed only the scanner's initial Forever check. The scanner then loaded, but listing addons raised a missing `C_AddOns` error on a simulated legacy API surface and the picker still declined to scan. Adapting the two inventory calls returned the expected sorted addon list. The installed CoA DragonUI addon manager uses the legacy globals `GetNumAddOns()` and `GetAddOnInfo(index)`. These checks establish a path for listing addons. Automatic placement also requires the client to identify a frame's creating addon through `GetSourceLocation()` and to report protection for the frame and its children. The native results below cover the DragonUI settings frame and its first child.

**Post-release browser candidate.** On legacy Wrath clients exposing the original addon inventory calls, **Addon Tools** opens **Panel layout → Browse installed addons** directly. Search for `DragonUI_Options` to find the settings and import/export windows. The addon manager is listed on legacy clients that provide its stock Escape-menu host, or when the manager window already exists. These names come from the installed DragonUI sources in `modules/addonmanager.lua`, `panel/panel.lua` and `panel/tab_general.lua`. Opening the list leaves frame positions and saved placement rules alone. The Lua regression covers filtering, load status, declared windows and a profile containing rules imported from Forever. On December 1 the candidate was tested on the Pale Reach QA character in CoA 3.3.5a build 12340, with DragonUI 3.0. At 2560 × 1440, clicking the Settings header shortcut opened the expanded browser on Panel layout. There were 38 addon entries. Filtering for DragonUI returned two folders. The first candidate also listed the addon manager. The follow-up below explains the correction. DragonUI_Options showed Awaiting load and both its settings and import/export windows. Paging through both rows worked. After loading DragonUI_Options through the client, the inventory contained 16 loaded, two disabled and 20 awaiting load.

With the game window resized to the saved 4551 × 2560 padded span and confirmed using `/offhand coaspan`, the addon reported a spanned viewport and the shortcut opened the visible browser card. An in-game capture confirmed the full render dimensions and the left portrait workspace. This test used a native window resize. The Companion launch and span controls were outside this run.

DragonUI opened its real settings panel out of combat. Both `DragonUIOptionsPanel` and its first child exposed `IsProtected()` (returned nil) and lacked `GetSourceLocation` and `IsForbidden`. UIParent returned 1 from `IsProtected()`. The generic Forever picker requires all three methods, so the CoA candidate keeps discovery and automatic placement disabled. CoA's native UI Errors viewer identified the initial interface-error notice on a subsequent test. DragonUI 3.0 raises an error on PLAYER_LOGIN in `modules/addonmanager.lua:955` when it calls `GameMenuFrame:HookScript("OnShow", AddMenuButton)` with no stock GameMenuFrame. The warning appeared with the original installed QA21 build and the browser candidate. With Offhand disabled entirely, the viewer recorded the same DragonUI error again. Disabling only DragonUI's Addon Manager under Modules → Interface and applying the change on reload cleared the current-session error. With that workaround, the revised candidate opened Addon Tools, omitted the unavailable manager, retained both DragonUI options-window entries and opened the actual DragonUI settings panel. The native viewer read “No Errors!” on the repeat. The original window bounds, installed addon folder and backed-up addon settings were restored after exit.

1. Span with Companion and reload once in CoA. Open Offhand settings.
2. In **Offhand Monitor**, find **Create Mainhand HUD Layout** under recovery. The calibration wizard also offers layout generation when DragonUI's position presets are available.
3. Close DragonUI Edit Mode and leave combat before generating. Confirm creation. The result is a native DragonUI position preset named **Offhand Mainhand**, with a numbered suffix if that name was taken.
4. Open DragonUI Edit Mode to select or edit the preset. Layout generation applies immediately. Use Companion's usual **Restore Window** and reload to return to the previous window and HUD positions.

Opening the settings panel and switching tabs does not establish that an individual setting has its intended gameplay effect. The following results distinguish the controls exercised from their downstream effects.

## In-game settings checks

| Area | Observed on the parked character | Remaining coverage |
| --- | --- | --- |
| Navigation | Opened all six settings tabs and their scroll contents. Used Help & Setup to reach Recovery. | External website, Discord and Studio destinations. |
| Display & HUD | Exercised the six orientations, three aspect choices, seam controls, minimap icon, display identification, centre guide, raw mouse setting, HUD scale presets, bezel adjustment, shimmer, world-text, speech-bubble and loot-direction controls. Retested Enable Offhand against the saved boolean after correcting the Wrath checkbox conversion. | Rendering on other physical display arrangements, moving-camera shimmer, actual combat text, speech bubbles and a live group-loot roll. |
| Offhand Monitor | Exercised map auto-fit and scale presets while spanned, character-window scale, panel independence, Escape, persistence, close/maximize buttons, popup redirection, single-display preview and lock selections. Opened and cancelled recovery and gather confirmations. Confirmed HUD generation via the recovery button. | Real Escape sequences, zone travel and each panel's lock behavior with DragonUI active. The button check did not execute a bulk gather or recovery. |
| Appearance | Selected the five themes, six trim presets and six backgrounds. Changed opacity and exercised both native custom color pickers. Recorded trim and background identifiers on the disposable profile. | Rendering with an installed Background Studio media package. The test installation has no such package. |
| Profiles | Created an independent copy and a defaults profile through the panel. Exercised switching, copying settings and deleting temporary profiles. Opened and cancelled Reset Current. Restored the player's previous profile. | Reset confirmation acceptance on a disposable profile and relogging into another character. |
| Panel layout | Opened the advanced controls. Observed the single-display prompt after Restore. | Verify the scale preview, apply/discard, routing and saved workspace profiles on a spanned client. |

## DragonUI evidence

Before generation, the player frame, minimap and main action bar had centres of (95, 1897), (3353, 1810) and (1734, 41) in UIParent units. Mainhand extended from (1097, 5) to (3048, 1102). Generation moved the same centres to (1192, 1048), (2933, 962) and (2072, 45). DragonUI returned the generated name as its current preset. Opening its editor and attempting to generate again returned the editor-open condition.

Companion Restore returned the borderless client to (0, 0), 2560 × 1440. After the normal reload, the player frame, minimap and action bar centres were (95, 850), (1491, 764) and (803, 41) inside a 1606 × 904 UIParent. These measurements came from the first in-session integration pass. A later pass found that changing HUD scale could leave the live positions expressed in the previous scale.

### Cold-launch verification on 26 November 2026

CoA loaded the candidate from the production Offhand folder. A separate QA addon sampled the first visible buff button each frame, identified its aura as PvE Mode, and compared all four edges with the Mainhand rectangle. At 70% the spanned Mainhand covered (1097, 5) to (3048, 1102) in UIParent units. At 100% it covered (768, 3) to (2133, 771).

| Phase | Player centre | Minimap centre | Main bar centre | PvE Mode bounds, lower left to upper right |
| --- | --- | --- | --- | --- |
| Original borderless window | 95, 850 | 1491, 764 | 803, 41 | 1306.3, 858.5 to 1336.3, 888.5 |
| Spanned, before first generation | 95, 1897 | 3353, 1810 | 1734, 41 | 3167.5, 1905.5 to 3197.5, 1935.5 |
| Generated at 70% | 1192, 1048 | 2933, 962 | 2072, 45 | 2747.7, 1056.7 to 2777.7, 1086.7 |
| Switched to 100%, also after reload | 863, 718 | 2018, 631 | 1451, 44 | 1833.4, 726.2 to 1863.4, 756.2 |
| Returned to 70% | 1192, 1048 | 2933, 962 | 2072, 45 | 2747.7, 1056.7 to 2777.7, 1086.7 |
| Restore, after reload settled | 95, 850 | 1491, 764 | 803, 41 | 1306.3, 858.5 to 1336.3, 888.5 |

DragonUI listed **Offhand Mainhand** as the selected preset in its open Edit Mode. Reloading the preset kept the icon visible within Mainhand at the same bounds for over 2,000 consecutive frames. The scale test used a disposable Offhand profile. Switching back to the player's Default profile reproduced the 70% result.

Both the original and restored client windows measured 2560 × 1440 at (0, 0), with the same borderless style. The first readable frame during the Restore reload still showed intermediate minimap and icon positions. Both subsequently matched their original coordinates, and the icon held its restored bounds for over 1,800 consecutive frames. The native preset remained available in DragonUI. No Lua error was recorded during these checks.

A second Companion Span and reload automatically resumed the same preset without generating a new one. Once settled, the four measured elements matched the first generated layout and the buff held its bounds for more than 3,000 consecutive frames. A second Restore reproduced the original window and HUD. The test profile and separate QA addon were removed. The QA15 contributor archive contains the tested runtime, one Offhand addon folder and the QA11 Companion.

The regression fixture also covers native-name collisions, failed activation rollback, unsaved working positions and yielding after another native selection. Active weapon enchants, grouped frames and combat transitions need separate live scenarios.

### QA15 settings follow-up and QA16 profile list

On 26 November 2026 the same parked character on Pale Reach ran these checks in Windowed (Fullscreen), using Companion Span and Restore. DragonUI 3.0 was enabled except for the control described below, which disabled Offhand and kept DragonUI enabled.

| Check | In-game result |
| --- | --- |
| Panel scale | Moving the slider from 100% to 121% produced a preview. Discard returned it to 100%. Apply on a disposable profile saved 121%, and the addon read back 1.21 after a reload. |
| Panel presets | Saved a named panel preset with 121% sizing. Loading the default panel preset returned 1.00. Loading the named preset again returned 1.21. The standard two-display plan offered individual panel routing only after configuring multiple workspace regions in Companion. |
| Escape | With panel persistence enabled, a physical Escape keypress opened the CoA game menu on Mainhand. The Character window and backpack remained visible on Offhand. |
| Profiles | Accepted Reset Current on the disposable account profile. QA15 drew an opaque background over the profile rows and scrollbar even when the rows reported visible. Hiding that background exposed the rows. QA16 makes the background the scroll frame’s parent. After reloading the installed change, both profile names, the active marker and the scrollbar were visible. Clicking a row and Load switched profiles in both the original and spanned window. |
| Cleanup | Removed the disposable profile, returned to the player's Default profile and restored the original 2560 × 1440 borderless window at (0, 0) with the same native style. |

The client's error viewer recorded an independent DragonUI 3.0 issue at `modules/addonmanager.lua:955`. On `PLAYER_LOGIN`, Addon Manager calls `GameMenuFrame:HookScript` while that global is nil on CoA. The same error appeared after a reload with Offhand disabled, DragonUI loaded and the original window restored. CoA still opened its own game menu with Escape. Offhand was enabled again after the control run.

### QA17 Character panel, individual locks and workspace routing

Tested on CoA build 12340 with DragonUI 3.0, out of combat in Windowed (Fullscreen). The original client window was 2560 × 1440 at (0, 0). Tests used a disposable copy of the player's Offhand profile.

| Check | Live result |
| --- | --- |
| Character lock | On QA16, pressing C closed the visible Character panel with only Character locked. CoA uses `AscensionCharacterFrame`. QA17 recognized its saved position and kept it open at the same position after C. With only Map locked, C closed Character normally. |
| Map and backpack locks | With only Map locked, the map stayed open after M. With only Bags locked, the backpack stayed open after B. Each retained its saved Offhand position. |
| Character scale | The visible CoA frame reported scales of 1.00, 1.25 and 1.00 as the Character scale setting changed. |
| Named workspace | The test staged a saved Companion plan with one 1440 × 2250 region on the portrait display. Span produced a 4000 × 2250 window. QA16 reported zero active regions. The QA17 Companion and addon confirmed the live window and recognized Workspace 1. |
| In-game routing controls | Under **Panel layout → Where panels open**, selecting **Character → Workspace 1** placed the visible frame at (309, 1468) in UIParent units. The monitor seam was at x = 1097. The choice and position persisted after reload and reopening the panel. Selecting **Mainhand** moved it to (2072, 549). Returning the rule to Automatic cleared the generated route. |
| Restore | Both the custom span and the standard padded 4551 × 2560 span restored the original borderless window, including position, dimensions and native style. After the normal reload the addon reported one display with zero workspace regions. The player's Default profile and original Companion configuration were restored and the temporary probe removed. |

### QA17 custom span with a different aspect ratio

Repeated the named-workspace test using the shipped QA17 pair and the whole 1440 × 2560 portrait as Workspace 1. This changed the combined span from the previously tested 4000 × 2250 (16:9) to 4000 × 2560 (25:16). The starting borderless game window was 2560 × 1440.

| Check | Live result |
| --- | --- |
| HUD proportions | **Failed.** The game screenshot was 4000 × 2560. Markers on the minimap corners measured 474 × 540 pixels, while its Lua frame reported 170 × 170 UI units. An independent square HUD marker measured 159 × 180 pixels on the desktop, compared with 102 × 101 before Span. |
| Character routing | **Failed.** The addon received the live window observation and the custom plan. Its UI canvas still reported 16:9. After the normal reload, it reported zero active workspace regions and the Panel layout page showed the topology mismatch. A saved Character rule targeting Workspace 1 produced no routed anchor when the panel opened. |
| Restore | **Passed.** The original and restored outer and client rectangles were identical at (0, 0, 2560, 1440), with the same window handle and style. After reload, the minimap measured 303 × 303 pixels and the desktop marker returned to 102 × 101. |

QA17 applies aspect-preserving padding to the standard two-display span. Its custom-region window check requires the UI canvas aspect to agree with the generated plan. On this setup the confirmed named-workspace configuration remains 4000 × 2250. The 4000 × 2560 result is a limitation of the QA17 custom path. The disposable profile and private probe were removed, and the original Companion preferences and installed QA17 addon files were restored.

Additional named regions, combat and group transitions still need live coverage. Active weapon enchant testing remains deferred.

### QA18 custom span with the full portrait display

Repeated the QA17 failure case on CoA 3.3.5a build 12340 with DragonUI 3.0 in Windowed (Fullscreen). Mainhand was 2560 × 1440, and Workspace 1 used the entire 1440 × 2560 portrait. Companion padded the 4000 × 2560 visible layout to a 4551 × 2560 backing canvas. Native window-region measurements included both displays and excluded the extra width and the gap above Mainhand.

| Check | Live result |
| --- | --- |
| Minimap | Before Span the minimap measured 303 × 303 pixels. With one normal reload after Span it measured 249 × 250, compared with 474 × 540 in QA17. An independent square HUD marker measured 83 × 83 on the desktop. |
| Character routing | The in-game **Character → Workspace 1** selector moved the open panel from Mainhand to the portrait. Its 753 × 557 pixel frame lay entirely inside the portrait, 29 pixels from the left edge and 51 from the top. Reopening after reload retained the destination and measured bounds. |
| Restore | The final Companion restored the same borderless window handle, style, client size and position at (0, 0, 2560, 1440). After the normal reload, Offhand reported **RESTORED** with zero active regions, the layout-mismatch notice stayed closed, and the minimap measured 303 × 303 again. |

Testing used a disposable Offhand profile. The Default profile and original Companion configuration were restored. The private probe was removed before packaging. This run covered one named workspace on a second display.

### QA18 cold-launch auto-span

Tested the shipped QA18 pair on two fresh CoA processes with DragonUI 3.0. A separate setup session registered the 4000 × 2560 custom layout through **Span WoW Now** and saved the Character destination as Workspace 1 on a disposable profile. Companion was running with auto-span enabled before both cold launches. Neither cold session used a manual Span or a reload before the first-login measurements.

| Check | Live result |
| --- | --- |
| Before sign-in | On the first launch, the native window was 2560 × 1440 at (0, 0) at 1.73 seconds and 4551 × 2560 at (−1440, −1114) at 9.57 seconds. The second launch also spanned before sign-in. |
| First visible HUD | On the repeat run, the first desktop sample showing the world had the player frame at the top left of Offhand and no minimap at the Mainhand anchor. In the next sample, 235 ms later, the player frame, minimap and action bar occupied their Mainhand positions. This interval measures the time between captures. |
| Minimap and Character | The settled minimap measured 249 × 250 pixels on both first logins. On the first run, pressing C opened the previously closed Character panel at its routed position, 29 pixels from the portrait's left edge and 51 from its top. No further input or reload was needed to settle the HUD. |
| Restore | Both runs returned the original 2560 × 1440 outer and client rectangles at (0, 0), preserving each window's handle and borderless style. The normal reload after Restore returned the addon to single-display mode. |

The Default profile, original Companion preferences and shipped QA18 addon files were restored after the test. The visible HUD movement on entry remains a first-frame placement issue.

### QA19 first-login HUD placement

CoA 3.3.5 build 12340, DragonUI 3.0, and the same QA18 Companion binary. The test began with a saved DragonUI Mainhand preset, a validated 4000 × 2560 named workspace, and a saved Character route to Workspace 1. The portrait was left of Mainhand. The addon now resumes the preset on the first world-entry event when the active topology has a matching native window observation. Later geometry changes still use the existing delayed update.

| Check | Live result |
| --- | --- |
| Two cold launches | Companion automatically applied the workspace before sign-in on both launches. No manual Span or reload preceded either first-login measurement. The native game window measured 4551 × 2560, including the area used to preserve the original aspect ratio. |
| First visible HUD | The player portrait and minimap were on Mainhand in the first desktop sample showing the world on both runs. The preceding samples were 125 ms and 156 ms earlier. Both minimap corner markers were present throughout the next ten seconds. An in-game probe recorded the same player and minimap coordinates, with the preset applied, from its first update through its five-second observation period. |
| Proportions and routing | The minimap measured 249 × 250 pixels and the independent HUD square measured 83 × 83 on both runs. On the first run, C opened Character entirely on Offhand at 29 pixels from the left and 51 pixels from the top, with a 753 × 557 frame. |
| Restore | Both runs returned their respective game windows to (0, 0), 2560 × 1440, borderless style 94000000, preserving the window handle. After the normal Restore reload the minimap measured 304 × 303. The probe recorded a delayed preset reset during that reload. The final addon status was RESTORED with zero active regions. |
| Relaunch with Companion open | In an additional attempt after Restore, Companion retained the closed PID and displayed “choose a client.” That launch stayed on one display before login. Restarting Companion before the next launch cleared the selection and allowed the second automatic span. |

Testing used a disposable profile and a private probe. The Default profile and original Companion preferences were restored. All 114 installed addon files matched the contributor archive after the probe was retired.

### QA20 CoA relaunch after Restore

The QA20 Companion was tested with the QA19 addon and CoA 3.3.5 build 12340. Companion remained open with auto-span enabled. One manual **Span WoW Now** validated the same 4000 × 2560 custom workspace as QA19. Each restored game exited before its replacement was launched from the same Ascension.exe installation.

| Check | Live result |
| --- | --- |
| Selection after exit | Companion PID 19160 stayed open throughout. Its client picker moved from CoA PID 2732 to 40676, then to 51228. Both replacements auto-spanned before login, with no picker interaction or additional manual Span. The second replacement was launched immediately after waiting for the restored process to exit. |
| First login | On each relaunch the generated layout matched the original Mainhand and workspace coordinates. The aspect-preserving game window measured 4551 × 2560 at (−1440, −1114). After entering the world, the addon reported READY with one active region, workspace1, before any reload. |
| Restore | Both replacement windows returned to 2560 × 1440 at (0, 0) with the same handle and borderless style. Each normal Restore reload reported RESTORED with zero regions. |

The x86 and x64 native fixtures cover a new process from the same executable path, an overlapping instance, a different installation, ambiguous clients and explicit deselection. Selection and window operations still validate process start time and window ownership. The package contains the tested Companion and the same 114 addon files as QA19.

### QA21 DragonUI placement on the Restore reload

CoA build 12340 and DragonUI 3.0 were tested with the shipped QA20 Companion. A reference capture in the original 2560 × 1440 borderless window placed the player frame center marker at (152, 86) and the minimap center marker at (2377, 223), measured in desktop pixels from the top left. Each run used the 4000 × 2560 custom workspace, **Restore Window**, and one normal **/reload**. An independent UI marker identified the first desktop sample showing the HUD after the loading screen.

| Addon | First visible desktop sample | In-game frame centers |
| --- | --- | --- |
| Shipped QA20 package | Both markers were away from their reference positions. Both were back 153 ms later. | The addon already reported RESTORED on update 1. The player reached baseline on update 2 and the minimap on update 3. |
| QA21, first run | Both markers matched the reference. The preceding sample was 43 ms earlier. | Both frames matched baseline on update 1 and held their coordinates for the six-second trace. |
| QA21, repeat | Both markers matched the reference. The preceding sample was 46 ms earlier. | Both matched on update 1 and held for six seconds. A desktop notification covered the player marker near the end of this capture. |

DragonUI's saved single-display preset is now restored synchronously at first world entry when the Companion observation identifies this exact restored layout. The spanning cycle between the two runs resumed the Mainhand preset. Both Restore operations preserved the original window handle, bounds and borderless style. Desktop captures measure sampled frames. The in-game probe separately recorded each change in frame coordinates.

### QA21 end-to-end relaunch with the QA20 Companion

Tested the contributor ZIP on CoA 3.3.5 build 12340 with DragonUI. The installed addon's 114 files and the running Companion executable matched the package. A disposable profile routed Character to the 1440 × 2560 portrait workspace left of the 2560 × 1440 Mainhand. A manual setup Span registered the 4000 × 2560 workspace and provided the spanned HUD reference.

| Check | Live result |
| --- | --- |
| Relaunch | The same Companion process remained open across both game relaunches. It selected each replacement Ascension process and spanned before sign-in. The game window measured 4551 × 2560 with aspect-ratio padding. The workspace and game regions matched the registered plan. |
| First login | On both launches the first visible HUD sample matched the reference, with player and minimap centers at (1565, 1184) and (3849, 1298) in combined-desktop pixels. The in-game probe reported READY with the preset applied on its first update. No manual Span or reload was used before measurement. The spanned minimap measured 249 × 250 pixels. |
| Character | Pressing C opened the previously closed Character panel entirely on Offhand at 29 pixels from the left and 51 pixels from the top. Its measured size was 753 × 557 pixels and its recorded destination was workspace1. |
| Restore and reload | Restore preserved the relaunched window's handle, borderless style and original 2560 × 1440 bounds at (0, 0). On the uninterrupted repeat the first visible HUD sample after one normal /reload had player and minimap centers at (152, 86) and (2377, 223), matching the pre-span Mainhand pixels. The preceding capture was 52 ms earlier. The first in-game update matched baseline and reported RESTORED. The minimap returned to 304 × 303 pixels and the addon reported zero active workspace regions. |

On the initial pass, focus changed while staging the Restore reload. Its first in-game update was recorded, but the desktop capture started after that transition. The complete repeat supplied the first-visible Restore measurement above. The temporary profile and probes were removed. Original Companion preferences were restored after the live run.

## QA21 tester investigation on 2026-11-27

CoA 3.3.5 build 12340, QA21 addon, QA20 Companion, DragonUI 3.0 and the base Skada 1.8.87 Wrath release. Mainhand was 2560 × 1440 borderless, with a 1440 × 2560 portrait Offhand. The custom workspace used 4000 × 2560 visible pixels in a 4551 × 2560 game window. The tester’s exact Skada build, cursor preference and display configuration for the reported incidents are unknown. [Skada release](https://github.com/bkader/Skada-WoTLK/releases/tag/1.8.87)

| Neutral cursor measured over the same opaque UI target | Before Span | Spanned | After Restore |
| --- | --- | --- | --- |
| Hardware Cursor enabled, visible ink in native pointer bitmap | 30 × 27 px | 30 × 27 px | 30 × 27 px |
| Hardware Cursor disabled, changed pixels on desktop capture | 31 × 28 px | 55 × 49 px | 31 × 28 px |

Each row used a fresh game process with the cursor mode set before login. The hardware pointer retained its 32 × 32 bitmap and (0, 0) hotspot throughout. In software mode the native pointer was hidden. Growth closely matched the 1.78× change in canvas height. These measurements cover the neutral pointer. The final Restore returned the original borderless 2560 × 1440 client area and style.

The locked Skada bar and World Map were both visible when placed apart on Offhand. Putting the bar under the map made it disappear visually on map open and reappear on map close. The frame trace showed the meter still visible on LOW with the map on MEDIUM. Its lower-left remained (504.2, 709.4) in frame coordinates and Skada’s saved offsets remained (−1109.6, −165.8) through map and loot-panel open/close. Skada stores its offsets against UIParent’s center, so a change of canvas can move its on-screen location even when those saved offsets persist. [Skada position source](https://github.com/bkader/Skada-WoTLK/blob/1.8.87/Skada/Core/Init.lua)

Opening the actual LootFrame through ShowUIPanel left the routed map open. This exercised panel presentation only. A server-originated mining loot, map closure and a locked position reset still need evidence from the affected session. The optional OffhandCoATrace addon was smoke-tested through world entry, map toggles, loot-panel toggles, Restore and logout. Its SavedVariables contained frame and saved-position samples. The tester ZIP is separate from the QA21 contributor package.

## DragonUI World Map position after Escape, 2026-11-27

On CoA 3.3.5 build 12340, QA21 with QA20 Companion, DragonUI 3.0 and workspace panel persistence enabled, dragging DragonUI’s map title bar changed the map’s top coordinate from 1075.0 to 1566.1 in map units. Offhand’s saved workspace Y stayed at 1100.9 in UIParent units. The physical Escape key opened the game menu and returned the still-visible map to 1075.0. Closing and reopening with M or the map’s close button also restored that old anchor. The live call stacks identified DragonUI’s own title bar as the drag owner and Offhand’s workspace-panel repair as the writer on Escape.

The local addon now observes a completed DragonUI title-bar drag while spanned and passes the resulting position to Offhand’s existing drop handler. With the same drag, Offhand saved Y = 1603.7 and the map’s top stayed at 1566.1 through Escape, M close/reopen, close-button/reopen and a normal UI reload. A second drop saved Y = 1294.4 and retained a top of 1264.0 through another Escape. The quest-area highlight remained on the map. Restore returned the original borderless 2560 × 1440 window. Tests were out of combat. No mining node was looted in this run.

## Skada cog menu and window recovery on CoA, 2026-11-27

The affected session’s saved trace records the cog menu’s Toggle Windows callback at Skada/Core/Menus.lua:124. Skada set the window’s hidden flag and called Hide. Its locked offsets stayed at (−1109.6, 234.1) through the subsequent logout/reload event. On the next world entry Skada had a visible window at default offsets, consistent with the reported reinstall. The preceding three LOOT_OPENED and LOOT_CLOSED pairs kept the map open and meter visible at the same position. The trace did not identify those loot sources as mining nodes.

A fresh CoA 12340 run used Skada 1.8.87, DragonUI 3.0, the pre-incident locked test profile, the locally tested Offhand map-drag fix and QA20 Companion. We clicked the meter’s cog and chose Toggle Windows. On the borderless 2560 × 1440 display and the spanned 4000 × 2560 workspace, Skada hid the meter and its cog together. The window’s hidden flag became true and its profile-wide flag stayed false. The hidden state survived a spanned UI reload and, in a separate trial, Companion Restore followed by reload.

Typing /skada toggle once recovered the same locked meter with identical saved offsets and identical measured bounds for each display state. Recovery worked with the map open, with it closed and after Restore. In DragonUI, left-clicking the minimap settings button opened its icon collector. Left-clicking the Skada icon there independently restored the meter while the World Map stayed open. The collector concealed that icon when closed.

The /skada show command left a cog-hidden window hidden, but successfully reversed /skada hide in the global-control trial. Skada 1.8.87 implements these as two separate flags. The recovered window retained its lock and saved position. Reinstall was not run in the reproduction. The temporary addon and profile copies were archived and the original Companion preferences restored. [Skada visibility command handlers](https://github.com/bkader/Skada-WoTLK/blob/1.8.87/Skada/Core/Core.lua)

## Combined Beta 43 and CoA integration test, 2026-11-27

This local Windows candidate combines the published Beta 43 source at `55240e1` with the QA22 CoA changes. The six manifests retain Beta 43 metadata. The test ZIP marks its manifests with `coa-integration`. The Windows Companion was rebuilt from the combined source. The contributor trace is an optional folder outside the shared addon. Other private servers have not been qualified by this run.

CoA build 12340, DragonUI 3.0, 2560 × 1440 borderless Mainhand and 1440 × 2560 portrait Offhand. The candidate addon was installed from its ZIP and compared with the checkout. With the Ascension client explicitly selected, Span produced a 4551 × 2560 padded game window across 4000 × 2560 visible pixels. After the normal reload the first in-game sample reported READY with the DragonUI preset applied. Restore returned the same handle, style and 2560 × 1440 bounds at (0, 0). On the first update after its reload, player and minimap centers matched the single-display baseline in UI coordinates and the addon reported RESTORED.

During setup, the operator issued Span with the concurrent Forever client selected. Companion Restore returned that client to a 2560 × 1032 window. Only CoA received test reloads. The Forever incident is excluded from official-client validation. The original CoA addon folder, Companion preferences and Store Companion were put back after the test.

Automated checks passed for six manifests, 102 runtime Lua files, 154 Lua suites and 11 checker tests. The Companion passed the interaction audit, client selection and relaunch fixtures, display selection, workspace and rollback tests, production and client-specific graphics-recovery fixtures, and the built-binary bridge test using the packaged Config.lua. The combined Character scale regression exercises Beta 43's 35% limit against the Ascension frame. The release-wide freshness check still requires the Forever native bag/Escape and workspace restart scenarios. Retail and Classic graphics checks here are fixtures. Mining-node confirmation remains open.

Integration ZIP SHA-256: d56fa0946f3c1fe137de53224048396f0dd16b285a3c243c1510ac843cc2a08b

## Tester follow-up on cursor size and Skada closing on Escape, 2026-11-29

The supplied 3000 × 1920 image shows the gauntlet over the world with the Map & Quest Log and Character open on Offhand. It establishes the spanned appearance only. The tester’s starting cursor size, Hardware Cursor setting, Skada version, active Escape binding and meter position before pressing Escape are unknown.

For the cursor comparison, use the same neutral gauntlet over the same background before and after Span. On the earlier CoA build 12340 test, enabling Hardware Cursor under Video → Display and launching a fresh client preserved the native pointer size. Software rendering enlarged the pointer as the canvas height increased. If the tester already has Hardware Cursor enabled, capture both sizes and the configured value of `gxCursor` before changing graphics settings.

In Skada 1.8.87, the assignable actions `SKADA_TOGGLE` (“Toggle Windows”) and `SKADA_SHOWHIDE` (“Show/Hide Windows”) call different visibility handlers. Skada also registers its report and import/export windows for Escape. Those registrations do not establish why the reported meter disappears. [Skada bindings](https://github.com/bkader/Skada-WoTLK/blob/1.8.87/Skada/Bindings.xml) and [visibility handlers](https://github.com/bkader/Skada-WoTLK/blob/1.8.87/Skada/Core/Core.lua).

For the reproduction, start with Skada visible and clear of the map. Press Escape with the map closed, dismiss the game menu if it opens, then repeat with the map open. Record the meter before Escape and after dismissing the menu. The read-only command `/run print(GetBindingAction("ESCAPE", true), GetCVar("gxCursor"))` reports the active binding and configured cursor mode. With the existing optional QA22 OffhandCoATrace enabled, log out soon after reproducing, before toggling or reinstalling Skada. The trace records the meter’s show/hide call stack, saved position, per-window hidden flag and map visibility. A frame can remain visible to Lua while covered by another frame.

The fresh QA22 test on November 29 passed the local compatibility preflight and reached the borderless login screen. The client logged `LOGIN_SERVER_DOWN` on two connections before character selection. Escape behavior on the affected profile remains open. The earlier cog-toggle reproduction and pending mining-node report are separate cases.

## Updated client retest on 2026-11-29

The installed launcher reported Ready after updating patch-M.MPQ and patch-ZG.MPQ. Starting CoA through Play refreshed its realmlist and the saved test account reached character selection. Three fresh launches of Ascension.exe 3.3.5.12340 entered the world. The installed Offhand Lua and XML matched the QA22 package apart from the three generated Companion window and topology files. A separate QA dashboard hosted the packaged QA20 Companion form with a private copy of its preferences while the user's Store Companion continued serving Forever.

| Neutral cursor on the same opaque target | Borderless 2560 × 1440 | Spanned 4000 × 2560 visible | Restored 2560 × 1440 |
| --- | --- | --- | --- |
| Hardware Cursor on, visible pointer bitmap pixels | 30 × 27 | 30 × 27 | 30 × 27 |
| Hardware Cursor off, changed desktop pixels | 31 × 28 | 55 × 49 | 31 × 28 |

The span used a 4551 × 2560 native client to preserve aspect ratio. Restore returned the original borderless bounds, style and window handle within each process. Each transition used the normal Companion control and one UI reload. The hardware Restore measurement was taken on the complete repeat after the first attempt sampled during loading.

With DragonUI 3.0 and Skada 1.8.87, physical Escape opened the game menu when the World Map was closed and when it was open. A second Escape dismissed the menu. The meter remained shown and locked, both hidden flags stayed clear and its position stayed constant across each pair of keypresses. This held on the original window, while spanned and after Restore. In the first spanned layout the map overlapped part of the meter. With the meter placed clear of the map for a second spanned run, its visible title bar was pixel-identical across all eight captures, including with the map and game menu open together. Escape was bound to TOGGLEGAMEMENU in this profile. The reporter's binding, profile and full addon set remain unknown.

The temporary addons and test SavedVariables were taken out of the client. Original preferences were restored while retaining the launcher's working realm address. No production fix or package change was made for this retest.
