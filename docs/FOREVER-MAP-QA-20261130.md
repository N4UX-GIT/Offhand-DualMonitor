# Forever map and Dialogue UI investigation

On November 30, 2026, the Beta 45 investigation reproduced two failures on Forever 1.60.1.71139. The physical setup had a 2560 × 1440 game monitor and a 1440 × 2560 portrait workspace to its left. The top of the portrait display extended above Mainhand. Measurements below use UIParent units. The reporter's Dialogue UI screenshots show a different, stacked layout.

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

All 171 Lua suites and 18 Python tests passed. The map geometry fixtures include 18 combinations of centred, stacked and corner workspaces with different frame scales. Vendor fixtures executed the installed OpenMap 0.8.13 (API 1.4) and the official 0.8.15 release (API 1.5) with OneForAll 6.2.16. Both passed native title drag, hold, fitting, reopen and OneForAll’s next-frame restore. The 0.8.15 fixture also exercised a simulated arena and the disabled window-placement module. The live client used 0.8.13. [OpenMap 0.8.15 release](https://github.com/openmap-world/openmap/releases/tag/v0.8.15)

The current paired ZIP for runtime revision `db221ab` has SHA-256 `71eccd6328795251eeaf56e5c3abdef6fd100d81bf377f451d0be091124a8dc1`. All 194 addon files match the standalone archive and its Git revision. The previous paired ZIP used for the rows marked `076d758` has SHA-256 `f100e01cfdedea9993adc13100f2dbbf40d2ee7c01cdf36caf7bc82a805b70de`. Both builds contain the same portable Companion 2.1.9-beta.5 executable, SHA-256 `3f6c0dd4d66ad1c272cf25144e55615ef4052b7f152229113daf9cdbca34c2d2`. A separate WinForms test disposed that executable’s dashboard and activity log, then invoked the queued callbacks. All callbacks returned, polling stayed stopped and the RichTextBox handle stayed disposed.

### OpenMap drag on the corrected reload path

These are physical title-bar drops on `076d758` with OneForAll Move and Resize both off. The tester enabled Auto-Fit and dragged without pressing Auto-Fit again. Each recorded rectangle was identical after closing and reopening with M. The native movement observer saw the drop and the settled position two seconds later. These samples recorded zero Lua errors, blocked actions and forbidden actions.

| Destination | Scale | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: | ---: |
| Portrait workspace from Mainhand | 89% | 0.00 | 762.39 | 1073.14 | 642.81 |
| Mainhand from portrait | 149% | 1254.98 | 5.96 | 1791.55 | 1073.14 |
| Low drop on Mainhand | 149% | 1110.98 | 5.96 | 1791.55 | 1073.14 |

The combined `db221ab` retest exercised the rendered **Move OpenMap to Offhand** and **Recover OpenMap title** buttons, explicit Auto-Fit, both native title-drag directions, and the low same-screen drop. The map fit inside all four edges and every final rectangle survived reopening. In a fresh process with OneForAll absent, a different saved OpenMap size stayed at its manual 100% during Move and Recover. After selecting Auto-Fit, transfers used 101% on portrait and 160% on Mainhand, with the same containment and reopen result. The observers recorded zero errors, blocked actions or forbidden actions.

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

## Cold starts with the paired Companion

On `db221ab`, OpenMap, Character and the separate native backpack returned to their exact workspace rectangles and Collections stayed closed under both timings. With a span after world entry, the 4000 × 2560 canvas appeared at 13.699 seconds and the panels matched by 14.725 seconds. With a span at character selection, the canvas was already spanned at login and the panels matched by 1.850 seconds.

The detached chat check exposed a separate failure with Prat 3.9.117 loaded. At baseline logout, ChatFrame4 was visible and undocked, its rectangle was (295.70, 679.30, 430, 120), and the Default account profile saved its top-left at (295.70, 799.30). The late-span process had already lost that saved entry by its first login sample. After spanning, the tab was still visible and undocked at (181.93, 417.93, 430, 120). A second temporary tab was a docked control. The early-span test inherited the missing record, so that run alone cannot establish whether an independently seeded early-span login loses chat.

## Dialogue UI and the Goldtooth quest marker

The reward picture shows Dialogue UI's Footman Tunic tooltip, its item model, Shift comparison and a Forever Leveling BiS contribution. A replay used Dialogue UI's actual callback registry and tooltip processor from CurseForge file 9666149 (release label 1.0.7 d, TOC 1.0.7 c) with the actual BiS 1.7.1 integration. The fixture supplied the item content and simulated frames. Offhand registered once, observed the layout again after BiS added its lines, and left visibility with Dialogue UI. The geometry tests cover the visible model extending above the tooltip at a different scale and a comparison taller than Mainhand. An oversized comparison keeps its top visible. The reward was unavailable at the test character's location, so acceptance on the reporter's stacked screens remains open. [Dialogue UI release](https://www.curseforge.com/wow/addons/dialogueui/files/9666149) · [Forever Leveling BiS release](https://www.curseforge.com/wow/addons/forever-leveling-bis/files/9859818)

The other picture shows a world-navigation beam with a quest name and yardage. The reporter describes clicking a quest on the map. Native quest navigation, Waypoint UI and DaylightUI Quests can all display markers for the same tracked quest. Their frames have different owners. To identify the renderer, run the following command with the marker visible outside combat. A visible element with positive effective alpha is a candidate. If two qualify, toggle one addon's marker and select the same quest again. [Discord description](https://discord.com/channels/1491522138371391691/1551335554787057694/1576740682649968760) · [Screenshot follow-up](https://discord.com/channels/1491522138371391691/1576741821587922985/1576747342940606474) · [Forever navigation source](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_QuestNavigation/SuperTrackedFrame.lua#L161) · [Waypoint UI beam](https://github.com/Adaptvx/Waypoint-UI/blob/9d05f078af5ebd53c9d14c6d7eca627e0ea055ba/Code/Waypoint/Waypoint.lua#L183)

```lua
/run for _,n in ipairs({"WUIWaypointFrame","WUIPinpointFrame","DaylightUIQuestMarker","SuperTrackedFrame"}) do local f=_G[n];local p=f and (f.Beam or f.dist or f.DistanceText or f);print(n,p and p:IsVisible(),p and p:GetEffectiveAlpha()) end
```

The Discord follow-up through 02:29 CET on November 30 contained requests for the full diagnostic and for the name of the marker addon. The reporter had supplied neither by that time. [Request for diagnostic](https://discord.com/channels/1491522138371391691/1576741821587922985/1576747915727085699) · [Request for marker owner](https://discord.com/channels/1491522138371391691/1576741821587922985/1576764568640692285)
