# Offhand 2.1.5 Beta 55

## Check your HUD size before moving frames

**Coming straight from Beta 53 on WoW Forever?** Your saved percentage carries over, including the old 70% default. You can keep your profiles and calibration.

**Tried Beta 54, even briefly?** It could switch an existing 70% HUD to WoW’s scale. That can resize your bars and shift frames. Beta 54 saved the same setting for people who chose automatic sizing, so Offhand asks before changing it. You may see **Check your HUD size** on Mainhand once you span WoW with a keyboard and mouse, even if you switched back to Beta 53.

1. Return to your usual display arrangement. Choose **Preview 70%**. The preview returns to automatic sizing after 15 seconds unless you save.
2. If your HUD looks right again, choose **Save 70%**. If you prefer the size you had before the preview, choose **Keep automatic**. **Later** postpones the choice until a future login or reload.
3. Choose once per Offhand profile. Every character using it shares the choice. To change it later, open `/offhand` → **Display setup** and choose **70%**, another percentage, or **WoW**.

If you already changed your layout, restoring the scale cannot undo those edits. Check the selected Edit Mode layout and your HUD addon’s profile before moving anything else. New keyboard and mouse profiles follow WoW’s scale by default.

**Changed which monitors you use?** Click **Span WoW Now** in Companion, then run `/reload` in WoW to load the new arrangement. Until then, your HUD may look too large or cross the seam. Wait for the reload before moving frames or adjusting the scale.

If you switch to a narrower portrait workspace and back with Baganator open, the backpack can return farther from the edge. After reloading on your usual monitors, move the backpack back to your preferred spot. You can keep your profile and calibration.

Beta 55 also improves placement of the XP bar, action bars, micro menu, bags, swing timer and resources when changing display layouts. It addresses competing adjustments to EllesmereUI raid frames and helps oversized Chattynator windows fit their screen.

Guild & Communities messages and action bar labels in DefaultUI++, EllesmereUI and ElvUI keep their usual sizes when you restore or span WoW. ElvUI quest tracker rows also keep their spacing when you return to one screen.

If the quest list **inside Map & Quest Log** looks too large, reduce the map scale in **Map & windows**. That setting changes the entire map window. Your separate objective tracker keeps its own size.

**Damage numbers still too large?** In `/offhand` → **Game HUD** → **World text & speech bubbles**, enable **Compensate combat, healing & XP text**. Click **Preview** beside **World text fine tuning** to compare sample hits, healing and XP as you adjust the slider. The samples show approximate sizes. The slider now goes from 25% to 150% in 1% steps. It keeps your saved value, defaults to 100% and leaves HUD size alone.

If the numbers look twice as large as usual on two equal-height displays, try 50%. Reduce it further for smaller numbers. If you switch to a taller portrait workspace, try 100% first so you can judge the automatic correction.

The themed recovery prompt appears before What's New when available. The guide includes the changes from the archived Beta 54 release alongside the new fixes.

## When Offhand offers a layout

- **Restore and refresh** backs up your saved layout and fits the frames that Blizzard now controls to Mainhand. Use this after changing HUD addons if those frames are on the wrong screen.
- **Restore Saved Layout** uses the saved positions unchanged.
- **Use Modern** lets you switch to Blizzard’s preset if the addon behind your layout is disabled. Your saved copy remains available.

The choices depend on your current layout. Confirm the one you want and reload if prompted before moving frames.

## Your HUD addon

- **Blizzard Modern** keeps the player frame and primary chat on Mainhand when you disable DefaultUI++ and the refresh prompt is still open. Spell effects, personal resources, cooldowns and Edit Mode controls also follow the game screen more closely.
- **DefaultUI++** now supports 0.8.7. The nine presets adapt better when you change display sides, scale or screen shape. This includes fixes for overlapping bars, the Dispel frame, chat jumping after Edit Mode and an empty small map after resizing. Offhand also avoids repeated layout work that could slow a display change.
- **DaylightUI** fits the shared DPS/Tank layout and the separate Healer layout. **Apply and reload** creates or reuses a Mainhand copy and leaves your original profile available.
- **EllesmereUI** keeps more of the selected preset, including linked bars, unit frames and Unlock Mode controls, when fitting your HUD. This covers Forever Classic, Classic Center, Healer Hub, Low Profile and Wide Angle.
- The first **EllesmereUI damage meter** stays on Mainhand when the addon reapplies its default position after a portrait reload. Custom positions are preserved.
- Fixed a flash near the middle of Mainhand when hovering over a player with **EllesmereUI fixed tooltips** enabled outside combat.

## Pop-ups, maps and windows

- Offhand no longer reopens an empty **battleground scoreboard** when you change zones or reload. Your saved window position is preserved.
- **Battleground invites and leave confirmations** move to Mainhand as they open when WoW allows it. Leave Blizzard’s **Map & Quest Log** open on your current zone in the workspace and it follows you into the battleground and back. If you browse to a different map, it stays selected.
- **Group and loot prompts** can stay on Mainhand during combat, including requests to join, role selection, bind-on-pickup and roll confirmations. Enable **Keep supported pop-ups and dialogs on Mainhand** under **Game HUD > Pop-ups & alerts**. WoW may block a move until combat ends. Please report any prompt that still appears out of reach, along with your screen arrangement and the prompt text.
- **Maps and text** are easier to read after resizing. Offhand corrects oversized dialog text and overlapping World Map labels. OpenMap returns to your chosen workspace after reload, including with the quest log collapsed.
- **OpenMap** handles a conflicting EllesmereUI Shifter pin more reliably when you resize from a bottom corner. Switching to a narrower monitor can still shift the map to make it fit. The **DefaultUI++ small map** returns to its default position when you restore a single window unless you pinned it yourself.
- **Bags and chat** return more reliably to their chosen screens. Baganator can reopen on Offhand without straddling both displays. Detached Chattynator windows fit better after restoring WoW to one screen.
- **Group Finder and Collections** stay closed after a reload when you close them by keyboard. Reopening them keeps their saved positions. Number pad shortcuts now respect the map and bag keep-open options.
- **Character** can suggest a smaller scale in chat when the window and side tabs will not fit. Set **Map & windows > Character window scale**, then drag it back.
- **Decursive** users could see a Lua error when hovering over the corner of the debuff frame. Offhand now avoids the tooltip operation that caused it.
- **Repair HUD** skips unnecessary warnings for empty boss frames and raid warnings that are fully visible across two screens.

## Known resize pause

On one Windows system using DirectX 12, resizing WoW after opening Collections could pause the game for about four seconds, even with Offhand disabled. If this happens, close Collections with **X** and run `/reload` before resizing. If you have already used **Restore Window**, try `/reload` before maximizing.

Reopen the in-game guide with `/offhand whatsnew`. [Windows Companion 2.1.9 Beta 9](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.9) is unchanged.

Choose the addon ZIP to update Offhand or the Complete ZIP to include the portable Windows Companion.
