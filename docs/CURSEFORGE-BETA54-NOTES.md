# Offhand 2.1.5 Beta 54

## Mainhand HUD on Forever

When switching from DefaultUI++ to Blizzard's Modern preset, the player frame and chat now return to Mainhand while the layout refresh prompt is open. Leave automatic redirection enabled for this behavior. The update also improves placement of personal resources, cooldowns, spell alerts and the small map.

Start with your preferred layout on one screen. After spanning, select the matching Mainhand copy and reload if prompted. To check your positions, open Blizzard Edit Mode or your HUD addon's own editor. You can keep separate layouts for single and spanned play.

## Maps and windows on Forever

- With automatic redirection enabled, Offhand moves group invites, requests to join, role selection and loot confirmations to Mainhand during combat when WoW allows it. Restricted prompts may have to wait until combat ends.
- OpenMap remembers its workspace after a reload, including when you collapse the quest log.
- Switching from Blizzard bags to Baganator keeps an open backpack on Offhand.
- Closing Group Finder or Collections with its keyboard shortcut keeps it closed after a reload. Its saved workspace position is still available when you reopen it.
- If the Character window and side tabs are too wide, look in chat for a suggested scale. Adjust it under **Map & windows** and drag the window back.
- Empty boss containers no longer trigger an unreachable-frame warning.

## Known resize pause on Forever

On one Windows system using DirectX 12, resizing after opening Collections could pause WoW for about four seconds. This also happened with Offhand disabled. If you see this, use the **X** to close Collections, then run `/reload` before resizing. If you already used **Restore Window**, try `/reload` before maximizing.

[Windows Companion 2.1.9 Beta 9](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.9) is unchanged.

CurseForge installs the addon. Download Companion separately if you need it.
