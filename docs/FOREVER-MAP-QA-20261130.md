# Forever map and Dialogue UI investigation

On November 30, 2026, the Beta 45 investigation reproduced incorrect OpenMap fitting, a Zone Map location button that skipped a hand-placed tab, and a return drag that failed when OneForAll owned the map. Cold restarts also exposed two paths that could erase detached Prat chat placements. The physical setup ran Forever 1.60.1.71139 with a 2560 × 1440 game monitor and a 1440 × 2560 portrait workspace to its left. The top of the portrait display extended above Mainhand. Measurements below use UIParent units. The reporter's Dialogue UI screenshots show a different, stacked layout.

## Leatrix Maps and the shared map controls

On Forever build 71139, Leatrix Maps 1.60.38 controlled its own map by
default. With both Leatrix geometry options enabled, dragging its outer
border moved the map. It kept its scale and reopened at the chosen position.

With the addon ZIP `bf25d7e9faaaecb46e21d2adb0ab0703ed0594e1d61dde32aedb6ff571a140a5`,
the tester selected **Use Offhand map controls**, disabled **Unlock map frame**
and **Scale the map** in `/ltm`, and reloaded the UI. Selecting the Offhand
option alone left Leatrix in control until the reload. With Offhand in
control, the tester dragged the compact map in both directions, reopened it
with M, and exercised both destination buttons. The following measurements
are physical pixels on the two-display setup.

| Action | Visible map after the action |
| --- | --- |
| Move world map to Mainhand | 1358 × 701 at 100%, fully on the game display |
| Choose 150% on Mainhand | 2038 × 1051 |
| Choose Auto-Fit on Mainhand | 2528 × 1305, about 186% |
| Move world map to Offhand, close and reopen with M | 1409 × 727, about 104%, fully on the portrait display before and after reopening |

After a full game restart, Offhand still controlled the map and the map
reopened fully on the portrait display at about 104%. Leatrix’s saved
windowed and maximized positions and scales matched their values before
the handoff. The measurements cover the map frame; a skin can draw
decoration outside it.

The opt-in applies to the tested Forever and Leatrix builds. The separate
Zone Map still uses Leatrix’s battlefield-map controls when that enhancement
is active.

Because the map coordinate-font integration changed, the paired build also
repeated the two full-client workspace restart checks. Starting on one
display and spanning after entering the world restored the baseline panel
positions and detached chat tabs by 8.572 seconds after login. Spanning at
character selection restored them by 3.068 seconds. See the
[restart evidence](../tests/compatibility/forever-workspace-restart.json).

## What failed before the map changes

- **OpenMap 0.8.13.** With OneForAll 6.2.16's Move and Resize switches both off, a real title-bar drag placed a 1202 × 720 World Map wholly on Mainhand at (1388.74, 304.45). Auto-Fit reported success, enlarged the map to 149% and moved its lower-left corner to (575.10, 453.77). The resulting 1791.55 × 1073.14 window straddled the seam, with part of the title above the usable game display. Closing and reopening the map kept that position. The two OpenMap buttons gave the same obsolete version message.
- **Blizzard Zone Map.** Shift-M opened the separate 300 × 200 native local map. Blizzard had saved its tab at (806.38, 332.95) with the user-placed flag set. Offhand's location control skipped that tab and still advanced its label. An ordinary two-screen plan also lacked an explicit Mainhand destination.

## Changes and ownership

- The Blizzard World Map selects its drop destination before applying that screen's scale. The Forever handler translates the original drop from frame units to UIParent units. The legacy title-button path keeps its previous coordinate convention.
- OpenMap's Auto-Fit now fits and positions the visible window together. Subsequent title-bar transfers use the destination screen. A numeric scale turns transfer fitting off. Move to Offhand can shrink an oversized window to fit. Recovery brings the title back to Mainhand. Both controls report the specific reason when a move cannot proceed. OpenMap keeps its own saved window state.
- Mapster owns its map position through LibWindow. Leatrix Maps owns its window scale and movement setting. Offhand identifies those owners and points to their controls. OneForAll's move and resize switches are detected separately. [Mapster 1.14.0](https://www.curseforge.com/wow/addons/mapster/files/9047762) · [Leatrix Maps 1.60.38](https://www.curseforge.com/wow/addons/leatrix-maps/files/9820757)
- The Zone Map button cycles through the primary workspace, Mainhand, any other connected workspace, and native placement. A click can move a Blizzard user-placed tab. Offhand retains the prior native centre per character for restoration. Leatrix's enhanced Zone Map detaches the map body and supplies its own mover. Offhand yields to that owner.

## Verification method

The physical test sampled frame coordinates immediately after a mouse drop, after pressing Auto-Fit, and after closing and reopening the map with M. A second explicit fit can conceal a broken drag. The intermediate OpenMap build at `0df2d9a` demonstrated this on a reload. It passed both placement buttons and explicit fitting, but one portrait drop kept its Mainhand scale. A clean launch of the same bytes did shrink the frame. The next candidate attaches its drag observer when the user selects Auto-Fit and reattaches it when the saved setting and map become available.

All 171 Lua suites and 18 Python tests passed. The map geometry fixtures include 18 combinations of centred, stacked and corner workspaces with different frame scales. Vendor fixtures executed the installed OpenMap 0.8.13 (API 1.4) and the official 0.8.15 release (API 1.5) with OneForAll 6.2.16. Both passed native title drag, hold, fitting, reopen and OneForAll’s next-frame restore. The 0.8.15 fixture also exercised a simulated arena and the disabled window-placement module. The initial physical map tests used 0.8.13. The final candidate ran against 0.8.15 after the installed addons updated. [OpenMap 0.8.15 release](https://github.com/openmap-world/openmap/releases/tag/v0.8.15)

The paired ZIP for `404feb4` includes the map and cold-start fixes. Its SHA-256 is `cdfa4980d8b988583c69dff0629c572f81e702f13c74423e774bf094bf2967b7`. All 194 addon files match the standalone archive and its Git revision. Earlier rows identify the exact source used. The paired ZIP for `db221ab` has SHA-256 `71eccd6328795251eeaf56e5c3abdef6fd100d81bf377f451d0be091124a8dc1`. The ZIP for `076d758` has SHA-256 `f100e01cfdedea9993adc13100f2dbbf40d2ee7c01cdf36caf7bc82a805b70de`. The builds contain the same portable Companion 2.1.9-beta.5 executable, SHA-256 `3f6c0dd4d66ad1c272cf25144e55615ef4052b7f152229113daf9cdbca34c2d2`. A separate WinForms test disposed that executable’s dashboard and activity log, then invoked the queued callbacks. All callbacks returned, polling stayed stopped and the RichTextBox handle stayed disposed.

### OpenMap drag on the corrected reload path

These are physical title-bar drops on `076d758` with OneForAll Move and Resize both off. The tester enabled Auto-Fit and dragged without pressing Auto-Fit again. Each recorded rectangle was identical after closing and reopening with M. The native movement observer saw the drop and the settled position two seconds later. These samples recorded zero Lua errors, blocked actions and forbidden actions.

| Destination | Scale | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: | ---: |
| Portrait workspace from Mainhand | 89% | 0.00 | 762.39 | 1073.14 | 642.81 |
| Mainhand from portrait | 149% | 1254.98 | 5.96 | 1791.55 | 1073.14 |
| Low drop on Mainhand | 149% | 1110.98 | 5.96 | 1791.55 | 1073.14 |

The combined `db221ab` retest exercised the rendered **Move OpenMap to Offhand** and **Recover OpenMap title** buttons, explicit Auto-Fit, both native title-drag directions, and the low same-screen drop. The map fit inside all four edges and every final rectangle survived reopening. In a fresh process with OneForAll absent, a different saved OpenMap size stayed at its manual 100% during Move and Recover. After selecting Auto-Fit, transfers used 101% on portrait and 160% on Mainhand, with the same containment and reopen result. The observers recorded zero errors, blocked actions or forbidden actions.

**OpenMap 0.8.15 on the final `404feb4` package.** Clicking **Move OpenMap to Offhand** and **Recover OpenMap title** placed the map entirely on the named display and printed a distinct confirmation for each. With Auto-Fit selected, a title drag to portrait changed the map from 160% to 101% and reopening preserved all four measured bounds. The reverse drag returned it to 160% on Mainhand. The reopened bottom edge differed by 0.01 UIParent unit. A separate low drop left the bottom edge at the usable screen boundary (4.57) through reopening. The observer recorded no Lua errors, blocked actions or forbidden actions.

### Other map providers and the separate Zone Map

| Map configuration | Physical result on Forever 71139 |
| --- | --- |
| Blizzard windowed World Map | On `0df2d9a`, drag and reopen worked on both screens. The scale changed to 186% on Mainhand and 104% on the portrait workspace. On `076d758`, the stock map also moved with both OneForAll window options disabled. |
| Mapster 1.14.0 | On `0df2d9a`, ordinary drags placed the map fully on each display and both positions survived reopen at 100%. A separate Alt drag deliberately placed part of the map past the boundary. Use `/mapster` for its scale. |
| Leatrix Maps 1.60.38 | The locked map stayed in place. With **Unlock map frame** and **Allow frame movement** enabled on `076d758`, dragging the outer border placed it fully on each display. Reopening preserved each position, including (49.52, 1042.86) on the portrait display at 100%. Dragging the title centre did not move it. A deliberate seam placement was also saved. Leatrix’s `/ltm` settings control its windowed scale. |
| Questie 12.14.0 with QuestieDB 1.1.6 | On `076d758` Blizzard retained ownership. The title moved to both displays and stayed in place on reopen. The portrait map measured 1073.14 × 553.68 at 104%. For the Mainhand pass the title's pixel location was captured before and after reopening, but the observer omitted the full rectangle. An earlier run missing QuestieDB was excluded. |
| Blizzard Zone Map (Shift-M) | On `076d758`, the settings button moved the previously hand-placed native tab to the workspace and then Mainhand. It stayed on Mainhand through reload. **Let WoW place it** restored its original centre (806.38, 332.95) and its user-placed flag. Changing destination while hidden kept the map hidden. Opening it with Shift-M used the selected workspace. |
| Leatrix enhanced Zone Map | With **Enhance battlefield map** active, choosing a workspace printed the custom-position message. The map body kept Leatrix's BOTTOMRIGHT offset (−47, +83) through Shift-M hide and reopen. To move this map, use `/ltm`, open **Enhance battlefield map**, select **Unlock battlefield map** and drag a border. |

### OneForAll 6.2.16 and the native World Map

| Move Blizzard windows | Resize Blizzard windows | What happened on `076d758` |
| --- | --- | --- |
| Off | Off | Dragging the windowed map worked in both directions and both placements survived reopening. Use this combination for Offhand’s destination scaling. |
| Off | On | Offhand’s scale control yielded. The vendor’s existing 106.9% scale put the right edge 21.14 UIParent units beyond the portrait region. A physical **Ctrl + right-button drag** reduced it to 90%, giving a fully contained 931.50-unit window. Reopening kept its exact rectangle. |
| On | Off | A drag to Mainhand succeeded and survived reopening. On the reverse gesture the native map started moving, but ended at its original Mainhand location. Mouse release occurred over the Character panel and the observer saw no native stop call. |
| On | On | The Mainhand drop survived reopening. A normal return gesture left the map on Mainhand. |

The reverse gesture at the same physical starting point moved the title to the portrait screen with Offhand disabled. On `076d758` it also succeeded when the map started outside Blizzard’s panel slot. A source fixture using the actual installed OneForAll mover and its show callback reproduced the failure with the slot occupied. While OneForAll still held the mouse, Offhand removed the map from that slot to keep it open on the workspace. The resulting hide/show let OneForAll reapply its previous position. Runtime `db221ab` defers the slot change until the button is released. The regression also covers a Ctrl–right-button resize and a stale movement flag after release.

**Physical retest on `db221ab`.** With Move on and Resize off, the map started in Blizzard’s occupied left panel slot. The return drag moved it to the portrait screen. The observer recorded OneForAll’s native stop before Offhand hid and reopened the map, and OneForAll saved the new position. Both directions survived reopening. At the inherited 106.9% scale, the map is 9.14 units wider than this portrait screen even with its left edge at zero. With both switches on and OneForAll set to 90%, the full map fit on the portrait screen at (83.70, 531.90), size 931.50 × 480.60. It kept the position through reopen and moved back to Mainhand at the same size. Both runs recorded zero Lua errors, blocked actions or forbidden actions.

**OneForAll 6.5.0 on the final `404feb4` package.** With Move enabled and Resize disabled, physical drags moved the title in both directions and both placements survived reopening. The reopened portrait map measured (0, 443.58, 1106.28, 570.78). On Mainhand it measured (1534.89, 389.07, 1106.28, 570.78). The captured native stop preceded Offhand’s panel-slot change. At the vendor’s inherited scale of approximately 107%, the map remained 9.14 units wider than the portrait display. Players can give Offhand control of destination fitting by turning both OneForAll switches off, or use OneForAll’s resize control to choose a smaller fixed scale.

## Cold starts with the paired Companion

On `db221ab`, OpenMap, Character and the separate native backpack returned to their exact workspace rectangles and Collections stayed closed under both timings. With a span after world entry, the 4000 × 2560 canvas appeared at 13.699 seconds and the panels matched by 14.725 seconds. With a span at character selection, the canvas was already spanned at login and the panels matched by 1.850 seconds.

The detached chat check exposed a separate failure with Prat 3.9.117 loaded. At baseline logout, ChatFrame4 was visible and undocked, its rectangle was (295.70, 679.30, 430, 120), and the Default account profile saved its top-left at (295.70, 799.30). The late-span process had already lost that saved entry by its first login sample. After spanning, the tab was still visible and undocked at (181.93, 417.93, 430, 120). A second temporary tab was a docked control. The early-span test inherited the missing record, so that run alone cannot establish whether an independently seeded early-span login loses chat.

A startup trace captured the correct native profile and an older Companion recovery copy, both with revision 468. The recovery copy lacked the tab. Offhand selected that copy before either Prat or native chat-close callbacks processed the tab. In a replay with the same saved files, the profile exceeded the bounded backup’s 5,000-entry limit. The disk layout had changed while its revision stayed at 468. Runtime `db973d5` advances the disk revision even when the backup cannot fit. For existing equal-revision saves, a complete disk placement profile for the confirmed current character wins. Empty position tables also remain authoritative after a deliberate redock. The regression covers missing or invalid disk files and newer recovery copies.

With the same original files on `db973d5`, startup selected the correct disk profile and retained ChatFrame4 through configuration. A second trace then caught a different deletion. While Blizzard was still reconstructing a chat slot, its `FCF_Close` callback ran twice before login. Offhand treated this as a player closing the saved tab. By the time the detached tab appeared, its saved position was gone. The vendor source also shows a close call during an ordinary chat-window update when the custom slot is temporarily hidden. [Forever floating chat update](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua#L517)

Runtime `e2ef489` waits for the native slots to populate at login before retiring a placement in response to those startup closes. A visible detached tab keeps its placement. An explicitly closed or redocked tab releases it. The focused regression exercises a genuinely unused slot, a visible detached slot, a redock, an inconclusive response and a close after startup.

**Migration retest.** Using the same two revision-468 inputs, `e2ef489` selected the captured native SavedVariables. Both early close callbacks ran. The original placement (295.70, 799.30, 430, 120) survived configuration, login and logout. ChatFrame4 remained undocked and returned to the exact original rectangle (295.70, 679.30, 430, 120) after spanning. A setup run with a genuinely newer revision-471 recovery file was excluded from this equality test.

A two-tab run exposed a second order of native events. The saved positions survived initialization and the early close callbacks, but the client's `PLAYER_LOGIN` arrived before either custom slot was named or shown. The later chat update populated both tabs after entering the world. Treating the temporary hidden flag at login as proof of closure removed their saved positions on `e2ef489`. This is why the two-tab check needs actual native visibility, dock membership, the Offhand saved position and the final frame rectangle for each tab.

`404feb4` keeps a saved placement dormant while its native slot is empty. It waits for the native name, visibility and dock membership across either chat update event. It can then restore a detached tab, or release the saved position when that slot is explicitly closed, redocked or reused. The empty placeholder stays closed throughout.

**Two-tab retest on `404feb4`.** With Prat 3.9.117 loaded, two native custom tabs were physically undocked and placed on opposite screens. Each restart was independently seeded from the same measured baseline. Both tabs stayed visible and undocked after spanning, with their original rectangles and their corresponding saved placements.

| Detached chat | Baseline rectangle (left, bottom, width, height) | Span after world entry | Span at character selection |
| --- | --- | --- | --- |
| ChatFrame4 on portrait | 219.51, 1157.01, 430, 120 | Exact match | Exact match |
| ChatFrame5 on Mainhand | 2268.28, 522.35, 430, 120 | Exact match | Exact match |

OpenMap 0.8.15, Character and the separate Blizzard backpack returned to their original rectangles in both launches. Collections stayed closed. In the late-span case Companion spanned at 12.500 seconds after login and all three rectangles matched by 14.083 seconds. Spanning at character selection restored the rectangles by 2.835 seconds after login. The 41 observations recorded no Lua errors, blocked or forbidden actions, or dropped samples.

After the early-span check, physically dragging ChatFrame5 to General removed its saved Mainhand position and left ChatFrame4 unchanged. The Character panel covered ChatFrame4’s tab. An identity-checked call to Blizzard’s native close function closed that test tab and cleared its saved Offhand position. ChatFrame5 remained docked. The tab context-menu click itself is unverified.

## Dialogue UI and the Goldtooth quest marker

The reward picture shows Dialogue UI's Footman Tunic tooltip, its item model, Shift comparison and a Forever Leveling BiS contribution. A replay used Dialogue UI's actual callback registry and tooltip processor from CurseForge file 9666149 (release label 1.0.7 d, TOC 1.0.7 c) with the actual BiS 1.7.1 integration. The fixture supplied the item content and simulated frames. Offhand registered once, observed the layout again after BiS added its lines, and left visibility with Dialogue UI. The geometry tests cover the visible model extending above the tooltip at a different scale and a comparison taller than Mainhand. An oversized comparison keeps its top visible. The reward was unavailable at the test character's location, so acceptance on the reporter's stacked screens remains open. [Dialogue UI release](https://www.curseforge.com/wow/addons/dialogueui/files/9666149) · [Forever Leveling BiS release](https://www.curseforge.com/wow/addons/forever-leveling-bis/files/9859818)

The other picture shows a world-navigation beam with a quest name and yardage. The reporter describes clicking a quest on the map. Native quest navigation, Waypoint UI and DaylightUI Quests can all display markers for the same tracked quest. Their frames have different owners. To identify the renderer, run the following command with the marker visible outside combat. A visible element with positive effective alpha is a candidate. If two qualify, toggle one addon's marker and select the same quest again. [Discord description](https://discord.com/channels/1491522138371391691/1551335554787057694/1576740682649968760) · [Screenshot follow-up](https://discord.com/channels/1491522138371391691/1576741821587922985/1576747342940606474) · [Forever navigation source](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_QuestNavigation/SuperTrackedFrame.lua#L161) · [Waypoint UI beam](https://github.com/Adaptvx/Waypoint-UI/blob/9d05f078af5ebd53c9d14c6d7eca627e0ea055ba/Code/Waypoint/Waypoint.lua#L183)

```lua
/run for _,n in ipairs({"WUIWaypointFrame","WUIPinpointFrame","DaylightUIQuestMarker","SuperTrackedFrame"}) do local f=_G[n];local p=f and (f.Beam or f.dist or f.DistanceText or f);print(n,p and p:IsVisible(),p and p:GetEffectiveAlpha()) end
```

The Discord follow-up through 02:29 CET on November 30 contained requests for the full diagnostic and for the name of the marker addon. The reporter had supplied neither by that time. The renderer remains unknown. [Request for diagnostic](https://discord.com/channels/1491522138371391691/1576741821587922985/1576747915727085699) · [Request for marker owner](https://discord.com/channels/1491522138371391691/1576741821587922985/1576764568640692285)

## Test environment and remaining acceptance

During testing, an independent addon update changed 57 installed addon folders, including OpenMap 0.8.13 to 0.8.15, OneForAll 6.2.16 to 6.5.0, and Questie 12.14 to 12.16. The provider rows identify the versions actually exercised. The Questie result above covers its map integration. Its separate tracker report also involves opening Character, Spellbook and the Game Menu.

In one excluded harness run, chat lost focus and input reached the game. The character moved slightly within the same area, from approximately (52.2, 71.6) to (52.01, 71.59).

Before relaunching the original setup, all 390 restored WTF files and 194 restored Offhand files matched their backups. The original portable Companion executable and INI also matched. All five temporary test addon and observer folders were removed. WoW returned to its original 4000 × 2560 span with the same character, and the original OneForAll Interface page showed Move and Resize off. Discord regained foreground focus and Battle.net was minimized. The independent addon updates were preserved, and the character remained at its slightly changed in-zone position.

The final compatibility check matched every source fingerprint for both workspace restarts. Its sole stale live record covers Escape with the separate Blizzard backpack during trainer gossip, ordinary Inspect and early-shown Inspect. Thirteen files in that scenario changed since its prior run. The user deferred these interactions until a suitable trainer and friendly player are available. The stacked-display reward tooltip still needs reporter acceptance, and the Goldtooth beam still needs an identified frame owner.

## December 1 follow-up on the Goldtooth pillar and reward comparison

The reporter identified Waypoint UI. Their full diagnostic records Forever 1.60.1.71139, Offhand Beta 45 and Companion Beta 5. The verified 3840 x 3600 canvas contains the 3840 x 2160 game at (0, 0) and a 2560 x 1440 workspace at (662, 2160). The WorldFrame matches the plan. The reporter can read the item when Offhand is disabled. Their diagnostic contains neither the third-party addon versions nor a capture of the hovered reward. The Edit Mode profile mismatch by itself does not explain either symptom.

Waypoint UI 1.7.5 attaches its marker to the moving navigation frame and draws a 500-unit beam above the icon. The candidate clips the waypoint root through a Mainhand-sized parent, preserving its vendor navigation anchor. A simulated test covers an absent addon, repeated geometry updates, combat deferral, unspanning and an external parent change. Native animated clipping and right-click interaction remain to be checked. [Waypoint UI layout](https://github.com/Adaptvx/Waypoint-UI/blob/9d05f078af5ebd53c9d14c6d7eca627e0ea055ba/Code/Waypoint/Waypoint_UI.lua#L30-L65)

Dialogue UI's anonymous reward tooltip ignores parent scale. Beta 45 repositioned its root and included the protruding model in the bounds calculation. With a visual taller than Mainhand that preserved the top while the last rows could remain outside. The candidate fits the private tooltip and model together, remeasures after scaling, and restores the vendor scale when the hover ends or confinement is disabled. The Lua test exercises the reported geometry, a growing and shrinking comparison, and restoration with the reward visible. Root panel size and hovered tooltip size are separate observations. The attached full report does not measure the quest panel during dialogue. [Dialogue UI release studied](https://www.curseforge.com/wow/addons/dialogueui/files/9666149)

For visible acceptance, track Goldtooth with the camera angled so the beam meets the upper edge of the lower monitor. The icon should track the same target and the upper display should stay clear. At a quest reward, hover a dressable item with comparison off, then on. Verify the whole preview and last comparison row, move to a short tooltip, and repeat after unspanning. If the quest panel itself crosses the seam, capture it separately from the hover. The candidate's `/offhand diag debug` reports pillar clipping and the visible reward tooltip's scale and model state.

The quest panel has a separate positioning path. Dialogue UI reasserts a center-relative offset during layout and its Unfold animation. Beta 45 retained that offset when switching the anchor to Mainhand. The candidate limits the offset to the space around the full panel and reduces scale only when the panel itself exceeds Mainhand at its normal adjusted scale. A simulated stacked layout exercises both orientations, an oversized panel, a widening Mainhand, and restoration of the last vendor offset after unspanning. The debug report includes quest-panel overflow at each edge in UIParent units. A capture with a real quest open remains necessary to attribute the reporter's panel behavior.

## December 1 follow-up on the quest label, narrator animation and map edges

Tested on Forever 1.60.1.71139 with a 2560 × 1440 Mainhand and an offset 1440 × 2560 workspace to its left. The reporter uses a workspace above Mainhand.

- **Waypoint UI 1.7.5.** Placed its real pinpoint at the top edge of Mainhand and rendered “Camping 101: Mining” and “Ready for turn-in.” After layout, both lines were readable. The card top was 1101.7142 against a Mainhand top of 1101.7143 UI units. The arrow remained attached and the decorative diamond stopped at the edge. The reporter had already confirmed the earlier pillar fix.
- **DialogueUI 1.0.7c with Spoken 3.13.2.** Started Spoken’s native paper transition directly using the quest panel. All four initial edges matched the quest panel within 0.001 UI units. The measured midpoint and default resting position were inside Mainhand. This exercise left quest progress untouched. The exact turn-in event and the reporter’s installed Spoken version still need confirmation.
- **OpenMap 0.8.15 with OneForAll 6.5.0.** Kept Move Blizzard windows enabled for two physical title-bar drags. With Auto-Fit off, OpenMap retained a deliberate gap of 3.62 UI units on the left and 4.95 at the top after reopening. With Auto-Fit enabled through the map scale setting, the same drop snapped to the top-left corner. After reopening, the horizontal gap was zero and the vertical gap was 0.16 UI units, under one physical pixel. Lua coverage also exercises an intentional gap outside the snap distance and the two movers’ save order.

Moonweaver subsequently turned in Crab Season (quest 93317) to Nyalah Brightfire with DialogueUI and Spoken loaded. The reward panel stayed on Mainhand and closed after completion. The observer saw the greeting, progress, reward, turn-in and closing events. Spoken had no active narration and produced no moving paper samples during this quest. This verifies the real turn-in path. The animation measurements above come from explicitly starting Spoken’s transition. A naturally narrated turn-in on the reporter’s stacked screens is still open.
