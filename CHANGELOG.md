# Changelog

## Unreleased

- Forever addon updates (thanks to Kintrok): re-checked the bridges against the newest versions of the Forever top 200 addons, so windows those updates added open on Mainhand instead of on the seam or the far display. Gargul 9.0.2 (its rewritten windows are placed again, plus the master loot warning and the roll toast), Manners 1.17.3 (the moved ledger and bug report windows, first setup), BigWigs v434 (the proximity window), Books on Map Forever 3.0.3 (the explore guide and confirm window), Crafter's Journal 0.81 (the mail sales window and the Farming panels), Deadly Boss Mods 12.1.31 (the mod options dialog), DoesItDiePlus 0.9.175 (the preset picker), DungeonsForever 2.3.13 (the abbreviation window and the detached boss tracker), DungeonJournal 4.0.3 (the two route windows), Enhance QoL 13.34.2 (the AFK screen, loot warning, flight timer, tracker panel and chat windows), FojjiCore 4.1.43 (the buff bars, ready check, loot post and raid note windows), Forever Leveling BiS 1.23.1 (the tooltip editor and wish toast), Northern Sky Raid Tools (the boss preview bar), Polestar 0.5.1 (the guide window beside wider action bars) and Shortest Path Forever (its alert banner). Windows the player dragged are left where they are.
- Forever Dungeon Routes 1.9.0 on Forever (thanks to Kintrok): the new "Choose your design" window, which opens by itself once after login, opens on Mainhand instead of on the seam.
- New Forever integrations by Kintrok: GearScore Forever, GoldScout, InFlight Taxi Timer and Kiwi Farm.

## [2.1.5-beta.56]

### First setup and recovery

- Start with `/offhand guide`, check your backup and choose a placement method. The guide stays on Mainhand as WoW spans. Short illustrated steps repeat automatically. Turn on Reduce Motion in Appearance for still previews.
- On fresh Forever setups, try the map on Offhand at confirmation when offered, or continue directly to HUD setup.
- Preview missing windows before recovery. Offhand looks for room to keep recovered windows of the same size visible together.
- Keep the selected Forever workspace layout when stale recovery data from another profile exists. Improve EllesmereUI import and rollback.

### Titan Panel

- Prevent an auto-hide row from staying open after a reload with the pointer on the Offhand edge.
- Fit both top and bottom rows and their auto-hide areas to Mainhand at your Titan scale. Disable Titan Panel Offhand and reload to use the built-in support.
- Keep custom short bars in place when Titan temporarily moves them to a smaller screen edge during login or reload. If an earlier version already saved a displaced bar, move it back once.

### Attune on Forever

- Return the Attune tracker to Mainhand when its saved position is completely offscreen. Trackers that are even partly visible on Offhand stay where you put them.

### DefaultUI++ 0.8.8 on Forever

- Center the stock DefaultUI++ action bar on Mainhand when spanning two displays.
- Preserve manually positioned DefaultUI++ bars through a reload, Restore Window and re-span.
- Check the reviewed DefaultUI++ release in CI so a provider update triggers compatibility review.

### Forever Dungeon Routes 1.8.0

- Keep the boss explanation pop-up on Mainhand. Thanks to Kintrok.

## [2.1.5-beta.55]

### Recovering your Forever HUD after Beta 54

- Direct upgrades from Beta 53 keep the saved HUD scale, including the old 70% default. New keyboard and mouse profiles follow WoW’s scale.
- If Beta 54 recorded automatic sizing and 70% together, **Check your HUD size** offers a 15-second preview on Mainhand. This can also appear after rolling back to Beta 53. Choose **Save 70%**, **Keep automatic**, or **Later**. Each profile has its own decision, shared by the characters that use it.
- If you have already moved frames, compare sizes before making more edits. The scale choice leaves profiles in place and cannot undo later edits. Revisit the choice at any time in **/offhand → Display setup**.
- Fit the active generated Modern HUD when switching monitors or restoring the window. Keep the swing timer, XP bar, menu, bag slots and personal resources aligned with the game display. Avoid a misplaced Blizzard action bar setup reminder when another addon owns the bar.
- Reduce competing updates to EllesmereUI raid frames and keep oversized Chattynator windows clear of the seam. Improve DefaultUI++ placement on portrait and landscape layouts.
- Keep Guild & Communities messages at their usual size after resizing. Restore hotkey, macro and item count sizes on DefaultUI++, EllesmereUI and ElvUI action bars when spanning or restoring the WoW window.
- Keep ElvUI quest headers and objective text at their usual sizes when switching screens. Restoring a single window also keeps the tracker rows from overlapping. The map scale still controls the entire Map & Quest Log window.
- Adjust floating damage, healing and XP text from 25% to 150% in 1% steps. The default stays at 100% and saved choices carry over. Search for damage numbers or critical hits to find the setting.
- Click **Preview** beside **World text fine tuning** to compare approximate sizes for normal hits, critical hits, healing and XP without entering combat.
- The HUD size prompt uses your theme's border. What's New includes the archived Beta 54 changes, updated scaling guidance and the new placement fixes.

### Maps, tooltips and windows

- Keep OpenMap in place when resizing it with an EllesmereUI Shifter pin. Keep the first EllesmereUI damage meter on Mainhand when it uses its default position.
- Prevent a fixed EllesmereUI player tooltip from flashing near the middle of Mainhand before reaching its corner outside combat.
- Stop reopening empty battleground scoreboards and results after changing zones or reloading. Saved window positions are preserved.
- Place the battleground queue and leave prompts on Mainhand as they open. Refresh the Blizzard workspace map on entry and return when it still shows the previous player zone.

## [2.1.5-beta.54]

### Forever display changes and setup

- Use WoW’s one-screen UI scale by default with a keyboard and mouse. The **WoW** button under **Display setup** and **Reset** in setup restore that behavior. To keep a fixed 70% from an older profile, select 70% again.
- Keep the native scale as the starting point when displays have different heights. Correct oversized dialog fonts and World Map navigation labels after resizing without changing the player’s text size setting.
- Wait for the display size and scale to agree before applying the layout. Reduce duplicate adjustments to nameplates, world text and HUD frames during a resize.
- Name the active HUD addon in character setup and profile review. Avoid offering a saved copy from the wrong HUD addon after a switch.
- Offer **Use Modern** for a recognized layout whose addon is disabled. On a matching span, offer the remembered Mainhand copy where available. When Blizzard takes over more frames, offer **Restore and refresh** with a backup alongside **Restore Saved Layout**.
- Keep recovery prompts at a usable size, let Escape dismiss a keyboard restore offer and avoid showing span guidance on one screen.

### Blizzard Modern and Edit Mode on Forever

- Fit Modern’s action bar rows, right-side bars, bag and menu area, side columns, party controls and unit frames to the game display. Preserve the native spacing of linked rows and respect manual positions when refreshing recognized copies.
- Keep default player and chat positions on Mainhand while a layout refresh is pending after disabling DefaultUI++. Recheck placement after changing layouts and leaving Edit Mode.
- Recenter spell alerts, personal resources, external defensives and supported cooldown viewers. Keep the Edit Mode manager and cooldown layout and import dialogs within reach.
- Correct misplaced zone names, boss banners, event and loot alerts, combat text, ready checks, role prompts and countdown effects. Release temporary adjustments on return to one screen.
- Reduce false repair warnings for empty boss frames and raid warnings fully visible across adjacent monitors. Clarify when **Repair HUD** and **Not Now** are appropriate.

### HUD addons on Forever

- **DefaultUI++** adds support for 0.8.7. On reviewed 0.8.5 and 0.8.7 modules, adapt supported preset positions to display changes. Track the screen used for fitted positions, recognize older Centered copies and leave manually moved positions under DefaultUI++ control.
- Improve the nine DefaultUI++ layouts across monitor sides, scales and wide spans. Correct overlaps involving unit frames, bars, group grids, the Info Bar, Dispel, meters, loot and tooltips. Keep Move Frames, options panels and their controls reachable.
- Reduce repeated DefaultUI++ layout calculations during chat resizing. Improve chat width and placement on wide spans and reduce jumps on layout changes and Edit Mode exit. Recheck cooldowns when DefaultUI++ loads them late or changes their size.
- Realign the DefaultUI++ small map’s terrain after a display or HUD change without resetting zoom or follow settings. The small map can still hide while the full map is open.
- **DaylightUI** uses its own profile and account layout during setup. **Apply and reload** creates or reuses a Mainhand copy. Keep DPS/Tank and Healer arrangements distinct. Improve units, raid groups, chat, cooldowns, leader tools, loot, combat text, alerts, editor handles and the unlock toolbar.
- **EllesmereUI** preserves the selected Forever Classic, Classic Center, Healer Hub, Low Profile or Wide Angle layout more closely. Improve linked bars and units, raid frames, meters, chat, reminders, the setup window and Unlock Mode. Reuse recognized profile copies and avoid applying the same display offset twice.
- Reduce stale chat positions when a HUD addon takes control or hands chat back to Blizzard.

### Pop-ups and panels on Forever

- With popup redirection on, extend combat placement to group join requests, role selection, binding loot and confirming loot rolls. Keep stacked prompts together. One blocked frame no longer prevents a different eligible invitation from moving. Protected or restricted prompts may wait for combat to end.
- Return the Blizzard map to its single-window position and scale after restoring WoW. Respect map addons that manage their own scale.
- Remember an explicit **OpenMap** move to Offhand even if the Blizzard map previously had a saved Mainhand position. Recover the workspace with the quest log expanded or collapsed.
- Reduce the combined Blizzard backpack’s initial jump to the wrong screen. Improve **Baganator** placement when the bag loads late, takes over an open bag or reopens across the seam. Respect a new manual drag.
- Keep detached **Chattynator** windows in reach after restoring a smaller window without replacing their saved workspace positions.
- Remember keyboard closes for Group Finder and Collections across reloads while retaining their positions. Switching tabs keeps the panel open. Recognize number pad bindings for the map and bag keep-open settings.
- Suggest a scale in chat when the Character window and side tabs cannot fit and a smaller supported size will work. Set **Map & windows > Character window scale**, then drag the window back.
- Avoid the LibQTip hook behind a **Decursive** tooltip error.

### Known limitation

Resizing after opening Collections can pause Forever on some DirectX 12 systems. Closing Collections and running `/reload` before resizing helped on the affected test PC. Windows Companion 2.1.9 Beta 9 is unchanged.

## [2.1.5-beta.53]

- Label all configured workspaces and keep Character on its chosen side of a seam.
- Fit all nine DefaultUI++ 0.8.5 presets on Forever, including the role Info Bar, group frames and hidden pet bars. Apply group placement immediately.

## [2.1.5-beta.52]

### HUD layouts on Retail and Forever

- Retail players using keyboard and mouse can now save and link HUD copies under **Edit Mode > Layout > Offhand Layouts**.
- On either client, start the guide on one screen with your HUD saved. After spanning, choose **Create Mainhand HUD Layout**. If both HUDs can be captured and the library is empty, Offhand saves and links **One screen** and **Two screens** automatically. Existing libraries and Blizzard layouts stay in place.
- After resizing, confirm **Apply** before editing. The first load needs a free Blizzard character slot. Offhand reuses that slot for other copies with the same input style. DefaultUI++ and ElvUI keep their own profiles.
- Restoring the window while the final setup tip is still open now shows the linked one-screen offer.
- On Forever, if you enable Baganator while the combined Blizzard backpack is open on Offhand, Baganator now opens there after reload even if you never moved the backpack.
- On Forever, starting logout or quitting dismisses the pending layout offer so Blizzard can handle the countdown and its **Cancel** button.

### DefaultUI++ on Forever

- The fitted HUD preview now supports matching DefaultUI++ modules on 0.8.4 and 0.8.5 as well as 0.8.2. It tolerates small rounding differences when reading the minimap anchor. If the game display ends below the top of the span, it also proposes centering the default info bar at the top of that display. Custom info bar positions stay put.
- Review the proposed moves and activate a new profile to use them. Switching Offhand layouts leaves the selected DefaultUI++ profile in place.

### Windows Companion

- The Complete bundle pairs the addon with Windows Companion 2.1.9 Beta 9. With monitoring on, it can reselect a single matching Forever client after a quick restart. It includes a first-span confirmation, a low-memory check, a 13-step tour and a globe for language selection. The minimum supported Companion version is unchanged.

## [2.1.5-beta.51]

### Forever layouts

- Save separate HUD copies under **Edit Mode > Layout > Offhand Layouts**. Link a copy and optional panel preset to each display mode. After resizing, confirm **Apply** before editing. Reload when prompted.
- Importing existing layouts is optional. Original Blizzard layouts stay in place. Applying copies uses one shared character slot per input style. If the working slot disappears on login, Offhand can offer the linked copy again.
- Offhand keeps the character's saved layout library when loading Companion recovery data. DefaultUI++ and ElvUI continue to manage their own profiles.

### Workspace and map

- On Retail, the reagent bag opens beside the combined backpack when you return to a single window.
- On Forever, closing the backpack cancels pending attempts to reopen it. Offhand waits for combat to end before retrying a delayed restore.
- After a reload or instance transition, Offhand checks for a shifted workspace and realigns its background without changing your UI scale.
- OpenMap scaling and recovery now recognize both quest log width settings in 0.8.19, including when the quest log starts closed. Offhand keeps the saved size intact when the active width setting conflicts with an older workspace snapshot.
- With Auto Fit on, widening the quest log while OpenMap is open now refits the window if it spills off the monitor. `/offhand recovermap` brings the whole window onto Mainhand, including the bottom edge on shorter displays.
- For support, run `/offhand diag dungeon capture` before a pull or `/offhand diag merchant capture` before speaking to a vendor. Repeat the command without `capture` to read the results before reloading. The trace stays in memory for this session. These diagnostics are for investigating timeouts and missing merchant windows.

### Addon compatibility

- On Forever, review DefaultUI++ and ElvUI frame positions in HUD preview before creating a profile. Display links leave each addon's profile selection alone.
- Offhand now checks more addon window moves before remembering them. If an addon changes a window during placement, Offhand leaves the new position alone. Support can trace startup, layout and secondary window failures with `/offhand diag addons`.

- Offhand pauses repeated failed background operations and retries them independently. The addon window browser flags changed identities and placement conflicts. Saved placements remain available for review when an addon replaces a window.
- Use `/offhand diag addons` to check recent integration problems or add a folder name for a focused report.
- On DaylightUI 2.8.6 for Forever, **Apply and reload** creates or reuses a separate profile aligned to Mainhand. If DaylightUI cannot switch profiles, Offhand stops without rewriting your original layout. Thanks to Kintrok for [PR #211](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/211).

## [2.1.5-beta.50]

Paired with Windows Companion **2.1.9-beta.7**.

### Forever and Gamepad UI

- Incoming healing and regeneration text starts near your character on Mainhand when the display sits above the bottom of the spanned window. Offhand leaves Blizzard's shared scroll coordinates untouched to prevent a combat text error during healing.

- In Forever's Gamepad UI, closing a merchant can return control to your character when a backpack was already open on Offhand. Switching focus to the backpack yourself keeps normal bag navigation.

- In Forever's Gamepad UI, the in-game Store now fits on Mainhand with room for the Close prompt.

- In Forever's Gamepad UI, the action bar editor opens on Mainhand with its preview bar along the bottom. Offhand now checks the loot window's position on the first frame after it opens to reduce the initial jump.

- On Forever in Gamepad UI, Baganator can reopen a persistent Offhand backpack after combat while you keep control of your character. The native Items list and its button prompts now aim for the center of Mainhand. Default focus and navigation hints follow Mainhand's upper-left corner.
- Added OpenMap 0.8.18 to the reviewed versions for restoring custom map sizes and the quest pane.

- On Forever, enable **Align Gamepad Aim** in Companion Beta 7 to keep controller hover and pings on Mainhand while using two full displays or a saved Secondary Area. **Span WoW Now** and auto-span remember this setting. Clear it and span again to return to the ordinary layout. Before saving the preference, Companion previews the extra window pixels for your displays and explains the possible FPS cost. Switching between the Gamepad and keyboard interfaces in Forever now prompts you to re-span when the current span suits the previous mode. Baganator’s inventory and Chattynator’s primary chat window stay visible when padding would hide its saved screen-edge position. Pending HUD recovery waits for the setup guide or calibration wizard to close.

- In **Display setup**, adjust WoW's render scale and watch the FPS counter as you compare settings. Supported clients offer presets at 75%, 85% and 100% within their graphics limits.
- Fitting a character HUD to a shorter Companion span preserves the original full-height HUD for use when you return to that layout.
- If a VSync change on Forever strands the window at the edge of Offhand, Companion Beta 7 can return it to Mainhand. Choose **Span WoW Now** to span again.

### Setup, Wrath and addon compatibility

- Beta 50 includes shared guide resizing and setup restart, clearer single-window recovery, and stock Wrath chat, buff and action-bar placement fixes. The Warmane reporter confirmed the span and UI, then confirmed both Dominos and Bartender4 action bars in Test 6.

- Questie 12.19 on Forever (thanks to Kintrok): the rebuilt My Journey window, and the "Add New Adventure Note" and "Import Journey data" windows opened from it, now open in the middle of Mainhand instead of on the seam. Questie saves no position for them, so they landed on the seam in every session. A window the player dragged is left where it is.
- Bridge helper (thanks to Kintrok): four new opt-in options in `Bridges/Shared/DefaultAnchors.lua` for bridge authors: one frame with several default anchors (`also`), an addon's own pooled popup dialogs (`NewPopupStack`), frames anchored with two points such as full-height strips (`NewPairFitter`), and saved positions kept by an addon in its own coordinates rather than anchor offsets (`saved.matches`). Existing bridges are unchanged.
- Forever addon updates (thanks to Kintrok): re-checked the bridges against the newest versions of the Forever top 100 addons and added the windows those updates introduced, so they open on Mainhand instead of on the seam or the far display. BetterBlizzFrames 2.2.5 and BetterBlizzPlates 2.2.7 (their dialogs no longer use the game's popup frames, plus three new option windows), DungeonJournal 3.0.4 (the small map), Enhance QoL 13.29.0 (the totem frame mover and the out-of-combat Class Buff Reminder), FojjiCore 4.1.0 (the profession tracker), Gargul 8.1.5 (the item data progress bar), Northern Sky Raid Tools (the main window, the layout editor panel and fifteen export, import and input dialogs), Polestar 0.4.5 (eight new windows), Spoken 3.14.0 (the history window; the Dialogue UI placement fix is active for 3.14.0 again), VuhDo 3.225 (the renamed debug output window) and What's Training? (the recipe sources popup). Windows the player dragged are left where they are.
- New Forever integrations by Kintrok cover Achievements, Angleur, Capping Battleground Timers, Crafter's Journal, CraftProfit, DarkMode, Does It Die, DoesItDiePlus, Mount Route Planner, Myslot, PallyPower, RareNet, Skillwright, SpellActivationOverlay and TrainerSpells.
- Offhand now splits long lists of optional addons so Forever loads the integrations for Books on Map Forever, DungeonsForever, Grid2, Guidelime, Lore Forever, OpenXP, Social Diary, Total RP 3 and Whisper Messenger reliably. Thanks to Kintrok for these bridges.
- Guidelime keeps its default guide at the right edge of Mainhand and its arrow at the top. Total RP 3 and DungeonsForever keep their centred prompts and offsets on Mainhand.
- Narcissus character equipment, stats and cinematic borders fit inside Mainhand when the two displays have different heights. Thanks to Kintrok for the Narcissus bridge.
- New Forever integrations by Kintrok help place Auctioneer dialogs, DandersFrames and DandersMover settings, the ForeverThreat meter, Manners windows and TellMeWhen groups.

## [2.1.5-beta.49] - 2026-12-09

Paired with Windows Companion **2.1.9-beta.6**.

### Features & improvements

- Forever Dungeon Routes on Forever (thanks to Kintrok): new built-in bridge (`Bridges/ForeverDungeonRoutes/Bridge.lua`). The addon's route window, small map, tracker, dialog, and weekly display stay off the seam at their defaults. Inside a dungeon the addon knows, the route window takes the place of a world map that was open on Offhand: same rectangle, same layer (bags can sit over it), same Escape protection, and the world map key toggles it instead of the world map. Leaving the dungeon gives the world map back. `/offhand dungeonmap on|off` switches the stand-in (profile setting, default on).
- DaylightUI 2.8.1 on Forever (thanks to Kintrok): counts the new stats panel (`sideW`) beside DaylightUI's inspect window as part of its resting width when keeping DaylightUI windows side by side on one monitor, so another window no longer lands on the panel. Checked the rest of the bridge against DaylightUI 2.7, 2.8, and 2.8.1; nothing else needed changing.
- OpenMap v0.8.17 and future-update resilience on Forever: added OpenMap v0.8.17 window-sizing support and preserved Offhand workspace snapshot position and scale restoration (plus custom size once confirmed) across future OpenMap updates after an unspanned `ResetWindow()`.
- Manual and Companion geometry fallback: falls back cleanly to an active `READY` Companion layout when a remembered manual canvas does not match the current window size, with a one-time chat notice pointing to `/offhand wizard` to switch permanently.

### Bug fixes

- EllesmereUI HUD Preview and 10.0.8 scaling on Forever: **Copy Offhand to EllesmereUI** projects untouched Edit Mode defaults (Minimap, Focus Frame, Boss Frames, Stance/Pet Bars, Action Bars 2-8, Cooldown Manager Essential/Utility/Buffs/Tracked Bars, Cast Bar, and Party/Raid Frames) plus BNet Toast and World Refresh Timer (`EBS_ShardTransfer`) onto Mainhand even when EllesmereUI modifies Edit Mode settings, strips preset metadata on save, or places edge-pinned frames near a display boundary; respects Unlock Mode visual overhang (`getInsets` and the World Refresh Timer minimize button) so Forever Square Minimap borders and title bars stay inside Mainhand; applies the active Offhand window theme border to the EllesmereUI HUD Preview dialog; and reloads EllesmereUI 10.0.8 unit frames and borders on `PP.mult` span shifts to prevent blank/disappearing target frames (with `EllesmereTargetLayers` diagnostics).
- Forever Gamepad Group Finder and UI panels: added `LFGParentFrame` (Forever's Group Finder window) plus 16 standard Blizzard UIPanel windows (Bank, Guild Bank, Class Trainer, Pet Stable, Stable, Inspect, Trade, Dressing Room, Item Text, Guild/Tabard NPC panels, Quest Log, Guild, Crafting, and Achievements) to Forever's Gamepad destination-panel adapter so they center on Mainhand with an independent drag handle instead of staying stuck in the top-left corner of Offhand.
- System status messages and cast bars: standard Blizzard Edit Mode layouts and `Repair HUD` now place and recover the player Cast Bar (`PlayerCastingBarFrame` / `CastingBarFrame`) onto Mainhand, alongside keeping `ActionStatus` ("Screenshot Captured", "Music on/off") and `OverlayPlayerCastingBarFrame` (profession and quest gather progress bars) centered inside Mainhand.

## [2.1.5-beta.48] - 2026-12-05

Paired with Windows Companion **2.1.9-beta.6**.

### Features & improvements

- Manual window setup: added an inline Offhand side picker, a pulsing golden corner drag arrow, and a far-edge alignment arrow on the first-time placement guide, along with clearer calibration and reload instructions, Windows titlebar/taskbar ready tolerance, and Mainhand top clamping for bordered mixed-height spans.
- HUD layout profiles: separate Companion (`Offhand Main - <Player>`) and Manual (`Offhand Manual - <Player>`) Edit Mode layouts can coexist per character, single-screen recovery clears automatically after a manual re-span, and Forever recovery and character setup prompts are deduplicated and name the active Offhand profile and available HUD layout.
- OpenMap on Forever: enabled Auto-Fit by default (`AUTO`) for new profiles so dragged or transferred maps automatically fit the destination monitor until a fixed percentage is chosen, and added camera-follow centering when tracking is enabled.
- Settings & What's New: moved **Panel layouts** under **Window placement** so **Profiles** stays focused on full account-wide Offhand setups; hid Companion-disabled manual geometry cards while Companion manages your layout; added Windows (Microsoft Store) and Linux (GitHub) Companion download options to the setup guide; and compacted the What's New dialog with centered symmetric footer actions (**Companion updates** and **Release notes**).
- Client support & localization: updated Retail/Mainline TOCs and Background Studio metadata for `12.2.0` (`120200`), clarified CoA-only 3.3.5a support across manifests and docs, and proofread/fitted all ten non-English translations across setup and settings.

### Bug fixes

- OpenMap workspace persistence on Forever: saved OpenMap's settled Offhand position, scale, and custom size so the map returns to its previous Offhand placement and size after OpenMap's unspanned `ResetWindow()` or across taller-to-shorter span shifts; detached all five Forever panel slots and preserved Escape handling for OpenMap out of combat; and respected external resize grips and `HoldWindow` docks.
- Forever Gamepad UI: restored contextual controller Back handling for map and bag footers so pressing B/Back returns to gameplay instead of closing panels or resetting bindings, and added `/offhand diag gamepad` transition capture diagnostics.
- DaylightUI 2.6.2 on Forever (thanks to Kintrok): kept the new Last Light death scene on Mainhand instead of spanning both monitors, added the new Guild window to DaylightUI's covered windows list, kept the cooldown spell tray anchored on Mainhand, kept DaylightUI bags open on Offhand when closing the auction house, mailbox, or merchant (including with Escape), and fixed a false Baganator conflict warning when DaylightUI's plugin shim is present alongside the Blizzard backpack.
- Forever bags & gameplay: carried open Blizzard backpacks across reloads when re-enabling Baganator, preserved open workspace backpacks and toggle-key state across re-spans and reloads, kept Forever Chat Settings on Mainhand, and properly scaled Forever dungeon party speech bubbles, outdoor bubble anchoring, party buff frames, and combat bag tooltips.

## 2.1.5-beta.47

- After first-time calibration, you can open Find Addon Windows immediately. Recently seen lists windows you have actually opened.
- Windows Companion 2.1.9 Beta 6 groups setup and loading-screen tips in the collapsible Span guidance panel. If WoW replaces its window after a graphics change, Companion identifies the process to reselect.
- On CoA, Addon Tools opens the tool chooser, DragonUI settings fit on Mainhand, and cursor settings explain when to turn Hardware Cursor off. Classic Stone retains its dark workspace background after reload.

### Improved addon coverage on Forever

- Find Addon Windows can list hidden alerts once an addon creates them. This includes supported text alerts and timer bars. Choose a placement to move one.
- Added built-in Forever bridges for 47 more of the most popular addons, including Deadly Boss Mods, BigWigs, Auctionator, Plater, Pawn, ALL THE THINGS, HealBot, VuhDo, Decursive, Prat, WIM, Gargul, Method Raid Tools, AtlasLoot, Atlas, HandyNotes, ForeverAuras and Spoken. Windows, alerts, timer bars and anchors those addons open at the middle, top, bottom or far edge of the whole screen appear on Mainhand while they are still at the addon's own default. Anything you dragged stays where you put it. [docs/FOREVER-TOP-100.md](docs/FOREVER-TOP-100.md) lists each addon and what is not handled. See the compatibility notes for the individual live checks and remaining scenarios.
- Tooltips and dropdown lists that addons build with the LibQTip and LibUIDropDownMenu libraries stay on Mainhand when they would have opened across the seam.
- MobInfo2's tooltip anchor now follows Mainhand on every character of the account, not only the one that first hovered it.
- With Speedy AutoLoot, a loot window it places at the top-left corner of the screen follows Mainhand.
- Windows that addons build with the Ace3 and LibWindow libraries (many options windows, and all of RCLootCouncil's) open on Mainhand instead of across the seam.
- DungeonJournal's journal, run log, trackers and dialogs open on Mainhand.
- Dropdown and right-click menus and addon tooltips that opened across the seam from Mainhand now stay on Mainhand.
- EllesmereUI: "Center on Screen" in Unlock Mode centres an element on Mainhand instead of on the seam, a DataBars bar is no longer pulled back to the middle of Mainhand when another window opens, and a new bar that was never placed starts at Mainhand's centre.
- Dialogue UI: the reward tooltip, the copy-text box, the quest-complete flyout, the group-ready alert and the book's screen shading stay on Mainhand, also with monitors stacked one above the other.
- Waypoint UI keeps the quest text readable at the edge of Mainhand while the pillar tracks its target. The off-screen arrow and the navigation overlay also stay on the game monitor when using their default placement.

### For addon developers

- The shared default-anchor helper accepts a `get` function for frames without a global name and a `when` condition per spot.
- Spots may also compute their default offsets (`default`), name the point whose shift applies (`delta`), re-fit a frame the addon re-anchors on every update (`refit`) and keep the addon's saved position at its default while Offhand holds the window (`saved` and `fitter:KeepSaved`). Fitters gain `Watch` and `Add`, and `Count()` no longer forgets anything.
- `Offhand.API.MatchesFrameRule(rule, frame)` lets a bridge ask whether another bridge's frame rule covers a window. The LibWindow bridge uses it to leave the world map and damage meter windows alone.
- Find Addon Windows now recognises the module folders of a bridged addon suite whatever their capitalisation.
- New shared helpers: `NewRectFitter` for frames an addon stretches over the whole screen, and `HookOnce` for post-hooks that must be installed exactly once.
- `Offhand.API.QueuePopupBounds(frame, getAttachedFrame, fitScale, spillOnly)`: with the new fourth argument `spillOnly` a popup moves only when it was opened from Mainhand and crosses its edge.
- A bridge's new `addons` field names the addon folders it covers, so Find Addon Windows lists its windows as covered even when the bridge id is not the folder name.

## [2.1.5-beta.46] - 2026-12-01

Paired with the published Windows Companion **2.1.9-beta.5**.

### Addon windows and alerts

- Find and remember eligible addon windows on Retail and Classic as well as Forever. Place fixed alerts on either monitor or drag an outline to save a custom spot. Reset restores their original anchor.
- On Forever, Beast Training Tracker’s alert can follow Mainhand or use a custom location even while hidden.
- On Retail and Forever, position Blizzard’s Leader Tools drawer on Mainhand under **Display & HUD > Leader Tools**, even while solo.

### Forever fixes

- The default backpack repairs a background layer that could obscure its items. The Friends list retains its upper portrait-workspace position when Escape opens the menu with Character open.
- Dialogue UI fits its quest panel and tall reward comparisons to Mainhand. Waypoint UI clips its quest beam at the game screen edge.

### Conquest of Azeroth

- Adjust cursor size after Span or Restore, center the game menu on Mainhand, and open the installed-addon browser from Addon Tools. DragonUI users can reach its Modules settings from the browser. CoA has a dedicated in-game guide page.

## [2.1.5-beta.45] - 2026-11-29

Paired with **Windows Companion 2.1.9-beta.5**.

### New features

- On Forever, open **Addon Tools > Find Addon Windows** and choose **Review windows**. Open a third-party addon's options and search by its folder name to see the window. Choose **Center default windows on Mainhand** for eligible centered windows. To save a custom spot on Offhand, open **Remember a Window**, drag the window into place, click **+ Add**, then **Done**.
- Find Addon Windows hides Offhand's own folder and lists 11 DaylightUI windows under the base, Bags and AuctionHouse folders, including before those windows open.
- In **Panel layout**, preview where a closed panel will open, or create a starter preset that places the World Map on Offhand and Character on Mainhand when eligible. Outside combat, cycle with the **Cycle Offhand panel presets** binding or `/offhand preset next`. Load a specific one with `/offhand preset load <exact name>`.
- Try 150% window size on a selected workspace and return to its previous size.
- In Windows Companion, **Test WoW Span** previews the selected arrangement for 20 seconds. Choose **Keep span** to save it, **Undo** to return immediately, or let the original window return when the trial expires.
- Added built-in Forever bridges for Beastfinder, EasyFishing, ForeverLedger, Gathercraft, MobInfo2, Questie (with QuestieTrace) and RareScanner. Windows, buttons and alerts those addons open at the middle, top or bottom of the whole screen, or against its right edge, now open at the same spot of Mainhand. The bridges yield to custom anchors. Offhand can still bring windows back into view if they extend above Mainhand into an unusable part of the layout. Each bridge activates when its addon loads. The QuestieTrace consent prompt and representative windows or alerts from all six other addons passed live span and single-window placement checks on Forever 71139. See the compatibility notes for tested versions and remaining gameplay cases.
- Companion test builds for macOS and Linux are available in the [Offhand Discord](https://discord.gg/J2P3SM6pAY).

### Improvements

- Move Blizzard’s small Zone Map to Mainhand or a workspace, including a map you previously placed by hand. **Let WoW place it** restores its former position.
- On Forever, the windowed World Map uses the destination monitor’s scale when dragged across the seam. OpenMap’s **Auto-Fit** keeps its title bar on the destination screen and remembers the choice for later drags. Selecting a percentage returns to fixed scaling. The two OpenMap placement buttons explain what prevented a move.
- Mapster keeps its movement and scaling controls. On Forever with Leatrix Maps, you can use the Leatrix mover or hand placement to Offhand. Under **Offhand Monitor > World Map Scaling & Navigation**, enable **Use Offhand map controls**. Turn off **Unlock map frame** and **Scale the map** in `/ltm`, then `/reload`. **Move world map to Mainhand** and **Move world map to Offhand** are shared by the Blizzard and delegated Leatrix world maps. Offhand’s map settings point to the active addon. With OneForAll, Offhand checks its move and resize options separately and waits for the mouse button to be released before keeping a dragged map open on Offhand.
- **Recover Missing UI** shows which elements it can bring back to Mainhand and rechecks them when you confirm.
- The first-span guide can check display clarity on the physical monitor. It offers a Windowed mode action and a screenshot checklist if the picture stays blurry.
- When WoW is positioned manually, the calibration wizard and `/offhand diag` identify clipped edges of Mainhand, the workspace or the whole WoW window and report the distance in physical pixels. If you move or resize WoW, let Companion measure the new position, then type `/reload` to refresh the reading. Auto-span can stay off.
- For a remembered side-by-side window, **Display & HUD > Remembered Window** can now measure the visible height of the Offhand display. Mark its top and bottom edges to keep quest tooltips and workspace panels on the shorter monitor.
- The calibration wizard and `/offhand diag` now warn when Second Monitor Panels (`SegundaPantalla`) is loaded. Its viewport settings can move the game view after Offhand centers it, even if the bounds check initially shows PASS.
- Windows Companion shows the planned pixel area relative to Mainhand and explains how a gap or offset in Windows Display Settings adds unused pixels. It asks you to review changed duplicate-display groups and records whether Companion restored the window when a span shrinks. The dashboard X hides it in the notification area. **Exit Companion** stops background polling and releases the tray menu.
- Open Questie dialogs and consent prompts follow monitor changes. Recognized RareScanner resets and MobInfo2 tooltip anchors follow the current monitor after login.
- Questie's automatic tracker width and its quest item tooltips use Mainhand, not the whole span. Questie and Gathercraft map icons no longer pile up as hidden frames on the main UI.
- On Forever, eligible stock Report Player, community, tutorial and banner windows can follow Mainhand. Quick Keybind retains its native full-canvas anchor on build 71139 because Blizzard marks its frame protected.
- On Forever, more Blizzard popups that open at the top of the screen now appear on the game display instead of across the seam: group invites that ask for a role, battleground prompts, Add Friend, Report Cheating and similar dialogs. This list comes from a scan of the Forever interface code and has not been tested in game.

### Bug fixes

- Offhand can finish saving which panels are open when WoW restricts access to a bag's visibility during reload or exit. On Forever, Restore also respects the equipped-bag bar's Edit Mode layout and bags placed by Move My Bags.
- On Forever, a complete saved profile keeps its latest window placements when an older Companion recovery copy carries the same revision. This addresses detached chat tabs returning to a different position after restarting WoW with a large saved profile.
- On Forever, OpenMap's saved Auto-Fit preference also applies when an oversized map reopens or WoW spans after login. A map that already fits keeps its position and scale.
- On Forever, a separate Blizzard backpack can stay open on Offhand while Escape closes Trainer or Inspect. Leaving a workspace panel open preserves a gamepad action already bound to Back. Questie also keeps its tracker position when other panels open and close.
- Curator screens that use both corners to set their size keep those anchors during window recovery. Offhand can bring a clipped Angler's Journal book back onto a display that can contain it at its original scale.
- Opening the calibration wizard preserves the saved monitor seam. The placement page refreshes when the window mode changes and skips unrelated settings changes.
- DaylightUI keeps a breath bar saved fully on Mainhand at its chosen position when writing the Edit Mode layout on a spanned display. Thanks to Kintrok for the reproduction and placement fix.
- Bag capture resumes when control returns after travel or crowd control. Native bag reopen retries now stop at their cap while Settings or Edit Mode stays open.
- A Forever map drag released in combat finishes when the frame permits movement. Offhand records the drop after lockdown.
- RareScanner's **Reset position** saves the Mainhand spot, so the button does not return to the seam at the next login.
- The 2 second maintenance pass no longer stops when an addon leaves the main UI with more frames than one scan can read; that scan is skipped and the passes after it still run.

### For addon developers

- Addons can subscribe to workspace geometry changes. The display and issue capture tools include foreground and background frame-rate settings for troubleshooting.
- Internal: the ForeverPlus warning bar handling moved from the core into a built-in bridge. Its behaviour is unchanged.
- Internal: the DialogueUI handling moved from the core into a built-in bridge. Its behaviour is unchanged.
- Internal: the bridge contract gained declarative addon data (ownership roles, frame rules, mover fields, catalogs, settings), map providers, settings contributions, slash commands and more core services, ready for addon handling to move from the core into built-in bridges. Behaviour is unchanged.
- Internal: the ConsolePort controller ownership checks moved from the core into built-in bridges. Behaviour is unchanged.
- Internal: the HUD and compatibility report ownership checks (action, status and unit frames, minimap, chat, movers, Edit Mode systems, layout ownership signature, guidance and minimap and chat diagnostics) moved from the core into built-in bridges. Behaviour is unchanged.
- Internal: the addon popup roots, addon menu names, tooltip owners, native container yield and external window mover marks moved from the core into built-in bridges. Behaviour is unchanged.
- Internal: the ProcDoc alert centering, its setting and its diagnostics moved from the core into built-in bridges. Behaviour is unchanged.
- Internal: the Kerzo Classic Quest Log Escape and reload handling, its catalog entry, close button frame and saved open state moved from the core into a built-in bridge. Behaviour is unchanged.
- Internal: the EllesmereUI pixel grid scale adapter moved from the core into a built-in bridge. Behaviour is unchanged.
- Internal: the addon window catalog, the addon settings window Escape handling for the Don addons, Platynator, ForeverDungeonJournal and Leatrix, and the vendor gameplay frames moved from the core into built-in bridges. Behaviour is unchanged.
- Internal: the World Map owner and fade addon detection (MoveAny, ClassicUI Forever, OpenMap, Leatrix Maps, MapUtils, MapWise), their yield, panel management and diagnostics facts and the map integration list moved from the core into built-in bridges. Behaviour is unchanged.
- Internal: the OpenMap world map handling (contract checks, recovery and /offhand recovermap, camera follow, movement fade, map scale, expanded and fullscreen map, conflict notice, diagnostics and its World Map settings controls) moved from the core into a built-in bridge. Behaviour is unchanged.
- Internal: the MapWise position guard and fade reader, the MapUtils fade reader and the Leatrix Maps coordinate label refresh and settings description moved from the core into built-in bridges. Behaviour is unchanged.
- Internal: the replacement bag addon detection, bag owner report order, bag name lists, bag toggle keys, the EllesmereUI bag close button and the Forever bag Escape adapters for ArkInventory, Bagnaros, BetterBags, BagSmith, ElvUI and EllesmereUI moved from the core into built-in bridges. Behaviour is unchanged.
- Internal: the persistent workspace bag roots of Baganator, Bagnon and EllesmereUI (root discovery, script and Escape handling, reopen after Escape, panels, Talents and reload, parked native bags and diagnostics) moved from the core into built-in bridges. Behaviour is unchanged.
- Internal: the EllesmereUI settings window, popup and Unlock Mode toolbar fitting and its chat bubble ownership check moved from the core into a built-in bridge. Behaviour is unchanged.
- Internal: the EllesmereUI HUD layout transfer (visual preview, profile import, Blizzard fallback layout, /offhand ellesmere, its setup wizard step, settings, onboarding and character review texts) moved from the core into a built-in bridge. Behaviour is unchanged.
- Internal: the ItemRack Options window and flyout fitting, the Questie standalone settings window fitting, the OneForAll window mover conflicts and diagnostics and the Zygor guide frame probe moved from the core into built-in bridges. Behaviour is unchanged.
- Internal: the DaylightUI parked Spellbook and Trainer check and its window names in the panel placement diagnostics moved from the core into its built-in bridge, and the core no longer names any third-party addon. Behaviour is unchanged.
- Internal: the Beta 43 bag backpack tracking and map follow option moved from the core into built-in bridges. Behaviour is unchanged.

## [2.1.5-beta.44-r2] - 2026-11-27

- Restored a single `Offhand` addon folder. If you installed the original Beta 44 manually, remove the old `Offhand_Placement` folder while WoW is closed.
- After spanning with Companion, click **Reload UI** in the guide. Offhand checks the Companion layout after reload before offering confirmation.
- The Settings header identifies the corrected build as **Beta 44 r2**.

## [2.1.5-beta.44] - 2026-11-27

Addon-only update for **Windows Companion 2.1.9-beta.4**.

- The Companion setup guide enables **Window fits · Reload UI** when WoW matches the configured span. After reload, confirm the layout with your saved UI scale or choose **Adjust alignment and scale**.
- The guide stays on Mainhand during placement review and HUD setup. Manual and FancyZones setup shows the remembered window size and labels its suggested split.
- The settings header shows the full addon build. Hover over it to see the paired Companion version.
- The archive includes the load-on-demand `Offhand_Placement` helper for the setup preview.

## [2.1.5-beta.43]

Addon-only update for **Windows Companion 2.1.9-beta.4**.

- Added search across the in-game Offhand settings. Select a result to open its section.
- Lowered the Character window scale minimum from 75% to 35%.
- On Forever, fixed an issue where Escape could hide a detached Mainhand chat window and leave only its tab visible. Closed and docked windows keep their native visibility.
- OpenMap camera follow on Offhand is now optional and off by default. Turn it on under **Offhand Monitor > World Map Scaling & Navigation**.
- Baganator's backpack keeps its Offhand bag-key and Escape protection while its layout recalculates. A stale open snapshot no longer reopens the backpack on an unrelated Escape press.

## [2.1.5-beta.42] - 2026-11-25

Paired with **Windows Companion 2.1.9-beta.4**.

- Improved Forever chat, compact map, and bag placement during reloads and changes between a single window and a span. Offhand is more tolerant of repeated panel anchors, and separate bags stay on the workspace when closing the backpack.
- Improved coexistence with DaylightUI, OneForAll, and MoveMyBags. **Offhand Monitor > Window behavior** shows which addons control your panels and how to adjust them.
- Cursor-anchored tooltips use the screen under the pointer, including minimap icons on Offhand.
- Companion sorts displays by Windows display device number and shows available monitor names in the Mainhand picker and display tooltips.


## [2.1.5-beta.41] - 2026-11-25

Addon-only hotfix (Windows Companion remains **2.1.9-beta.3**).

### DaylightUI action bar & stacked-display fixes

- Fixed a Beta 40 regression with DaylightUI 2.2.6+ where action bars registered at file load time (`DaylightUIBar1..8` and small/totem bar holders) were missed by the bridge's `Movers.Register` wrap and redirected by `Sweep()` onto `OffhandDaylightUIArea`. On stacked and asymmetrical monitor layouts, this shifted saved bars upward, bounced drags back, and caused manual X/Y or nudge edits to stair-step bars toward the top of the screen. The bridge now claims all pre-registered and runtime DaylightUI movers (including proxy movers) so DaylightUI keeps full ownership of custom placement while Mainhand defaults still align automatically.
  - *Note for affected users*: If you dragged or entered X/Y coordinates while on Beta 40, DaylightUI saved those shifted positions into its own profile; drag them back into place once or use **Reset DaylightUI positions** (`/dui reset`) to return them to Mainhand defaults.
- Hardened DaylightUI vertical stacked-monitor alignment: `layoutStale()` now checks vertical Mainhand offsets (both top-Mainhand and bottom-Mainhand stacks) instead of horizontal `offsetX` alone, and DaylightUI's fishing, crafting, and campfire scenes now detect vertical spans (`b > 0 or t < sh`) and refit height cleanly.
- Fixed Offhand setup/notice windows reopening after every flight path, fear, or charm (`PLAYER_CONTROL_LOST` / `PLAYER_CONTROL_GAINED`) when no Offhand dialog was open; automatic UI deferral now triggers only if an Offhand dialog is actually shown or attempted during control loss.
- Fixed the Barbershop UI missing its customization options and Accept/Reset/Cancel buttons while Offhand is enabled on Retail and Forever: `Canvas` now excludes full-screen `UIPanelWindows` takeover modes (`area == "full"`) so `BarberShopFrame` is never collapsed to a single anchor, and `Core/RetailFullscreen.lua` confines `BarberShopFrame` and its attached `CharCustomizeFrame` cleanly inside Mainhand with native restore when disabled or unspanned.

## [2.1.5-beta.40] - 2026-11-24

Paired with **Windows Companion 2.1.9-beta.3**.

### Built-in DaylightUI support, HUD alignment & persistence

- Added the `Core/Bridges.lua` bridge contract (`Offhand.API` v1) and a built-in, single-folder **DaylightUI Bridge** (`Bridges/DaylightUI/`, zero extra addon folder or dependency) that keeps DaylightUI's movers, Edit Mode layout (with confirmation prompt and `/ohdaylight apply`, supporting DaylightUI 2.2.3+ `EditMode.Replace` and 2.2.1 fallback), banners, AFK/welcome screens, fishing/crafting/campfire scenes, DataBar, loot rolls, vendor/trainer windows, world map, and bags aligned with Offhand's Mainhand monitor (contributed by **Kintrok / `@DCtheGeek`** in PR #136, adapted into the base Offhand addon).
- Added lightweight **DaylightUI HUD Alignment** actions directly in **Offhand Monitor > Recovery & Preview** (visible only when DaylightUI is loaded): **Align DaylightUI HUD** (`/ohdaylight apply`) and **Reset DaylightUI positions** (`/ohdaylight reset`) with alignment status.
- Fixed DaylightUI 2.2.6 unlock mode and Cooldown Manager alignment on L-shaped and mixed-height spans: the draggable unlock bar pill and folded **Show** tab anchor cleanly to Mainhand without detaching the **Lock** button, user-dragged spots on visible monitors are preserved while dead-void spots are rescued, and the Cooldown Manager layout editor (`DaylightUICdmEditor`) covers Mainhand with aligned cursor, tether, snap, and chooser coordinates.
- Confined DaylightUI's `Win.Room` side-by-side window slides to each window's own monitor so opening Spellbook, Professions, Talents, or Social over an open Offhand panel no longer shunts that panel across the monitor seam into Mainhand.
- Added reload/restart and single-screen recovery persistence for **DaylightUI** on Offhand: `DaylightUIBag` reopens taint-free with Escape protection preserved, DaylightUI replacement windows (`Character`, `Social`, `Spellbook/Talents`, `Professions`, `Group Finder`, `Legacy`) persist and reopen together without slot eviction, and standard Blizzard panels moved via `DaylightUI_Skins` `WindowMove` (`Collections`, `Macros`, `Achievements`, `Encounter Journal`, `Communities`, etc.) sync cleanly with Offhand workspace persistence.

### Windows Companion 2.1.9-beta.3

- Added a to-scale display preview to **Display Diagnostics** showing Mainhand, workspace regions, and display numbers across side-by-side, stacked, and mixed-DPI layouts (contributed by **Abysmal Kabal**).
- Allowed custom workspace layouts to auto-span on WoW launch after one verified manual span on the same monitors (contributed by **Abysmal Kabal**).
- Extended post-DPI-change span retry to all span paths and display-scale decreases (contributed by **Abysmal Kabal**).

### Forever maps, bags, external addon compatibility & conflict notices

- On Forever, fixed a regression where dragging the separate Blizzard backpack (`ContainerFrame1`) left it marked user-placed in `layout-local.txt` (`FrameLevel: 1`), causing its background (`Bg`) to draw a grey translucent overlay over backpack slots after reload/restart. Offhand now clears the stale layout-cache flag out of combat and heals any inverted `Bg` frame level automatically.
- On Forever, leave the Blizzard map open on Offhand as you travel outdoors. Outside combat, it switches to your new zone when you cross the boundary. If you opened a different zone to look something up, it stays there.
- With OpenMap on Forever, the outdoor map can follow you smoothly on Offhand at your chosen zoom outside combat. Pan away to browse, then middle-click to follow your character again.
- Fortified external map and bag contracts against future addon updates: OpenMap (`v0.8.13+` / `api.major == 1`), MapUtils (`v1.x`), and MapWise (`v2.x`) now validate API major versions and runtime schemas instead of pinning exact patch numbers, preventing map snap-back on Escape or `M` after minor updates. Added `Bridges:HasCustomBag()` and Bagnaros detection to bag compatibility.
- Added lean, zero-bloat ownership and conflict visibility: **Offhand Monitor > Window behavior** lists active external owners (`Map`, `Bags`, `Minimap`, `Chat`), while genuine unmitigated conflicts (such as OneForAll moving the World Map ahead of Leatrix Maps, an unsupported OpenMap contract, or multiple active bag addons) print once per session out of combat and appear in `/offhand diag`.

### Learned Addon Windows, Questdon & tooltips on Forever

- On Forever, remember placement for eligible third-party addon windows on Offhand using **Panel layout > Addon windows > Select addon windows**, the new bindings under **Key Bindings > Offhand**, or `/offhand window` (`list`, `forget <name>`). Backed by the Forever addon window catalog with click-through window outlines, top-edge `+ Add`/`Update` pill, toolbar `Forget`, and automatic return to Settings on `Done`.
- On Forever, **Questdon**'s quest book (`QuestdonQuestBook`) now stays open on Offhand when pressing Escape while DonCore dialogs, menus, and album view keep native Escape (contributed by **Abysmal Kabal**, integrated via the addon window catalog).
- On Forever, world tooltips owned by `UIParent` no longer inherit leftover Offhand workspace clamp insets after hovering bag items with comparison tooltips (contributed by **Abysmal Kabal**).
- Confirmed multi-page book turning and close-before-reload persistence live on Forever 1.60.1.71037.

### Community thanks

- **Kintrok (`@DCtheGeek`)** — `Core/Bridges.lua` bridge contract and built-in DaylightUI layout bridge ([#136](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/136)).
- **Abysmal Kabal** — Windows Companion 2.1.9-beta.3 display preview, custom layout auto-span, and DPI-change span retry; Forever world tooltip clamp fix; Questdon Escape compatibility.

### Known issues

- On Forever, reopening a separate Blizzard backpack with `B` during combat after it was restored can still show a yellow interface warning. The backpack opens at its saved spot. `B` reopens the backpack only.
- When spanning monitors of different sizes, the loading artwork can appear cropped. Your in-game view returns to its assigned display once loading finishes.

## [2.1.5-beta.39] - 2026-11-23

### Returning to your workspace

- On Forever, leave your map, backpack and Character panel open on Offhand when you quit. With window restoration enabled, they return when you log in and span WoW again. Panels you closed stay closed.
- **Restore Window** can temporarily hide your Offhand panels. **Span WoW Now** brings the open ones back, even if you reloaded the UI while playing on one screen.
- OpenMap returns to the position and size you chose when you reload with the compact map open on Offhand. Closing it first keeps it closed.

### Bags and the Game Menu on Forever

- Outside combat, if you choose to keep Offhand panels open on Escape, pressing Escape with no target opens the Game Menu. Your Blizzard backpack stays visible and any satchel you closed stays closed. This works with both separate and combined bags. Turn the setting off to let Escape close your backpack.
- If you close the backpack with its X while a separate satchel is open on Offhand, the satchel stays on Offhand. Reload with just the satchel open and it returns to that spot on its own.
- If you use Baganator, its Single and Category views also stay open while you open and close the Game Menu with Escape.

### Manual window setup

- The first-time guide now explains how to move a window controlled by another add-on. If a window won’t move or keeps jumping back, **Help & Setup** has examples for MoveAny and BlizzMove.
- The setup wizard and **Display & HUD** now let you pick an even split with Offhand on the left or right. The stacked choices also tell you where Offhand will appear, above or below the game.
- When calibrating two matching landscape displays, Offhand uses the available window height. If your existing setup leaves a black strip above the game, select **Fit Window Height (Fill)**. You can still choose a fixed aspect ratio or a shorter game view.
- Recalibrating the same manual window remembers which side you picked, where you put the divider and how you sized the game.
- On a single ultrawide display, you can keep a narrow workspace beside the game or explicitly choose a 50/50 split. The new side choices and window-height setting are translated in all supported game languages.

### Appearance and other panels

- Pair **Pitch Black** border trim with the **Pitch Black** canvas for a borderless look. Labels and selected controls stay visible. On the **Classic Warcraft** theme, the settings header now matches the softer trim around the window.
- On Forever, DaylightUI’s Trainer, Spellbook and Talents panels stay within reach when switching between a single window and a span.
- When you finish reading a book and reload, an empty book window no longer opens on its own. Offhand remembers where you placed the reader for the next time you open a book. Turning pages in a multi-page book on Forever still awaits a live check.

### Known issues

- On Forever, reopening a separate Blizzard backpack with B during combat after it was restored can still show a yellow interface warning. The backpack opens at its saved spot. B reopens the backpack only.
- When spanning monitors of different sizes, the loading artwork can appear cropped. Your in-game view returns to its assigned display once loading finishes.
- DaylightUI 2.2.3 can report a Lua error when the window is resized with a trainer list open. The training list stayed visible in our test, and the same error occurred with the Offhand add-on disabled.

## [2.1.5-beta.38] - 2026-11-21

- **Pick up where you left off on Forever.** With window restoration on, reload with your backpack, satchel or compact Blizzard map open on Offhand and they return to their saved spots. Close a window before reloading and it stays closed. Separate bags start closed on a fresh login.
- **Open your map mid-fight.** Your compact map opens at the size and spot you chose on Offhand and stays there when combat ends. M and B use their normal game toggles during combat. Outside combat, you can set either key to keep its window open on a second press.
- **Find the Game Menu on the first Escape.** On Forever with OneForAll, it opens in the center of Mainhand when WoW spans your monitors, or in the center of the game window when you play on one screen.
- **Get your desktop space back.** Expand the sections you want in Advanced, then switch to Setup. Companion shrinks to fit the tab and gives those sections room again when you switch back.

- A player reported their bags stayed open while talking to a flight master and taking off.

**Known issue on Forever.** If your separate Blizzard bags reopened after a reload, closing and reopening them with B during a fight can show a yellow interface warning. The backpack still opens at its saved spot. B reopens the backpack only.

## [2.1.5-beta.37] - 2026-11-21

### Maps and questing

- Give the big map its own shortcut under **Key Bindings > Offhand**. Open it to plan your route, then close it to bring the compact map back to Offhand.
- Fit the map to your screen with **Auto-Fit**, then fine-tune it with the slider or arrow keys. The Blizzard map remembers the size you chose on Mainhand, and its title stays within reach when you drag it to the top of Offhand. OpenMap 0.8.10 also supports resizing and placement.
- On Forever, if you reload with the Blizzard map open on Offhand and window restoration enabled, it comes back where you left it. Close it before reloading and it stays closed. A Spellbook you closed stays closed, too.
- Your RestedXP guide stays where you put it, even if an older Offhand profile remembers a different spot. Escape leaves the guide open. If you use Spoken, its Places list and the tab that reopens it stay on the same screen as the map.

### Bags, crafting and conversations

- On Forever, choose whether your map and bags stay open on Offhand. Outside combat, press the usual key to open the window and use its close button when you’re done. With the setting on, you can also open your compact Blizzard map or separate backpack on Offhand during a fight. In combat, pressing the key again uses the normal game toggle.
- On Forever, Escape closes an NPC conversation or a player’s Inspect window first. Press Escape again to clear your target. Your separate Offhand backpack stays open through both presses.
- Keep your Cooking recipes and ingredients side by side on Offhand when you open the Game Menu with Bagnon or Blizzard’s combined backpack. With independent windows enabled, you can also expand your Spellbook while your BetterBags Next, Bagnaros or Baganator inventory stays open.

### Your characters and screens

- Give an alt the HUD you already set up. In **Profiles**, choose the character’s own HUD or a compatible shared layout by name. When you switch characters, Offhand remembers which profile belongs to each one.
- Starting over? Copy your current settings or start from defaults, and see which characters a reset would affect before you confirm.
- On Forever, Character and Social fit side by side even on a short second screen. The titles and close buttons for Collections, Professions and the compact Spellbook stay within reach, and the quest list fits on screen. Move your Spellbook back to Mainhand and it stays there when you expand or collapse it.
- On Forever, keep chat and its typing box together on Mainhand. Party invites, party controls and red game messages are easier to see on the screen where you play. If you switch between keyboard and controller, you can keep a HUD layout for each. On Retail, HUD repair can bring the default XP and reputation bars back to Mainhand.

### Make Offhand yours

- Create a background for your second screen in **Offhand Background Studio**, linked from the website and the addon’s background settings. The opacity slider now fades Studio images too. Older images can use the slider after you export them again. Gold and Silver also show the matching trim around your settings.
- The Windows Companion tour now takes four steps. Open Windows Display Settings right from Setup to line up your monitors as they sit on your desk. In WoW, turn on the centre line from **Display** to check where the middle of Mainhand falls.
- Have more than one WoW window open? Choose exactly which one Companion stretches across your screens. Returning to the same display setup is quicker, too. You can reuse a layout WoW has already loaded without another round of calibration. The portable Windows Companion **2.1.9-beta.1** is available with the GitHub release.

### Community thanks

- **@Iceskull7** added the WoW window picker in Companion. [#131](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/131)
- **@bitwize01 (Frosted)** helped Forever use the right HUD when playing with a controller. **@paramboy (Michele)** helped bring Retail’s XP and reputation bars back onto the game screen. [#18](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/18), [#45](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/45)
- **@N4UX-GIT** contributed setup guidance, Wine improvements, map and bag controls, and better window placement during combat. Thanks to **@victormolla14** for reporting the Wine issue and **@bitwize01** for helping check the fix. [#19](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/19), [#100](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/100), [#107](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/107), [#128](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/128), [#129](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/129), [#130](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/130)
- Thanks also to **@dependabot** for maintaining the project’s checks and release tools. [#43](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/43), [#103](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/103), [#104](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/104), [#105](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/105)


## [2.1.5-beta.36] - 2026-11-16

This addon update focuses on WoW Forever stability, keeping windows on the display you chose, and preserving your setup through reloads and restarts.

### Stability and setup recovery

- Fixed an Offhand shutdown issue that could stall WoW before the loading screen appeared after `/reload`. In a matched Forever 1.60.1.70938 test with OpenMap and Leatrix Maps, the loading screen appeared in about four seconds, compared with about seven seconds on Beta 35.
- Preserve newer Forever settings when the Companion has an older recovery snapshot. An older snapshot can no longer overwrite newer settings just because it is available at startup.
- When a Companion display layout cannot be confirmed, keep WoW in a usable single-display layout and show the recovery prompt before What's New. Auto Configure also offers recovery rather than guessing a layout based on window dimensions.
- On macOS, setup, display identification, and recovery now point to manual window placement when the addon cannot read an exact display layout.

### World map

- Extend Forever support for placement and movement fade to windowed **OpenMap 0.8.8 and 0.8.9**. A supported map on Offhand stays visible while you move, without a console command. Moving it back to Mainhand restores its regular fade behavior.
- Keep **MapWise** on the chosen display when opening or reopening the map, showing or hiding its sidebar, and switching between Nearby, Search, Quests, and Route. The reporter confirmed the fix.

### Bags, guides, and addon windows

- **Baganator:** Keep the backpack where you placed it on either display when opening or closing a merchant. An Offhand backpack already open before you talk to a merchant stays open afterward. If the merchant opened it for you, it can still close with the merchant.
- **Baganator:** Restore normal Escape behavior as soon as the backpack is dragged from Offhand to Mainhand. No reload is required.
- **Leveldon and DonMap:** Keep the guide and navigation arrow in place through Escape and vendor interactions. The separate Leveldon Options window follows Offhand's workspace Escape setting.
- **RestedXP V2:** **Recover Missing UI** can bring a visible guide back to Mainhand when it is outside the visible displays. The navigation arrow stays where it is, and a guide hidden in RestedXP remains hidden.
- **Questie:** Fit the Options window within Mainhand. This does not change map pin rendering or address the reported Questie and OpenMap performance interaction.
- **ItemRack Universal:** Fit the Options window within Mainhand and keep gear flyouts opened from Options reachable. A flyout can open to the other side or shrink to fit when space is tight.

### Blizzard panels, tooltips, and chat

- **Forever:** Previously unplaced Professions, Spellbook, Character, and Collections panels open on Mainhand. Opening or closing another panel no longer sends an open panel to Offhand. Where space permits, panels can sit side by side. Saved manual placement is preserved.
- **Forever:** Recover the stock Trade window if it would otherwise open off-screen or across a display boundary. Offhand can also retry supported native party invite and quest confirmation placement after combat if the dialog is still open. No frames are moved during combat for this recovery. The placement checks passed in simulation; live Trade and combat verification are still pending.
- Keep inventory tooltips within the display that contains their item or window. Tooltip diagnostics give more detail about which frame owns the tooltip and how it was placed.
- **Gather** respects chat frames managed by EllesmereUIChat or Chattynator. `/offhand diag chat` identifies the chat provider and reports the active dock tab, visibility, and opacity.
- Center the stock Game Menu on Mainhand when using ConsolePort, preserve the native gamepad reticle's vertical position, and repair the old generated XP bar anchor when rebuilding the Forever HUD. Manually placed bars keep their anchors.

### Install and report issues

- This is an **addon-only** beta for use with **Companion 2.1.8**. The separate [Microsoft Store Companion](https://apps.microsoft.com/detail/9PL4PW84Q90W) update, build **2.1.8.2**, improves Custom Span and Restore Window when Windows resizes WoW during a display scaling change.
- Install through your addon manager or extract the ZIP and put its `Offhand` folder in your WoW client's `Interface/AddOns` directory. Keep your existing settings when upgrading.
- Native loading and character selection still use the full spanned window. If a screen is clipped with uneven displays, use Companion's **Restore Window**, then span again once you are in the world.
- Report any remaining issues on [GitHub](https://github.com/N4UX-GIT/Offhand-DualMonitor/issues). Include your WoW client and build, affected addons and versions, reproduction steps, and `/offhand diag full` output.

## [2.1.5-beta.35] - 2026-11-14

- On WoW Forever, the windowed World Map stays fully visible while you move
  with it on Offhand. This applies to Blizzard's map and the reviewed versions
  of OpenMap, MapUtils and MapWise. The map resumes its previous fade behavior
  when it leaves Offhand.
- Use **Move OpenMap to Offhand** in Offhand's World Map settings to save the
  windowed map's position without changing its size or scale. Placement and
  scaling support OpenMap v0.7.5-beta, v0.8.6 and v0.8.7 on Forever.

## [2.1.5-beta.34] - Unreleased

- Use `/offhand centerline` to toggle click-through center and quarter marks
  on the Mainhand game view. The guide follows changes to the view.
- Preview Workspace C on a fourth physical display with portable Companion
  2.1.9-beta.1. Custom layouts can hold up to three workspaces. Existing
  one- and two-workspace layouts still load, and the Companion checks addon
  compatibility before applying a three-workspace span.
- On Forever, center newly generated native XP and reputation bars on Mainhand
  while keeping their vertical spacing above the action bar. The same centering
  applies when rebuilding repairs a matching overlapping Beta 32 anchor.
  Saved manual anchors retain their placement.
- Recover unreachable Cooldown Manager New Layout and Import Layout dialogs
  onto Mainhand outside combat, including when Edit Mode is closed.
- Export an EllesmereUI profile backup before spanning. The import flow asks
  for a new profile name and keeps the existing profile available. The preview
  can also finish setup with the current profile.
- What's New shows Companion 2.1.8 as the current Microsoft Store version and
  identifies the paired portable beta separately.

## [2.1.5-beta.33] - 2026-11-12

- Rebuilding a Retail Mainhand HUD updates eligible action bars in a saved Beta
  32 layout, so the default rows clear Action Bar 1 and its status bars.
- On Forever, native XP, reputation, and secondary action bars can follow the
  main action bar. Rebuilding repairs an overlapping Beta 32 XP anchor when it
  matches the old generated placement and preserves custom status-bar positions.
- Clarify setup completion and the reload after importing an EllesmereUI layout.
- See release highlights on the first login after an update. The notice also
  shows Companion release information and a copyable Microsoft Store link.
  Reopen it with `/offhand whatsnew`.
- Preserve Forever map placement with MoveAny and restore Escape handling after
  OpenMap registers the map again. Explain Blizzard's movement fade setting.
- Improve narrow backpack fitting, preserve Titan Panel's bar anchors and the
  native queue status button, and keep eligible EllesmereUI bags open with Talents.
- Load each workspace scaling module once per client manifest.

## [2.1.5-beta.32] - 2026-11-11

- Set separate sizes for supported panels in each Offhand workspace from
  Workspace settings or calibration. Existing layouts keep their current sizes
  until you apply a change.
- Preview sizes before applying them. With Companion 2.1.7, you can also
  estimate a size from the Windows scaling of the game and workspace displays.
  Manual sizing is available with older compatible Companion versions.
- Reorganize settings so panel routing and sizing are together. Add help beside
  the settings it explains, and make setup and recovery prompts easier to follow.
- Fit the World Map before panel reflow and recover unreachable map drag handles
  on Forever. Preserve native NPC interactions during single-screen recovery.
- Keep comparison tooltips together, improve mixed-scale loot roll placement,
  and prevent saved input controls from reopening as workspace panels.
- Improve Mainhand HUD fitting and EllesmereUI previews while preserving saved
  source layouts. Keep Forever Gamepad recovery available and repair a Retail
  action-bar placement case involving the default status bars.
- Keep support reports concise by default. Use `/offhand diag panels`,
  `/offhand diag tooltip`, or `/offhand diag debug` for targeted troubleshooting.

## [2.1.5-beta.31] - 2026-11-11

- Forever Gamepad UI keeps controller actions usable after closing the World Map.
  The map returns to its saved Offhand position. [Issue #84](https://github.com/N4UX-GIT/Offhand-DualMonitor/issues/84)
- The selected Spellbook entry shows its tooltip beside the icon on Mainhand
  when first opened with a controller.
- Keep wizard tabs on one line and size setup and HUD reload dialogs to fit their contents.

Verified with a physical controller on Windows Forever 1.60.1.70888. The
macOS reporter's confirmation for #84 is pending. Companion 2.1.5 remains
compatible with this addon update.

## [2.1.5-beta.30] - 2026-11-11

- Fixed a case where remaining loot-roll windows could move to the screen seam
  after an earlier roll finished. Offhand now keeps their Mainhand placement
  when Blizzard rearranges the loot container.
- Expanded the EllesmereUI HUD preview to cover supported cooldown, utility,
  cast, stance, pet and current-spec tracking bars. Linked groups move together
  through the normal profile review, and previews show additional rows in pages.
- Explain which EllesmereUI module or dependency must be installed, enabled or
  reloaded. Preview messages now identify linked parents, missing bounds,
  oversized groups and real profile overrides. Empty override stores no longer
  prevent a layout transfer.
- Preserve Questie tracker and linked Social/Quick Join button anchors during
  automatic popup recovery.
- Respect Retail's friendly-player name-text preference instead of forcing it
  on. Safely clean up the saved override from older Offhand versions.

Verified with private test panels using Blizzard's native loot-container
functions in Forever 1.60.1.70862 with spanning applied. Real simultaneous loot
choices and combat behavior still need player verification. Please report any
remaining disappearance with `/offhand diag full`, your client/build and other
UI addons.

Includes the previously released Beta 29 fixes. Existing settings and layouts
are preserved. No Companion update is required. The owner requested inclusion
of the previously deferred addon changes. Native Retail preference acceptance,
active Questie-objective dragging and populated/spec-changing tracking-bar
imports still need verification. Daylight testing remains deferred and its
existing Beta 29 implementation is unchanged.

## [2.1.5-beta.29] - 2026-11-10

This is an addon-only beta update. No Companion update is required for these
fixes. Existing settings and layouts are retained.

- Preserve EllesmereUI and SexyMap minimap placement during automatic window
  recovery, including detached minimaps and their crop frames.
- Keep EllesmereUI scaling consistent with the spanned layout and preserve
  scale choices made by another UI addon when Offhand releases control.
- Keep open native Forever NPC panels reachable after disabling Offhand or
  restoring the game window.
- Fix Forever backpack restoration after Chat Settings closes, native close
  button handling, and Escape priority when a target is selected.
- Preserve Details, BetterBags Next and RestedXP window placement during
  automatic recovery.
- Fix setup reload-button handling and guidance when the window is not yet
  spanned. Preserve progress through a manual reload.
- Compact remaining loot-roll windows after earlier rolls finish, and keep the
  stack within Mainhand. Fit oversized native item tooltips to their display
  and restore their scale when the content changes or the tooltip closes.
- Add optional Mainhand centering for ProcDoc alerts while retaining its own
  offsets. Preserve its anchor when centering is disabled.
- Keep DaylightUI's world map at its saved Offhand placement while owned by
  Offhand, and restore DaylightUI placement and controls when released.
- Improve minimap compatibility diagnostics and release Offhand's temporary
  owned UI scale during normal logout outside combat.

Validation includes automated regressions and controlled spanned Forever
1.60.1.70862 checks. Real simultaneous loot rolls and their combat lifecycle
could not be tested locally. Their corrections are included for beta feedback;
please report any remaining disappearance, unusable roll choices or tooltip
overflow with `/offhand diag full`, the client build and other UI addons.

Old-profile minimap hiding, exact reporter HUD-save failures and physical
portrait/4K placement reports remain under investigation. This update does not
add SexyMap synchronization with Blizzard's Edit Mode selection box or change
Companion display-identity handling. The separate Retail friendly-name
preference correction is deferred pending native Retail verification.

## [2.1.5-beta.28] - 2026-11-09

### Guided setup and settings
- Split placement into explicit Window is positioned, Reload UI and Confirm
  placement actions, with a final review. Add visual task cards, progress and a
  highlighted next action to the guide and calibration wizard.
- Keep placement and HUD confirmation dialogs inside Mainhand before showing
  them, avoiding the shared popup stack's seam-to-top jump.
- Improve settings header spacing, readable versions, Website/Discord links,
  typed slider values and consistent action styling. Show a compact Character
  scaling section when stronger workspace window locking is unsupported.
- Correct the first-install calibration path that follows Next without choosing
  Auto-Configure. Explicit continuation now enables the validated layout while
  preserving calibration values. Source and packaged regressions pass. Native
  Forever 70862 Next activation, HUD creation and two reloads pass on the private
  span-setup-test1 single-display split. A second clean-account/default-Companion
  run also passes first HUD creation, reload and cold WoW/Companion restart.
  An independent repeat passes with zero Lua errors and cold in-world re-span
  plus reload retaining the same HUD.
  Exact reporter topology remains unverified.

### Map, panels and compatibility
- Apply native map scale to the map's actual Mainhand/workspace side. Preserve
  Auto Fit and explicit same-value presets without triggering unrelated layouts.
- For the reviewed OpenMap v0.7.5-beta on Forever, route explicit scale actions
  through its own guarded settings and offer title recovery while preserving
  owner size/scale. Unsupported owners, combat and restricted UI retain guards.
  No third-party source patch is included in the add-on package.
- Improve guarded Forever map Escape behavior, gamepad Back deferral, transient
  menu placement and HUD/EncounterBar ownership. Preserve custom-workspace,
  panel-routing, themes and background-library behavior from Beta 27.
- Add translated setup/settings strings and retain locale fallback policy.

### Matching Companion 2.1.5
- Update all six add-on manifests and portable links to Companion 2.1.5 while
  retaining protocol 1 and minimum version 2.1.2-beta.19. No forced companion
  upgrade is introduced for previously compatible standard layouts.
- Include the redesigned 2.1.4 dashboard: prominent Span/Restore, collapsed
  status with a concise indicator, stable Show/Hide sizing and dark scrollbars.
- Add quiet, daily Store update availability checks and a static update action.
  The Store handles installation. Portable GitHub checks remain manual.
- Retain the Store settings-save hotfix and existing monitor-identity, custom
  layout, scaling, taskbar and window-recovery safeguards. Type /reload in WoW
  after spanning or changing Mainhand/layout.

### Validation and release status
- Merged add-on: 114 Lua 5.1 regression suites pass before final package checks.
  New exact-package and release validation is recorded in
  docs/PUBLICATION-2.1.5-PREPARATION-20261109.md.
- Companion uses the unchanged 2.1.5.1 executable submitted as Store package
  2.1.500.0. WACK passed all 13 required checks; one existing optional finding
  is reviewed. The local Defender scan found no threats, without a Microsoft
  file-review verdict or future detection guarantee.
- Store Submission 6 is in certification with automatic publication enabled.
  The publisher chose to proceed without awaiting private-flight acceptance.
  Full Store-delivered upgrade, real Available and real signed-out/offline
  observations remain unverified. Exact combined-package live WoW, full
  physical mixed-DPI/hotplug/three-monitor, Wine and complete all-client
  combat/protected-action acceptance remain open, separately from prior scoped QA.

## [2.1.3-beta.27] - 2026-11-08

### Matching Companion and add-on
- Continue the add-on sequence as 2.1.3 Pre-Release Beta 27 in all six manifests.
  Companion retains clean version 2.1.3. Its EXE version
  is 2.1.3.9; Store package 2.1.300.0 is submitted for certification with manual
  publication held. Store installs Companion only; the matching add-on is separate.
- Reuse the exact frozen portable EXE/ZIP matching the submitted Store executable.
  No runtime rebuild accompanies add-on reconciliation or publication packaging.

### Custom workspaces and backgrounds
- Standard spanning, game/workspace areas on one monitor, partial secondary-monitor
  areas, multiple workspaces and Flexible Layout, with visual area selection,
  previews, saved display plans and an option to return to standard layout.
- Named in-game workspace profiles, supported-panel routing, manual-position
  priority, separate region themes and installed background-library images.
- Retain Background Studio export/library support, per-region image/fit choices
  and theme fallback for missing images. General add-on profiles, workspace
  profiles and Blizzard HUD layouts remain separate.

### Companion reliability and guidance
- Map saved monitor identities to active Windows display targets rather than
  assuming the first monitor child belongs to an output. Handle stale, disabled,
  virtual and ambiguous display assignments with explicit review and safe refusal.
- Improve scaling/layout, HDR/SDR diagnostics, taskbar presentation, Restore and
  failure rollback. Bounded graphics-reset recovery applies to Retail/Anniversary.
- Refresh dashboard, Help and workspace editors, window icons and community links.
  Make Span WoW Now followed by manual /reload explicit after layout/Mainhand changes.

### Add-on fixes and compatibility
- Improve first-launch guidance, per-character setup and shared/character HUD
  reuse, explicit repair and recovery. Retain Ellesmere ownership and preview/import
  safeguards; imported or generated native layouts still require the user's reload.
- Preserve native bag state, separate/combined ownership and permitted saved-root
  placement through keyboard/controller combat reopening on Forever. Cold,
  restricted, secret and replacement-owned roots retain their guarded deferral.
- Preserve BetterBags/RestedXP and user-owned popup placement during automatic
  rescue. Improve native confirmation stacking, EncounterBar repair and external
  HUD ownership. Leave native map pin/content rebuilding to Blizzard on Forever.
- Improve supported add-on settings/Kerzo Escape and reversible close-button
  policies, Kerzo reload restoration, ForeverPlus warnings, bubble-font ownership
  and Ellesmere toolbar refitting after settled display changes.
- Retain Retail secret-value guards, workspace-aware tooltip/comparison bounds,
  native map/bag lifecycle and earlier Beta 26 onboarding/persistence fixes.
- Complete existing EFIGS translations and the 44 custom-workspace keys across
  deDE, frFR, itIT, esES and esMX. Other locale dictionaries retain existing fallback
  policy. Native-language layout acceptance remains distinct from dictionary tests.

### Verification and remaining acceptance
- Combined add-on: 109 Lua regression suites and six TOCs/Lua 5.1 syntax passed.
  Broader Companion, publication and website verification is recorded in
  docs/PUBLICATION-2.1.3-PREPARATION-20261108.md.
- Local WACK overall PASS, all 13 required tests passed; one optional finding is
  reviewed and retained. Local Defender scans were clean. The portable sample
  has no Defender file-review determination; local scans are not Microsoft approval.
- Native evidence remains scoped to its documented clients, builds and scenarios.
  Physical mixed-DPI/hotplug/three-monitor, Wine, combined exact-package live WoW
  and complete combat/protected-action acceptance remain separate open coverage.

Earlier candidate notes: docs/2.1.3-DEVELOPMENT-CHANGELOG.md.

## [2.1.2-beta.26] - 2026-11-01

### Anniversary panels and bags
- Improved native panel coexistence, Spellbook lifecycle and remembered standalone
  open/closed intent. Context-bound NPC interactions retain native closure.
- Restricted standalone Macro loading to its known native owner and rechecked
  current persistence, combat and window state before restoring it.
- Improved default bag identity, open/closed restoration and native bag layout
  during opening and closing. Replacement bag addons retain ownership.
- Retained the Anniversary map registration and cursor-scale corrections and
  earlier geometry-adjustment coalescing work from the Beta 25 candidate.

### Retail UI
- Corrected the generic popup-rescue interaction that made pet-battle controls
  disappear on mixed-height layouts, preserving native pet-battle visibility.
- Improved transient ownership across topology changes, feature disable and
  external mover takeover. Still-owned native anchors restore; custom owners yield.
- Improved Trading Post anchor/scale restoration independently and made generic
  popup callbacks read current geometry and honor the redirect option.
- Improved scenario/challenge toast placement after native layout transactions,
  including coalesced combat-deferred handling and expiration checks.

### Guidance and retained changes
- Includes the earlier Beta 25 setup recovery, handbook alignment and current
  confirmation button names. Non-English revised guidance uses labelled English
  fallback pending translation. Screenshot and capture guidance remains separate
  from runtime acceptance.
- This is an addon release candidate. Companion remains 2.1.2-beta.20; experimental
  HDR/dashboard, native graphics-reset and loading-art work is not shipped.

### Evidence and remaining checks
- The reported Retail pet-battle failure has user-confirmed acceptance.
- Anniversary test.11 default/replacement bag cases and reported Baganator/Bagnon
  open-before-reload, closed-before-reload and Escape behavior have user acceptance.
  Exact replacement versions were not recorded; this is not a full matrix pass.
- Six Retail ownership audit findings were accepted by assumption at the user's
  request, not by a newly recorded live session. Native timing, protected actions,
  combat/taint, cold login and broader topology/compatibility checks remain pending.
- All 82 Lua regression suites pass on the integrated candidate. Static and
  simulated checks do not establish native client or anti-taint correctness.
- The separate Anniversary memory-crash report remains unresolved. Geometry
  coalescing is a mitigation candidate. Forever release-client and direct Linux/
  Wine verification remain pending.

## [2.1.2-beta.25] - 2026-11-01

### Additional fixes in the updated package
- Preserved TBC Anniversary World Map native panel registration for map opening
  and lifecycle. Added a native cursor-scale adapter for inward map navigation,
  isolated from Retail, Forever and custom map owners. Opening has a partial
  reporter pass; cursor navigation and broader lifecycle acceptance remain pending.
- Coalesced rapid bezel-gap and game-bottom adjustments into one final layout
  after a short pause, retaining immediate value updates and current-state combat
  deferral. This is a candidate mitigation for adjustment stalls, not a confirmed
  graphics-device recovery or memory-crash fix.
- Added opt-in Retail notification capture for support: /offhand notifycapture
  start, stop and show. Collection is bounded to one hour and 64 recent changes;
  captures remain session-only and normal diagnostics stay compact.

### Setup and recovery
- Aligned the in-game handbook and expanded placement help with Companion-first
  setup, current confirmation buttons and missing-only recovery. Revised locale
  overrides use English fallback until translated; new help-card captures follow
  live wrapping/scrolling review.
- Calibration now pauses with actionable instructions when Companion geometry is
  missing or does not match the window. Apply Span WoW Now in the game world,
  then Reload UI to resume the same step. Maximizing one monitor is not spanning.
- A full Blizzard Edit Mode layout list now opens guided recovery: export or
  delete an unused layout yourself, close Edit Mode, then retry HUD creation.
  Offhand never deletes a layout automatically.
- Repair HUD uses the same capacity recovery and retires obsolete repair prompts
  after successful layout creation, leaving the reload prompt as the next action.
- Kept the wizard centered through span/restore and reflowed guidance paragraphs
  to prevent truncation or overflow. Added clearer failure-specific HUD guidance.
- Shortened the settings tagline to "Dual-wield your monitors." and clarified
  the addon-list description.
- Guarded Retail tooltip bounds against secret, missing and nonfinite coordinates
  before arithmetic, including Encounter Warnings tooltips in Edit Mode.

### Retail compatibility candidates
- Added Mainhand presentation for cinematic/movie playback and the native skip
  confirmation, preserving Blizzard input, playback and visibility ownership.
- Expanded native group-confirmation stack handling and added Mainhand placement
  for keystone insertion, completion banners and event toasts. Native links,
  offsets, handlers and external ownership are preserved.
- Added a native-anchor adapter for Retail override/vehicle presentation.
- Hardened shared HUD layout identity: character-named layouts cannot be adopted
  by another character; explicit setup can preserve a tuned legacy layout;
  GUID tracking distinguishes future same-name character recreations.

### Evidence and remaining checks
- Setup/full-slot Repair HUD recovery was accepted on Anniversary and Retail.
  Shared selection and tuned placement were accepted on the reported Retail setup.
- All 73 Lua 5.1 suites pass on the integrated source. These are simulated tests,
  not proof of combat/taint safety or native action correctness.
- Expanded Retail notification, cinematic and vehicle candidates still require
  targeted live acceptance, including real native actions and current taint logs.
  Translation expansion, narrow Mainhand layouts and other clients need retesting.
- The Anniversary manual-span memory-crash report remains unresolved; this build
  does not claim an out-of-memory fix. Forever release-client testing is pending.
- Companion remains 2.1.2-beta.20. Experimental HDR/dashboard, native graphics-reset
  recovery and loading-art changes are not included in the release executable.

## [2.1.2-beta.24] - 2026-10-30

### Fixed and improved
- Improved workspace chat position restoration and docked-tab visibility handling,
  including ownership detection for Ellesmere UI. Real incoming multi-tab traffic
  and the reported top-left position through zoning still need user verification.
- Restored Retail Spellbook availability, retained the selected Spellbook/Talents
  tab across reloads, and fitted wider Talents content inside the workspace.
  Panels closed before reload now stay closed.
- Preserved Retail World Map native panel registration and lifecycle when moved
  to Offhand, fixing the invisible map observed with OpenMap installed. This
  Offhand compatibility fix is included in Beta 24 and does not require changes
  to OpenMap.
- Added compatible shared Mainhand HUD layout reuse across characters while
  preserving character-specific rollback sources and external-addon anchors.
- Improved Mainhand bounds for world tooltips and supported speech bubbles.
- Improved Ellesmere bags, chat and status-bar ownership handling.
- Made Recover Missing UI clearer, with readable paragraphs, smaller body text,
  an opaque background and confirmation sizing that fits Mainhand.
- Added 0.1 percentage-point manual seam adjustments and decimal input.
- Updated setup guidance to recommend Companion first, explain UI repositioning,
  and recommend backing up Blizzard layouts and addon profiles before setup.

### Verified on Retail
- Tested packaged Offhand Beta 24 with an unmodified CurseForge installation of
  OpenMap v0.7.1-beta on Retail 12.1.5. After restarting, the map remained visible
  through repeated opening/closing, zooming and zone hovering, with no fresh
  errors reported. No local OpenMap patches were used for this retest.

### Known limitations and test focus
- Native loading artwork still uses the entire spanned WoW window and can crop
  across unequal or offset displays. Use Companion's Restore Window before
  loading, then Span WoW Now after returning to the world, as a manual workaround.
- Real incoming chat across tabs, exact top-left chat persistence through zoning,
  two-character shared-layout reuse/rollback and the reported mixed-landscape
  border need further live verification. Combat/taint and physical stacked-display
  tooltip/bubble checks remain outstanding. Other clients need targeted retesting.
- This is an addon-only beta. Companion remains 2.1.2-beta.20; no native loading
  resize, graphics-reset recovery or Companion binary changes are included.

## [2.1.2-beta.23] - 2026-10-26

### Improved
- Reorganized addon services for clearer ownership of workspace panels,
  persistence, client compatibility, HUD recovery and Edit Mode integration.
- Refreshed settings with five-page navigation, section shortcuts, remembered
  page scrolling, consistent control styling and better dialog fitting.
- Improved slider dragging, typed values, decimal-comma entry, step buttons and
  synchronization when switching profiles. Companion-owned geometry controls
  consistently reflect their locked state.
- Reworked first-time setup with method-specific instructions, detected Windowed
  state, resumable calibration and Mainhand/Offhand region labels.
- Improved translated-text spacing, theme/help presentation and calibration
  validation messages without changing existing saved profiles.

### Fixed
- Restoring an ordinary window now selects the recorded source HUD layout;
  spanning again restores the character's Mainhand layout. Manual layout choices
  remain respected, and preset selection uses the correct layout-list index.
- Corrected Anniversary native action-bar placement while preserving Blizzard's
  artwork, controls and relative anchors.
- Corrected default Retail XP/reputation bar placement above the main action bar.
- Kept setup dialogs and confirmations reachable and correctly layered.
- Recentered already-open menus and Graphics Options after restoring the window.
- Corrected the legacy close-all-windows bag-provider decision scope.
- Removed the verified recurring Retail controller-detection CPU spike when the
  client lacks the Gamepad enum, avoiding unnecessary copies of preset trees.
- Reduced empty bag-snapshot allocations and unchanged addon-owned drag-handle
  layout writes; controller detection uses a guarded scalar fast path where
  supported. These additional changes have automated coverage, not an FPS claim.

### Companion and compatibility
- This is an addon-only update. Complete/portable downloads retain the unchanged
  Companion `2.1.2-beta.20`, with the existing protocol and minimum version.
- Experimental Companion VSync/graphics-reset recovery and graininess changes
  are not included. They remain separate integration work awaiting final-artifact
  testing. Beta 23 does not claim to fix the native graphics-reset issue.
- Existing client interface declarations are retained. Linux/Wine and original
  Wrath 3.3.5a support retain their existing experimental limitations.

## [2.1.2-beta.22] - 2026-10-22

### Compatibility
- Added Retail 12.1.7 interface `120107` to the generic and Mainline manifests,
  retaining Retail 12.1.5 and all previously declared client targets. This is
  package metadata compatibility; live 12.1.7 runtime testing remains pending.

### Added
- `/offhand diag full` provides detailed feature probes on request. The default
  report keeps versions, display geometry, persistence, Edit Mode and map
  ownership, with recovery details when relevant. Historical HUD bounds,
  controller counters and animation probes are no longer collected by default.
- Offhand can now load the optional, user-owned `Offhand_UserMedia` addon
  generated by the website's Background Studio. The Themes tab provides an
  explicit enable toggle plus Studio, Fill, Fit, and Stretch choices. Package
  metadata is validated before use, power-of-two texture padding is excluded,
  and the normal canvas theme remains the safe fallback.
- Background Studio media schema 2 stores presentation values as declarative
  TOC metadata and no longer generates or loads `Background.lua`. Its local ZIP
  importer accepts the older schema only for conversion, enforces an exact file
  layout and bounded stored entries, and omits executable Lua from the newly
  generated replacement.
- Forever now exposes a visible **Toggle gameplay and window focus** key
  binding. Players can assign a controller button or chord to
  Forever's native hidden `TOGGLEUIFOCUS` action, releasing a window after any
  interaction without reaching for the mouse. Offhand does not replace or
  modify Blizzard's focus stack.
- Forever profiles now include a **Show 'Drag to move' handles** option under
  Offhand Monitor. It is enabled by default and can immediately hide or restore
  the addon-owned mouse mover bars without changing saved panel positions,
  centering, or native Gamepad navigation.
- Group-loot positioning now offers an optional downward stack direction for
  players who place the first-roll anchor near the top of Mainhand. Blizzard's
  upward direction remains the default for all existing and new profiles.

### Fixed
- Forever now accepts a Companion span when the physical-size API still
  reports one selected monitor and the live UI canvas independently matches
  the full span. Restored and ambiguous canvases retain mismatch protection.
  Setup detection uses the accepted full-span dimensions for workspace sizes.
- World-map geometry now yields to OpenMap's own saved position and scale,
  while Offhand retains workspace reopening. This prevents Offhand's mover
  and restore paths from competing with OpenMap's window management.
- Remembered FancyZones and manual canvases now remain the selected geometry
  source, so an older generated Companion topology cannot reject the smaller
  render area of an otherwise valid bordered Windowed client.
- The auto-configuration wizard now keeps the player on Step 4 when stale
  Companion topology or a Companion version mismatch blocks completion. The
  actionable recovery message appears beneath the calibration controls instead
  of unexpectedly returning the wizard to Step 1.
- A visible Forever Professions panel no longer loses its `Drag to move` grip
  when its first attachment attempt occurs while native Gamepad or another
  protected interface state owns the panel tree. Offhand now retries only
  visible, still-unattached Professions roots after the keyboard interface is
  safe, without reopening or repositioning panels that already have a grip.
- Opening another Blizzard panel no longer leaves an already-visible Offhand
  World Map at the shared top-left UIPanel anchor. The common panel transaction
  repair now starts the map's addon-owned, generation-scoped settlement after
  both opening and closing panels. Its bounded chained passes outlast nested
  native layout timers, restore only displaced geometry, and do not install
  handlers on the protected map tree. Replacement-bag visibility is not
  sampled during the temporary panel transaction.
- Forever now persists the current `ProfessionsFrame` root as well as the older
  `ProfessionsBookFrame` name. The hidden load-on-demand frame is prepared
  before its first visible layout pass, and position settlement no longer
  repeatedly hides and reopens the native panel. This removes the first-open
  anchor flash and repeated open/close audio while retaining Offhand placement
  across `/reload`.
- Social and Guild & Communities placement is now repaired after Blizzard's
  completed `UpdateUIPanelPositions` transaction, including unrelated panels
  which reuse the shared left slot. A root-anchor observer supplies a bounded
  next-frame fallback for later native layout continuations. Saved Mainhand and
  Offhand positions are restored, while an unsaved Social frame accidentally
  displaced into Offhand returns to its remembered Mainhand position. Forever's
  live `SocialUIFrame` root and older Friends aliases receive the same narrow
  out-of-combat, root-anchor-only exception as the Gamepad adapter. The first
  stable Mainhand coordinate is retained for the session, unchanged panels
  receive no anchor rewrite, and an unexpected native `SetPoint` is corrected
  synchronously before the next render.
- Opening Options no longer reopens Bagnon behind the still-visible Settings
  panel. Offhand retains the saved Offhand bag snapshot and restores it once
  after Settings closes, avoiding the transient bag flash and opening cue.
- Moving the Auction House or another NPC-bound panel to Offhand no longer
  detaches it with a native hide and direct-show cycle. These panels retain
  Blizzard's active interaction transaction, preserve native Escape and close
  behavior, and restore their saved monitor position on the next native open.
- Forever Gamepad movers now yield completely to Bagnon, Baganator, and other
  replacement-bag owners, so native bag roots no longer receive an Offhand
  `Drag to move` handle beneath the replacement UI. Social discovery also
  accepts Forever's alternate Friends roots while retaining the same protected
  root-only movement boundary.
- The controller-focus setup action now opens **Gamepad (Alpha)** instead of
  keyboard Keybindings, where players can enter Controller Configuration and
  assign Offhand's focus action. Forever's alternate `HEADER_OFFHAND` lookup is
  initialized alongside the standard binding header, removing the placeholder
  heading from the binding list.
- Gamepad help now states that Back and Escape retain Blizzard's native window
  dismissal behavior. Offhand delegates to Blizzard's native UI-focus action
  for controller-only unfocus and does not reopen protected windows from an
  Escape transaction.
- Forever now pauses all protected Gamepad destination and radial-menu anchor
  work for one second whenever the native interface style changes. The adapter
  then observes at a bounded rate instead of every rendered frame, and visible
  protected panels are left to Blizzard until they hide. This narrows the
  client-crash risk reported while toggling Gamepad mode.
- Existing Forever installations with the former Professions compatibility
  switch saved as disabled now migrate once to the enabled default. The hidden
  compatibility card no longer leaves Professions movement inaccessible, while
  the internal emergency-disable API remains available.
- Opening Social or Guild & Communities reapplies both panels' saved Mainhand
  or Offhand anchors in the same UI turn. The common panel-open repair above
  also covers displacement caused by other Blizzard windows.
- Forever's Gamepad destination anchors and `Drag to move` handles now activate
  only while the native Gamepad UI setting is enabled. A remembered Gamepad HUD
  layout no longer leaks the adapter into keyboard mode, so native panel
  placement and Escape behavior remain untouched and panels no longer jump
  from their keyboard anchor to a delayed saved Gamepad position. The Offhand
  binding category is also declared only once, removing the duplicate-header
  Lua warning at login.
- Forever's complete `/reload` fallback now tags per-character state with the
  character that wrote it. Account settings can still recover across
  characters, but Edit Mode preferences and Mainhand layout provenance cannot
  leak between them. Mainhand HUD creation also rejects a foreign character's
  generated target while retaining its safe Modern or Classic source preset,
  so normal and Gamepad layouts remain distinct for the selected character.
- Forever's **Repair HUD** now targets an unreachable Party or Raid Edit Mode
  entry instead of treating movement of unrelated HUD systems as a successful
  repair. System-relative group anchors are rebased through Blizzard's saved
  layout data into Mainhand, customized reachable layouts remain unchanged
  during ordinary generation, and a missing group entry now fails explicitly
  rather than starting a reload-and-prompt loop. `/offhand diag` now includes
  group-frame bounds and protected-HUD recovery state for follow-up reports.
- Bagnon's one-bag inventory now participates in Offhand workspace persistence.
  Escape preserves an open Offhand bag while still opening or closing the Game
  Menu, `/reload` restores the bag through Bagnon's public frame manager, and
  Bagnon's own close button or bag key continues to close it explicitly. A live
  Forever Gamepad test exposed that observing the root with `OnShow`/`OnHide`
  hooks entered Blizzard's protected focus ancestry. Bagnon discovery and
  Escape pairing now run only from Offhand-owned observers and secure global
  transaction hooks; Gamepad mode performs no Bagnon root inspection, reopen,
  reanchor or chrome update.
- Opening or closing Professions no longer converts its temporary Bagnon
  cleanup into an explicit bag close outside native Gamepad focus. Options
  defers restoration until Settings closes. Both paths use Bagnon's public
  frame manager and install no scripts on its root. Professions retains
  Blizzard's native panel lifecycle instead of using a hide/show slot eviction.
- Leatrix Maps is now the sole owner of World Map scale and anchors whenever it
  is loaded. Offhand retains only its independent workspace visibility contract,
  so Escape, simultaneous panels and reload restoration remain supported without
  competing with Leatrix during Professions or map layout changes.
- World-text fine tuning now applies on equal-height spans. The previous native
  topology shortcut also bypassed the user multiplier, causing the 50% setting
  to leave `WorldTextScale_v2` at 100%.
- Workspace window locking now waits for the normal login or `/reload`
  restoration to finish before active close recovery begins. Active recovery
  uses one bounded, short settlement path for maps, bags and Character instead
  of repeatedly accumulating full startup restoration callbacks.
- Slider drags now commit the thumb's final displayed value on mouse release,
  so Character workspace scaling updates immediately without requiring a
  subsequent step-button click.
- Retail 12.1.5 now uses the correct `120105` interface number in the generic
  and Mainline manifests, preventing the client from marking Offhand out of
  date. The invalid `121500` and redundant `121000` values were removed.
- Forever's native gamepad interface no longer receives Offhand-owned child
  drag controls during login or `/reload`. Offhand now detects the live input
  interface style, leaves SmartNavigation-managed Blizzard window structures
  untouched, suspends its broad popup re-anchoring scan, does not automatically
  reopen panels or bags, and avoids panel-slot and Escape-registry mutations
  while native gamepad navigation is active. Player-opened windows still return
  to their saved Offhand positions. ConsolePort continues to retain ownership
  of its protected layouts. The panel lifecycle diagnosis and initial fix were
  contributed by Frosted (`bitwize01`) in
  [PR #18](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/18).
- Offhand dialogs use addon-owned cards while native Gamepad UI is active, so
  setup links, confirmation prompts, recovery choices and reload notices no
  longer activate Blizzard's protected `StaticPopupGamepad` focus stack.
  Keyboard and mouse mode continues to use Blizzard's standard popups. The
  addon-owned cards are centered within Mainhand.
- Forever no longer rewrites or refreshes the native `Gamepad (Preset)`. Live
  testing showed that runtime preset-manager mutation taints Blizzard Edit
  Mode and later secret-value reads in `CompactUnitFrame`. On current Forever
  builds, the player-clicked Mainhand HUD action instead copies the native
  Gamepad preset into an Offhand-owned custom layout, translates that copy,
  saves and selects it through the public Edit Mode APIs, then asks the player
  to `/reload` so the Edit Mode transaction cannot taint later gameplay.
  ConsolePort layouts remain externally owned.
- Forever's native Gamepad radial Main Menu opened by Start is centered within
  Mainhand even though it is not exposed through Edit Mode. Offhand identifies
  the localized visual container without attaching code to the Blizzard frame
  tree, adjusts only an unprotected root anchor outside combat, and restores
  Blizzard's original anchor when native Gamepad mode or spanning is inactive.
- Forever now centers eligible fixed Character, Map and Quest Log, Chat
  Channels, native bag, Options, AddOns, and Customer Support destinations opened from the
  Gamepad radial menu. A bounded addon-owned observer changes only a shown,
  unprotected root anchor, installs nothing in the native frame tree, performs
  no combat writes, and restores the original anchor only while it still owns
  the applied position. Every simultaneously visible supported root receives
  its own Offhand-owned drag bar without becoming a child of the Blizzard panel
  or changing its scripts, movability, focus, or input metadata. The observer
  now settles newly shown roots before the next render to avoid a visible jump
  from the native anchor. Completed offsets are saved per character.
- The native Gamepad HUD path never mutates preset tables or invokes an Edit
  Mode manager refresh. It uses only `SaveLayouts` and Blizzard's public
  custom-layout activation APIs from the explicit player action, preserving
  the built-in preset while allowing the Mainhand HUD to be applied.
- Forever now automatically recovers the named Edit Mode save, rename, import,
  delete, and unsaved-changes dialogs when native Gamepad mode anchors an
  unprotected dialog root in the mixed-height void. Recovery remains outside
  combat and does not touch dialog buttons or Gamepad focus handlers.
- Pet battles now place their complete native interface inside Mainhand instead
  of splitting the top and bottom panels across the monitor seam. Offhand
  prepares Blizzard's full-screen pet-battle root before combat lockdown,
  preserves its internal layout and visibility lifecycle, and yields when a
  user or another addon has supplied a custom anchor.
- Retail reload restoration no longer re-enters the character sheet's
  hide/show lifecycle while its PaperDoll view is expanding. The frame is
  detached from Blizzard's panel slot before opening and receives Blizzard's
  own final display refresh, keeping the properties pane inside the character
  window on the first login or `/reload` presentation.

## [2.1.2-beta.21] - 2026-10-13

### Added
- Group-loot rolls can now be positioned from Display settings with an
  Offhand-owned draggable preview. The saved position is proportional to the
  Mainhand viewport, additional rolls retain Blizzard's upward stacking, and a
  reset button restores the lower-center default. Movement is unavailable in
  combat and yields when another addon owns a roll anchor. Layout refreshes are
  suspended for the preview while it is actively being dragged, preventing it
  from jittering toward its previously saved position.

### Fixed
- Group-loot rolls now remain inside Mainhand during combat. Offhand follows
  Blizzard's native group-loot update and redirects the individual roll rows,
  so later movement of Blizzard's managed alert container cannot pull them back
  to the monitor seam. Native stacking is retained, and custom row movers keep
  ownership instead of being overwritten.

### Changed
- `/offhand diag` now reports a concise current support snapshot instead of the
  accumulated renderer, anti-aliasing, nameplate, bag, cinematic, panel-reload,
  Professions, party-frame, and protected-HUD probes used by resolved test
  investigations. It retains environment and topology context while focusing
  live Beta 21 evidence on combat-text scaling, speech-bubble replacement,
  group-loot secure positioning, Edit Mode, and loaded compatibility addons.
- World text compensation is now topology-aware and user-adjustable. Equal-height
  spans retain Blizzard's native combat/XP scale, while mixed-height spans use
  the automatic correction with an independent on/off switch and 50–150% fine
  tuning. On affected mixed-height Forever spans, speech-bubble compensation now
  leaves Blizzard's world-positioned frame untouched and overlays a normal-size,
  classic-styled bubble. Equal-height and unspanned layouts remain completely
  native, EllesmereUI customization takes precedence, and a separate 50–150%
  slider fine-tunes only Offhand's replacement.
- Companion download guidance now recommends the Microsoft Store for Windows
  while retaining the version-matched GitHub ZIP for portable and Linux/Wine
  use. The in-game guide, settings, generated GitHub release notes, and Discord
  release announcements now use the same channel distinction.
- Added an initial compatibility target for the original WoW 3.3.5a client
  (`Interface 30300`). A legacy-only runtime adapter supplies the timer and
  physical-window primitives used by Offhand, while Backdrop and visibility
  code now falls back to APIs available in Wrath. This target remains
  experimental until exercised on a real 3.3.5a client.
- Companion 2.1.2 Beta 20 is the current public testing build. Addon manifests now
  identify the actual addon release separately from Companion protocol `1` and
  minimum Companion version `2.1.2-beta.19`, so later addon-only releases can
  reuse the exact approved Companion bytes without rebuilding them.
- The Companion now respects the configured automatic-span delay on Forever as
  well as other clients. Choose `0` explicitly when immediate pre-login
  spanning is desired.
- The Companion no longer registers system-wide hotkeys and adds a managed
  **Identify Displays** overlay for mapping Offhand display numbers and roles.
- The user-initiated update check now reads the official Offhand repository's
  published release list. Beta installations include published prereleases,
  stable installations ignore them, and Companion-specific release metadata
  prevents addon-only version bumps from producing false update prompts.
- The settings header now shows the Companion release paired with the installed
  addon. Its version tooltip lists the exact addon build and paired Companion
  build separately, and explains that WoW cannot inspect the executable that is
  actually running.
- Forever users whose client opens Professions reliably can explicitly enable
  experimental movement from a new collapsed Advanced compatibility card. The
  override is off by default, requires a crash warning confirmation, resets on
  client build changes, and supports only delayed dragging and position restore;
  automatic opening, Escape protection and reload persistence remain disabled.
- Addon metadata now separates the addon's independently advancing public
  release from the Companion protocol and minimum supported Companion build.
- Companion display-plan and activity-log messages now wrap instead of drawing
  long missing-monitor diagnostics outside their cards.
- Companion replaces the former Hotkey selector with the display-identification
  control, avoiding the prior overlap and removing the global-hotkey behavior.
- Companion documents an experimental same-prefix, same-runner Wine path,
  including a Lutris pre-launch example and Linux extraction checks, while
  keeping native X11 and compositor-specific Wayland support as separate work.
- Release ZIPs now use portable forward-slash entry paths so Linux extractors
  preserve the addon directory tree without a custom deflattening script.
- The executable in the complete release bundle is now consistently named
  `Offhand.exe`, matching the standalone file and Companion archive.
- Addon-only release automation now restores the published Beta 19 Companion,
  verifies its exact SHA-256, and reuses those frozen bytes in the complete
  bundle and the stable `releases/latest/download` asset names. Rebuilding the
  Companion still requires an explicit Companion-change release lane.
- Companion no longer creates a Windows Run-key startup entry or inspects
  process security tokens. Removing these nonessential beta.11 additions
  reduces overlap with generic antivirus heuristics while retaining the
  Companion's required window-management behavior.
- Companion update actions now follow the installation channel. Microsoft Store
  packages open the official Store product page without querying GitHub, while
  portable builds retain the explicit, user-initiated GitHub release check.

### Fixed
- Leatrix Maps player/cursor coordinates no longer retain their enlarged
  pre-span font raster until `/reload`. After a live display transition,
  Offhand now refreshes only coordinate-like font strings anchored to the
  bottom of `WorldMapFrame`, preserving their existing font data while leaving
  Leatrix's map scale, anchors, scripts, settings, and saved variables untouched.
- Speech-bubble replacement now reacts to bubble-producing chat events and
  rescans again on the next frame, removing the visible tenth-second shrink on
  the first bubble after spanning. Percentage fields now restore their unit
  after Enter even when the value is unchanged, and slider dragging uses a
  gentler physical-pixel curve. The speech-bubble size control is labelled as
  the replacement size so its scope is explicit.
- `/offhand diag` no longer aborts when a client omits an optional renderer
  CVar; missing formatted values are reported as `unavailable` and the
  remaining diagnostic sections continue.
- Floating combat, damage, healing and experience text now uses the same
  geometry-derived absolute visual baseline as the Mainhand HUD on clients
  exposing a native scale control. Capability detection prefers Forever's
  `WorldTextScale_v2` and falls back to legacy `WorldTextScale`; the selected
  key and player's original value are preserved for exact restoration. Live
  Forever testing confirms the versioned control corrects damage and XP text
  immediately and across reloads. Forever speech-bubble frames are left at
  their native scale while this control is active, preventing the direct frame
  compensation from displacing bubbles toward the game-view origin. Live frame
  diagnostics identified a native WorldFrame-anchored root and one anonymous
  visual child owning both the FontString and all NineSlice textures. Because
  scaling either frame also rescales Forever's position offsets, Offhand keeps
  all Forever speech-bubble frames, anchors, NineSlice textures and fonts under
  Blizzard ownership. Live testing showed the Beta 19 native bubble was already
  correct, while every attempted shell compensation caused displacement,
  deformation or disappearance. Offhand performs only a one-time cleanup of
  font/texture state written by the affected beta iterations; the native
  13-point font baseline is retained for that recovery. Combat, healing and XP
  text remain independently corrected through `WorldTextScale_v2`. Beta 22 testing
  separately proved engine text ignores WorldFrame scaling, so that root
  remains native. A live EllesmereUI comparison subsequently proved that an
  addon-owned visual can safely follow the untouched outer carrier across span
  and restore transitions. Offhand now uses that narrower architecture only on
  affected mixed-height spans: it mirrors the already-formatted native text into
  Blizzard's classic chat-bubble artwork, hides only the accessible native visual
  child after the replacement is ready, and restores it on every ownership exit.
  Instances, failures, hidden children and EllesmereUI-managed bubbles fail open
  to their existing owner.
- Forever no longer synthesizes visibility, docking, or floating presentation
  for the built-in Combat Log. Positive native dock or tab-parent evidence now
  immediately returns `ChatFrame2` to Blizzard; if the removed unsafe recovery
  records that it previously ran, Offhand repairs its persisted dock bit,
  removes stale placement, and hides the inactive Combat Log bleeding over
  General. Hidden or ambiguously detached Combat Logs remain
  untouched; only an already-visible, explicitly detached Combat Log may have
  its saved position restored. Custom detached chat windows retain the existing
  settlement and presentation recovery. Generic persistent-panel restoration
  now excludes every Forever secondary Blizzard chat frame, preventing a stale
  `ChatFrame2` record from resizing, reanchoring, or showing the docked Combat
  Log before Blizzard finishes rebuilding its dock. Only the existing tracked
  chat path may restore a secondary frame after settled evidence proves it is
  detached. Offhand also leaves Forever's primary chat button side entirely to
  Blizzard Edit Mode.
- First-time onboarding now supports manual dual-display and intentional
  single-ultrawide layouts at Step 4 without requiring Companion topology.
  Because WoW cannot report physical monitor boundaries, manual users receive
  an explicit confirmation instead of a false automatic-detection claim;
  stale Companion topology remains blocked. The calibration recommendation for
  a 21:9 single display preserves a 16:9 Mainhand and assigns the remaining
  width to Offhand.
- The final wizard step now offers a confirmed **Finish Without HUD Layout**
  path when Blizzard's custom-layout cap, combat state, or an unavailable Edit
  Mode API prevents HUD generation. The per-character deferral completes
  onboarding without claiming protected frames were repaired, remains visible
  in Recovery & Preview, and suppresses an immediate automatic repair prompt;
  creating or repairing the layout later clears the deferral.
- The setup wizard and Recovery panel now replace the internal `span` HUD-layout
  failure token with actionable guidance. A stale Companion topology is blocked
  during wizard preflight and explains both respan and manual-setup recovery;
  other unconfirmed spans direct the user to Windowed mode and `/offhand diag`.
- Forever World Map restore queues now keep every generation/pending marker in
  addon-owned weak state instead of writing generic `_Offhand*` fields onto
  `WorldMapFrame`. M/L geometry settlement also runs from Offhand's independent
  observer after Blizzard's protected toggle stack has returned. Its initial
  hidden construction frame no longer erases a saved open marker, and the first
  geometry settlement runs immediately on the observed visibility edge to
  reduce the opening reposition. Placement, scaling, dragging, reload
  persistence, and open state remain Offhand-owned.
- Forever native backpacks again persist both position and intentional open
  state on the Offhand canvas. A bag left open reopens after `/reload`, Escape
  and system-panel cleanup restore it through Blizzard's public bag APIs, and
  explicit B or close-button actions clear the marker and remain closed. The
  recovery path never directly shows an uninitialized native bag frame.
  Forever's direct `ToggleAllBags`, `ToggleBag`, and default-B
  `ToggleBackpack` paths are treated as explicit even when they bypass
  `CloseAllBags`, so B remains responsive immediately after the Game Menu
  closes. The former three-second panel-transition grace timer has been removed;
  Settings/AddOns/Edit Mode recovery now depends on visible panel state,
  visibility edges, and same-turn navigation markers instead of elapsed time.
- Manual **Restore Window** now returns to the remembered pre-span bordered
  bounds instead of first filling the complete Mainhand work area. This avoids
  the observed two-stage resize that could make Retail lose and recreate its
  D3D12 device, briefly freezing the client while textures loaded again.
  Missing-display recovery continues to fill the surviving Mainhand.
- Unit context menus near a Mainhand edge now remain inside the physical game
  view instead of treating the complete spanned desktop as usable space and
  extending downward or sideways off-screen. Modern menu proxies and legacy
  dropdown lists are handled without recurring discovery scans.
- Accessible world-owned nameplates use UIParent's absolute spanned-layout
  scale, while clients exposing `WorldTextScale_v2` or legacy
  `WorldTextScale` apply the same baseline to engine text without changing
  WorldFrame. The disproven Forever root fallback has been removed.
- Retail friendly player nameplates no longer become blank health bars outside
  instances when the friendly-name CVar is disabled. While Offhand owns an
  active span and friendly plates are enabled, it writes Retail's canonical
  boolean token, keeps their names visible through later CVar refreshes, and
  restores the player's exact prior preference when the span is removed.
- Item and comparison tooltips opened from an Offhand-side bag now treat the
  physical workspace edge as their boundary. Offhand preserves Blizzard's
  comparison-card dependency graph and translates only the primary tooltip
  after the completed comparison transaction, preventing circular anchors and
  leaving a small seam margin. Cursor-, world- and Mainhand-owned tooltips
  retain Blizzard's placement.
- An explicit Retail drag of the primary or combined backpack into Mainhand now
  retains its clamped drop point instead of clearing user placement and
  immediately returning the bag to Blizzard's default bottom-right anchor.
- Closing a custom Blizzard chat window now retires its Offhand placement so it
  remains closed after reload. Re-docked tabs also adopt the primary chat
  window's font size as well as its dimensions.
- Addon-bag discovery no longer scans WoW's complete global namespace every
  second. EllesmereUI roots are resolved directly, saved Baganator roots are
  resolved by name, and new Baganator frame groups are learned from its
  lifecycle callbacks. Workspace close-button refreshes now consume that small
  shared registry instead of performing their own recurring global scan.
- Forever's Edit Mode control recovery now remains available after Companion
  restores WoW to one display with a stale spanned topology. The read-only
  detector covers both the manager and its separate settings dialog; only the
  explicit recovery-popup click centers shown, unprotected control surfaces.
- Detached native chat backgrounds now receive a bounded final presentation
  replay after Forever's delayed Settings fade, preserving the player's saved
  color and opacity instead of losing them when the chat Settings UI opens.
  Settings initialization is observed even when Blizzard marks its color/alpha
  replay `doNotSave`; an addon-owned Settings-state observer also covers native
  fades that bypass both setters. Reload-time dock/save callbacks no longer
  delete detached positions; only an observed user re-dock relinquishes them. A one-time Forever
  migration reopens and recaptures a detached Combat Log hidden by the affected
  beta while retaining Blizzard's native position.
- Forever's native Blizzard bags can again be placed and restored on the
  Offhand workspace through an isolated `UIParent`-owned title grip. Offhand
  installs no scripts or hooks on the bag, its title/close controls, item
  buttons, bag functions, or Blizzard's anchor manager; only a user-initiated
  root move and an out-of-combat root-anchor restore cross into the native
  frame. Existing native-bag snapshots are retained, reload restoration uses
  Blizzard's own opener, and custom bag addons remain independently supported.
  Returning the bag to Mainhand clears both the active-root and shared-family
  workspace snapshots so the observer cannot pull it back across the seam.
  The observer now preserves a tracked workspace bag when Escape closes it and
  also completes Forever's consumed Game Menu toggle. After the native call
  stack ends, Offhand applies the already-requested menu visibility change
  directly, then reopens the bag through Blizzard's native API. It never calls
  `ToggleGameMenu` from deferred addon code, avoiding Forever's protected
  `SpellStopCasting` path. Secure post-hooks on the
  global close/toggle transaction distinguish Escape and system cleanup from
  B/X without attaching to the native bag tree or replacing Blizzard functions.
  The isolated bag controller also observes Settings, AddOns and Edit Mode
  visibility so their delayed native cleanup cannot discard the tracked bag;
  explicit B/X closes remain authoritative while those panels are open.
  If Forever hides the bag root but leaves its logical-open state set, Offhand
  normalizes that mismatch through Blizzard's toggle/open APIs before restoring
  it, rather than clearing persistence or directly showing an uninitialized
  `ContainerFrame` shell.
  Forever can reject all native bag APIs while Options, AddOns or Edit Mode owns
  the modal UI. In that narrow state, Offhand may re-show only the same bag root
  it observed fully initialized and visible immediately before the transition;
  the fallback cannot construct or expose an unseen login/reload shell.
  A bounded transition window bridges lazy Settings discovery and the additional
  cleanup performed when AddOn List closes. Secure post-hooks on Blizzard's
  Settings-opening APIs identify Options' own `ToggleAllBags` cleanup before
  its frame is observable. Forever builds that bypass those APIs are covered by
  the simultaneous open-to-hidden Game Menu transition; an ordinary B/X close
  outside panel navigation still cancels the window.
  Settings' older immediate recovery path also retains the tracked-open intent
  when the modal panel rejects native bag APIs, allowing the isolated controller
  to complete recovery instead of discarding persistence.
  Anchors settle every rendered frame so the
  default bottom-right opening position is corrected before paint.
  This replaces the overly broad OH-FOR-006 containment that removed native
  bag workspace support while preserving the protected item-click boundary.
- Group-loot rolls now use the restricted secure Mainhand positioner and a
  secure post-layout wrapper on Blizzard's roll frames. This corrects the
  container's initially unanchored load state and the
  `BottomManagedFrameContainer` reset that occurs after the pre-combat anchor,
  keeping the roll UI out of the monitor seam without adding an insecure hook
  to Blizzard's loot path.
- Detached Blizzard chat windows placed on Mainhand now retain their individual
  positions through Forever login and UI reloads instead of stacking at the
  full-span center. Offhand restores both Mainhand and workspace chat snapshots
  after Forever's late native chat layout while preserving deliberate moves,
  even when Forever leaves stale dock flags on a detached frame. Offhand leaves
  the tracked window shown before committing its observed detached state, then
  clears the stale runtime dock flag and reapplies Blizzard's saved floating
  color, opacity, and fade-in. This includes custom windows left without legacy
  dock flags by an earlier beta. Later color-picker changes receive the same
  next-frame appearance refresh so their newly saved values remain visible.
  Re-docking a detached tab clears its Offhand snapshot and adopts the primary
  dock's dimensions instead of retaining its detached size.
- When Chattynator is loaded, Offhand now leaves its borrowed native chat frames
  entirely under Chattynator ownership. Stale `ChatFrameN` snapshots are cleared
  without hooking, clamping, resizing, or reanchoring the embedded Combat Log;
  Offhand also leaves Chattynator's custom windows and shared text input alone.
- Companion now repairs a generated display-topology snapshot when an addon
  update replaces it with the packaged placeholder while WoW is still exactly
  spanned. The window is not moved; the repaired handoff becomes active after
  one `/reload`.
- Companion compatibility now treats the manifest value as a minimum version.
  A newer beta or stable Companion no longer produces a false update warning.
- Automatic onboarding, recovery UI, and inherited workspace/bag restoration are
  deferred while Blizzard owns player input during cinematics, movies, and
  first-character intro scenes. Replacement-bag snapshots now retain only
  top-level roots instead of child widgets. Forever's native cinematic skip
  confirmation, which can be placed outside the visible Mainhand rectangle by a
  mixed-height span, is recentered only after Blizzard shows it; Offhand does not
  intercept Escape or invoke the confirmation action.
- Forever now tracks its recovery Edit Mode layout per character instead of
  assuming every character uses a custom layout named `Offhand`. Existing users
  keep all Blizzard layouts unchanged: a healthy exact-span session adopts the
  active custom layout, ambiguous cases can designate it from the Recovery card,
  and legacy profile-scoped recovery state is validated before migration.
- Retail and Anniversary now remember each character's selected Blizzard Edit
  Mode layout instead of forcing every character onto a layout named `Offhand`
  after login. Existing characters adopt their currently active layout on the
  first upgraded session, and later manual selections replace that preference.
- Battleground objective widgets, the live PvP scoreboard and post-match
  results now use secure Mainhand anchors instead of appearing at the center of
  the complete monitor span. Offhand adopts only Blizzard's stock positions and
  leaves existing user/addon placements untouched.
- Companion guidance now distinguishes a missing or stale display-layout
  handoff from a genuine version mismatch. Matching installations no longer
  receive an alarming download prompt, layout guidance appears at most once
  per UI session after display geometry settles, and only confirmed version
  mismatches show the paired Companion download address.
- Forever now preserves supported addon-owned workspace bags through Escape and
  restores them after reload without treating Escape's native `CloseAllBags`
  call as an intentional close. The compatibility path now recognizes both
  Baganator backpack roots and EllesmereUI's `EUI_MainBagFrame`; their own bag
  APIs remain responsible for opening and closing the windows.
- Addon-owned bag snapshots now store the top edge used by Offhand's common
  panel restorer. Beta 18 bottom-edge snapshots are upgraded when the bag root
  appears, preventing map toggles, Escape recovery and reload restoration from
  shifting the bag downward by its own height.
- EllesmereUI's explicit bag-close state now cancels Offhand's open-window
  snapshot, so pressing Escape after closing its bag no longer reopens it. The
  saved workspace position remains eligible for normal reload restoration.
- Escape and Edit Mode transitions remain owned by Blizzard and EllesmereUI;
  Offhand no longer reopens hidden addon bags or ordinary panels from their
  hide/menu callbacks, preventing Game Menu state from becoming inaccessible.
- Moving an EllesmereUI or Baganator bag to Mainhand now retires its stale
  Offhand workspace anchor before map layout repair, so opening or closing the
  World Map cannot move the bag back to the secondary workspace.
- Forever now observes both the M-key World Map and L-key Quest Log entry points
  for their shared `WorldMapFrame`, keeping one saved workspace location.
- Reload recovery for ordinary Blizzard workspace panels is now
  serialized through the native UIPanel lifecycle. Multiple left-slot panels no
  longer close one another before Offhand can detach and restore them. Protected
  Edit Mode frames and automatic Professions opening remain deliberately excluded.
- Companion configuration now uses measured auto-layout columns instead of
  scaling fixed child coordinates. Native spinners, display checklists, and
  combo boxes remain separated and usable at 125%, 150%, and 200% Windows
  scaling with two or more monitors; additional display rows still scroll.
- Forever's opt-in experimental Professions movement now uses an original,
  title-only Offhand adapter around Blizzard's `PanelDragBarTemplate`. Blizzard
  retains the native drag scripts, the grip is securely hidden in combat, and
  Offhand only observes gesture completion for its existing position storage.
  The adapter fails closed if combat-safe visibility cannot be established.
- Ordinary registered Forever Blizzard panels now use that same validated,
  Offhand-owned title-grip adapter instead of enabling mouse input or installing
  drag handlers on the panel body or native title. Protected Edit Mode/HUD
  systems, transient popups, World Map, bags and chat remain on their dedicated
  paths; unavailable secure grip support fails closed.
- The optional Offhand window-chrome controls now include a separate World Map
  enlarge-button toggle, matching NoCloseX without coupling it to the general X
  button option. The native return-to-windowed control is deliberately retained.
- Forever native backpacks remain draggable from the visual title region after
  a clean load. The input surface is an independent `UIParent` sibling rather
  than Blizzard's native title, and mouse input remains disabled on the bag
  root, avoiding recurrence of the grey item-grid overlay.
- Forever's opt-in experimental Professions movement now centers the fully
  opened window on Mainhand when it has no saved Offhand position. This makes
  its drag surface reachable when Blizzard's default upper-left anchor lands in
  the non-physical area of a mixed-height span, without enabling automatic open,
  Escape ownership or reload persistence.
- Forever native backpacks no longer enter Offhand's generic whole-panel drag
  lifecycle when a generated bag temporarily reports itself as unprotected.
  Their external title grip leaves the item grid and native title untouched,
  preventing the item-grid hover shade from remaining over the backpack.
- Forever no longer reopens a saved workspace backpack when Escape is pressed
  after Restore Window or while Offhand is otherwise unspanned. Native backpack
  recovery also never calls `Show()` on a `ContainerFrame`; if Blizzard's bag
  API declines to rebuild the frame, Offhand clears the stale open request
  instead of exposing an uninitialized grey shell whose next hide can error.
- On Forever mixed-height spans, an unsaved World Map opened from the M key is
  now rescued from non-physical canvas space by the existing external toggle
  hook. The recovery does not attach scripts to the protected MapCanvas tree
  and leaves maximized maps under Blizzard ownership.
- Forever now warns once when Blizzard Party or Raid Frames are visible outside
  both physical monitor rectangles. The in-game guidance explains the safe Edit
  Mode recovery through Companion's Restore Window flow and why inaccessible
  protected HUD frames cannot be dragged or gathered while the span is active.
- Forever's load-on-demand Professions interface is now Blizzard-owned by
  default. Offhand no longer changes its panel registration, position or open
  state unless the user explicitly enables the isolated experimental movement
  override. This removes the default behavior from the repeatedly confirmed
  client-crash path.
- `/offhand diag` now reports the client's windowed resolution, render scale,
  resampling quality, and window mode as read-only diagnostics for investigating
  visual degradation after an external span.
- Companion now uses an explicit 96-DPI design baseline with linear DPI
  autoscaling, preventing fixed dashboard panels from clipping enlarged text
  on high-resolution and mixed-scale displays.
- The System Status display-plan diagnostic now has room for three wrapped
  lines, and the auto-span checkbox no longer covers the Span displays heading.
- In-engine cinematics no longer leave the 3D camera centred on the monitor
  seam. Offhand now reapplies only the configured Mainhand viewport after
  cinematic start and completion, including delayed and combat-safe recovery.
- Companion idle monitoring now queries only the allowlisted WoW executable
  names, backs off while WoW is absent, and pauses polling while its window is
  being moved or its Help dialog is open. This avoids broad process-table
  discovery while preserving the low idle CPU and safe stopped-client guard.
- Manual Restore Window now returns keyboard focus to WoW after the bordered
  Mainhand window is established, avoiding a restored client that appears
  unresponsive while the Companion remains foreground.
- Window-border failures now include the native Windows error code and explain
  the common mismatched-privilege case instead of showing only a generic error.
- Companion addon verification now reports the exact path expected by the
  running WoW client and identifies nested, version-suffixed, or sibling-client
  installs instead of repeating a generic installation instruction. It also
  rejects mismatched Companion/addon beta builds before spanning, displays the
  complete diagnostic on the status card, and records it in the activity log.
- Span now stops before resizing WoW when Companion cannot write the selected
  display topology into the running client's Offhand folder, preventing a
  desktop-sized game window with no matching addon viewport geometry.
- Forever workspace maps remain fully opaque while the player moves without
  altering Blizzard's protected map scripts or UIPanel metadata.
- Persisted load-on-demand panels such as Professions are reopened after their
  Blizzard addon registers the frame, instead of being skipped because the
  frame did not exist during Offhand's initial reload restoration pass.
- Load-on-demand panels now wait for Blizzard's native registration/opening
  sequence to settle before reload restoration. This removes a possible
  re-entry into the Forever Beta Professions loader while preserving workspace
  position, open state and the user's panel-persistence settings.
- The seam guide is now vertical for side-by-side layouts and horizontal for
  stacked layouts in both Companion-controlled and manual topology modes.
- Unsaved Blizzard panels now open on Mainhand instead of inheriting a
  UIParent anchor in the Offhand workspace. Explicit Mainhand drops persist
  across close/reopen and reload, while only explicit Offhand drops receive
  Offhand ESC and open-panel persistence behavior. Stale coordinates are
  clamped back onto the visible game monitor.
- Anniversary now preserves an already-selected Blizzard Edit Mode layout by
  comparing its active name, and loads `Offhand` through the correct layout
  index API instead of confusing the global active ID with a manager row ID.
- Auto-Setup Wizard step 2 now places the Mainhand aspect-ratio title above
  its buttons instead of drawing the label across the first button row.
- Calibration Wizard steps 2 and 3 now explain when Companion-owned monitor
  geometry disables their manual controls, and step 3 no longer overlaps the
  Offhand Monitor width label with its alignment instructions.
- The installation guide now resumes at step 4 after its requested `/reload`,
  and its visible copy uses plain punctuation instead of em dashes.
- Classic Era and Anniversary clients now accept Companion topology when their
  resolution API reports only Mainhand but the live UI canvas matches the full
  span; restored single-monitor windows still reject stale topology.
- Frames dragged into any horizontal or stacked workspace now retain their
  final hardware-drag coordinates before Blizzard can restore a native anchor.
  Forever also keeps the frame's user-placed state, preventing valid workspace
  drops from snapping back to the game-view center.
- Load-on-demand Blizzard panels are now discovered dynamically, including
  Forever panels flagged protected, gain an out-of-combat title-bar drag
  handle, and are fitted wholly inside the nearest visible monitor when their
  default anchor straddles a mixed-height display void.
- Forever now anchors Blizzard Options directly to Mainhand instead of relying
  on timing-sensitive void rescue, and keeps a tracked workspace backpack open
  while entering Options from the Game Menu.
- Offhand now leaves `ChatFrame1EditBox` anchored by Chattynator, so pressing
  Enter reveals Chattynator's text input while its window is on the workspace.
- Explicit Offhand chat placements now survive Blizzard's late cold-start
  anchor pass on Retail and Forever while still yielding during Retail Edit
  Mode, preventing the default chat window from returning to Mainhand.
- Companion-controlled layouts now show a concise game/workspace summary in
  settings, explain why manual geometry is locked, and no longer overlap that
  status with the redundant Companion download button.
- Companion retries inaccessible WoW executable paths through
  `QueryFullProcessImageName`, recognizes every supported Offhand TOC, and
  diagnoses an accidental `Offhand/Offhand` addon installation directly.
- Companion now keys saved selections to physical monitor identities instead of
  renumberable Windows `DISPLAY#` labels. Existing installations require one
  confirmation before automatic spanning resumes, preventing a stale label from
  silently swapping Mainhand and workspace.
- Restored settings panels now resynchronize the master enable checkbox and all
  displayed values from the active profile whenever shown.
- Exact portrait-plus-landscape topology is no longer mislabeled or saved as
  dual landscape. The settings panel and wizard now explain that Companion owns
  exact monitor geometry while those manual controls are disabled.
- Forever no longer replaces Blizzard's global window/bag close functions or
  mutates secure panel-manager metadata. This closes the remaining taint paths
  behind reported `CompactUnitFrame` and `TextStatusBar` secret-number errors.
- Blizzard Cooldown Viewer and other Forever Edit Mode-managed frames are now
  excluded from generic dragging, saved-position recovery and void rescue,
  preventing aura-table taint after display-orientation changes.
- Forever leaves the Game Menu and protected Edit Mode systems under Blizzard
  ownership. If the unprotected Edit Mode control window opens in mixed-height
  display void, a player-click prompt can move only that window to Mainhand.
- Forever workspace maps again remain open through Escape and reopen after
  reload without replacing protected `OnShow`/`OnHide` scripts. Map dragging is
  now provided by an independent Offhand-owned surface: no handler or addon
  bookkeeping is attached to the native map, title container, title button, or
  close button. This protects both quest-pin acquisition and the yellow `Map Pin
  Sharing` waypoint's Shift-click chat-link action while preserving map
  movement and persistence.
- Forever now honors the configured manual split and allows the calibration
  wizard to complete when Companion topology is absent. A present but
  mismatched Companion topology still fails safe to a normal full-window
  viewport, preserves workspace panel state, and offers the player-click
  Modern/Offhand Edit Mode handoff so protected HUD elements cannot remain in
  black void.
- Forever Edit Mode recovery now matches the `Offhand` layout name without case
  sensitivity and re-resolves that name before restoration when its local custom
  layout slot differs from the previously remembered ID.
- Chat-tab persistence now observes Blizzard's native drag lifecycle without
  forcing locked or docked chat frames into a movable state, avoiding the
  `ChatFrame1:StartMoving(): Frame is not movable` error on Forever.
- Retail now leaves the primary chat frame under Blizzard Edit Mode ownership
  while it is on Mainhand, preventing saved layouts from snapping the frame
  upward or restoring stale Offhand coordinates after Edit Mode closes. An
  intentional workspace placement is captured after Edit Mode exits, and the
  native channel/menu button strip is reattached through Blizzard's layout API.
- Combined and individual backpack modes now share one tracked workspace
  position, discard stale coordinates from the inactive presentation, and
  prepare the new native bag root before Blizzard opens it. This prevents bags
  from disappearing after switching modes and avoids Retail's combined-bag
  toggle assertion.
- Retail panel transitions no longer reopen the world map as an unintended
  side effect of opening another Blizzard panel.
- Blizzard Edit Mode frames, including the native Damage Meter, are now
  excluded from generic centering and dragging on every supported client. This
  preserves Blizzard's secure initialization while retaining the explicit
  player-click recovery prompt for an Edit Mode control window in display void.

## [2.1.2] - 2026-09-22
### Added
- Added an opt-in **Hide close buttons on Offhand windows** setting. Supported
  Blizzard, Baganator and EllesmereUI close buttons become transparent and
  non-interactive only while their visible parent window is in the Offhand
  workspace, and are restored on Mainhand or when the option is disabled. The
  controller uses polling rather than attaching scripts to protected Blizzard
  controls.
- Added durable Forever onboarding state and Companion recovery so acknowledged welcome/setup state survives reloads and cold launches.
- Expanded the in-game FAQ, first-run guide, website, and distribution documentation with the complete Companion, Wizard, Edit Mode, and cold-launch setup flow.
- Added Companion control tooltips, an in-app setup/help guide, a security behavior disclosure, release SHA-256 verification instructions, and GitHub build-provenance attestations.
- Added exact Companion-to-addon game/workspace rectangles, an explicit Mainhand selector, stable Windows display identities, and an opt-in one-screen 32:9/32:10 split.
- Added automated coverage for reordered, missing, mixed-resolution, negative-coordinate, stacked, ultrawide-split, and stale-topology display states.

### Changed
- Companion automatic spanning is now disabled by default on fresh installs while preserving existing saved choices.
- Replaced automatic startup update traffic with an explicit **Check for Updates** action.
- Replaced the oversized embedded Companion artwork with the supplied 64×64 asset, reducing the executable from roughly 2 MB to roughly 250 KB.
- Companion release archives now include their exact C# source, manifest, build script, artwork, and security documentation.
- Normal spanning now requires exactly two selected displays; one display is accepted only with explicit super-ultrawide split mode. More than two are rejected until multi-workspace semantics are designed.
- Workspace placement, panel clamping, maps, bags, chat, popup rescue, and seam guides now use a full rectangle instead of a left/right deck-width assumption.
- Fresh addon profiles remain inert until the setup wizard enables Offhand.

### Fixed
- Disabled and temporary single-screen profiles no longer change tooltip scale,
  override another addon's tooltip parent-scale choice, or rewrite Blizzard bag
  anchors during logout. This protection applies across Retail and Classic clients.
- Fixed the Welcome to Offhand popup returning after it was acknowledged or after the setup wizard was completed.
- Fixed Forever workspace panels and Blizzard Edit Mode controls drifting or becoming inaccessible after window spanning and full client restarts.
- Fixed mixed-resolution and stacked layouts being treated as equal-height side-by-side screens, which caused overlap, squashed game views, and black bars.
- Fixed disconnected displays silently collapsing a saved dual-monitor span onto one screen and shrinking the UI to an unreadable size.
- Fixed a disconnected workspace leaving a previously spanned WoW window partially outside the surviving display; Companion now restores a bordered window that fills the surviving Mainhand work area.
- Fixed **Restore Window** returning WoW to a stale position on the workspace display; manual recovery now fills the selected connected Mainhand.
- Fixed display selectors remaining stale when a monitor is connected or disconnected after Companion starts; the controls now refresh without discarding saved device identities.
- Fixed vertical camera movement eventually stopping while right-button mouse-look remained held on mixed-height shaped spans. Offhand now manages raw mouse input only while spanned and restores the player's previous setting afterward.
- Fixed the missing-workspace Edit Mode prompt appearing during the brief normal-launch interval before a manual Companion span; recovery now requires a sustained topology mismatch and cancels stale prompts when the saved topology arrives.
- Fixed Forever retaining its spanned protected-HUD Edit Mode layout after a display disconnect. Because Forever only accepts this protected layout change from a hardware event, Offhand now presents player-click **Use Modern** and **Restore Offhand** recovery prompts without overriding a manual choice.
- Fixed a consumed Forever recovery bridge overwriting newer SavedVariables again on `/reload`.
- Fixed Forever reverting newly changed options and profiles during `/reload`. A bounded, checksummed session snapshot now restores complete Offhand account and character state only when the standard SavedVariables revision is stale; normal loading automatically remains authoritative after a client-side fix.
- Fixed map, character, bag, and chat windows remaining unreachable on a temporary single-screen setup while preserving their saved Offhand positions for reconnection.
- Fixed 32:9 Mainhand displays being constrained by the legacy 16:9/21:9 resolution heuristic.

## [2.0.0] - 2026-09-20
### Added
- **Multi-Monitor Support:** Added full support for complex 3 and 4 monitor setups, including a dedicated monitor selection interface in the Companion App to choose exactly which screens to span.
- **Vertical Stack Support:** Added full support for vertically stacked monitor configurations (Top/Bottom) to both the Addon and Companion App.
- **Auto-Updates:** Added an automatic update checker to the Companion App to notify you when new releases drop on GitHub.
- **Enhanced Heuristics:** The 1-Click Auto-Setup Wizard now automatically detects irregular ultra-wide spanned resolutions and suggests the correct monitor aspect ratio.

### Fixed
- **World Map Dimming:** Fixed a major issue where the World Map would forcefully fade, dim, or close itself while your character was moving during combat.
- **Process Detection:** Expanded Companion App executable detection to reliably hook into any WoW client regardless of region, executable name, or PTR status.

## [1.0.1] - 2026-09-19
### Fixed
- Fixed a critical issue where the WoW client could permanently save the squished 3D viewport dimensions to its internal layout cache if the addon was disabled or uninstalled. Offhand now gracefully restores the WorldFrame back to full screen milliseconds before the game shuts down or reloads.

## [1.0.0] - 2026-09-18
### Added
- Initial public release of Offhand - Dual-Monitor Workstation!
- Intelligent 3D viewport rendering to restrict the game world to your primary monitor.
- Companion App for Windows to achieve flawless, borderless window spanning.
- 1-Click Auto-Configuration Wizard for instant calibration.
- Full support for Retail, Classic Era, Progression Classic, and WoW Forever.
