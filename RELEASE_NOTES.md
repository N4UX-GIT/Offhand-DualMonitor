# Offhand 2.1.5 Beta 54

## Keep your HUD on the game screen

This update focuses on **WoW Forever**. When you span WoW, your action bars, player frame, chat and spell alerts should look more like they do on one screen. Offhand also handles switching HUD addons and returning to a single window more reliably.

**If your HUD looks larger or smaller after updating**, open `/offhand` and go to **Display setup > Game alignment & UI scale**. On keyboard and mouse, Offhand now starts with WoW’s UI scale. Older profiles recorded 70% even when you never touched the slider. Select **70%** again to keep that size, or **WoW** to follow the game’s scale. Other saved percentages stay in place.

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

## Pop-ups, maps and windows

- **Group and loot prompts** can stay on Mainhand during combat, including requests to join, role selection, bind-on-pickup and roll confirmations. Enable **Keep supported pop-ups and dialogs on Mainhand** under **Game HUD > Pop-ups & alerts**. WoW may block a move until combat ends. Please report any prompt that still appears out of reach, along with your screen arrangement and the prompt text.
- **Maps and text** are easier to read after resizing. Offhand corrects oversized dialog text and overlapping World Map labels. OpenMap returns to your chosen workspace after reload, including with the quest log collapsed.
- **Bags and chat** return more reliably to their chosen screens. Baganator can reopen on Offhand without straddling both displays. Detached Chattynator windows fit better after restoring WoW to one screen.
- **Group Finder and Collections** stay closed after a reload when you close them by keyboard. Reopening them keeps their saved positions. Number pad shortcuts now respect the map and bag keep-open options.
- **Character** can suggest a smaller scale in chat when the window and side tabs will not fit. Set **Map & windows > Character window scale**, then drag it back.
- **Decursive** users could see a Lua error when hovering over the corner of the debuff frame. Offhand now avoids the tooltip operation that caused it.
- **Repair HUD** skips unnecessary warnings for empty boss frames and raid warnings that are fully visible across two screens.

## Known resize pause

On one Windows system using DirectX 12, resizing WoW after opening Collections could pause the game for about four seconds, even with Offhand disabled. If this happens, close Collections with **X** and run `/reload` before resizing. If you have already used **Restore Window**, try `/reload` before maximizing.

Reopen the in-game guide with `/offhand whatsnew`. [Windows Companion 2.1.9 Beta 9](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.9) is unchanged.

Choose the addon ZIP to update Offhand or the Complete ZIP to include the portable Windows Companion.
