# Offhand 2.1.5 Beta 49

## Forever Dungeon Routes, DaylightUI and OpenMap

- **Forever Dungeon Routes** (thanks to **Kintrok**): new built-in bridge keeps the route window, small map, tracker, dialog and weekly display off the seam. Inside a supported dungeon, the route window temporarily replaces an open world map on Offhand with the same rectangle, layering, Escape protection and world map toggle (`/offhand dungeonmap on|off`), then hands back the world map when you leave.
- **DaylightUI 2.8.1 and OpenMap v0.8.17** (thanks to **Kintrok**): DaylightUI's inspect stats panel (`sideW`) now counts toward its side-by-side width so neighboring windows do not overlap it. OpenMap v0.8.17 is supported, and Offhand preserves your saved Offhand map position, scale and confirmed size after unspanned resets and future OpenMap updates.

## EllesmereUI HUD setup, alerts and cast bars

- **Copy Offhand to EllesmereUI** now moves untouched Edit Mode defaults (including Cooldown Manager bars, Cast Bar, Party/Raid Frames, Stance/Pet Bars, and Boss Frames) plus Battle.net Toasts and Forever's World Refresh Timer onto Mainhand. Visual borders and title bars (such as Forever Square Minimap headers and the World Refresh Timer minimize button) stay inside Mainhand, and the HUD Preview window now uses your active Offhand window theme.
- **EllesmereUI 10.0.8, Edit Mode Cast Bar, and alerts**: EllesmereUI 10.0.8 unit frames and borders now reload cleanly across span pixel-scale shifts (`PP.mult`) to prevent blank or disappearing target frames. Standard Blizzard Edit Mode layouts and **Repair HUD** now place the player Cast Bar on Mainhand, and system status messages (such as "Screenshot Captured" or "Music on/off") along with profession/gather progress bars stay centered inside Mainhand.

## Forever Gamepad panels and span fallback

- In Forever's **Gamepad UI**, **Group Finder** (`LFGParentFrame`) and additional standard panels (**Bank**, **Guild Bank**, **Class Trainer**, **Pet Stable**, **Inspect**, **Trade**, **Dressing Room**, **Item Text**, **Quest Log**, **Guild**, **Crafting**, and **Achievements**) now open centered on Mainhand with an independent drag handle instead of stuck in the top-left corner of Offhand.
- If a saved manual window size does not match your current WoW window, Offhand falls back cleanly to an active Companion layout and notifies you in chat (`/offhand wizard`).

## Installing the beta

Use the Offhand addon ZIP for CurseForge or a manual addon update. The complete Windows ZIP also includes the published portable Companion **2.1.9 Beta 6**. If you already use that version, only the addon needs updating. Type `/offhand whatsnew` to reopen the in-game guide.
