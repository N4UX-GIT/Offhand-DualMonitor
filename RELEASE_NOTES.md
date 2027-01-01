# Offhand 2.1.5 Beta 56

## Set up your screens

Open `/offhand guide` in WoW. Check your backup, then choose how to place the window. For the Windows app, choose **Use Companion**. Check the game and workspace screens before you span. Return to WoW, click **Reload UI** and check Mainhand. On a fresh Forever setup, choose **Confirm & open map** to try your workspace first or **Confirm & set up HUD** to continue. If those choices are absent, use **Confirm and use this layout**. Follow the HUD prompts. **Restore Window** in Companion returns WoW to one screen.

The guide separates the current step from the window description. The guide stays on Mainhand while you span. Short illustrations repeat automatically. **Reduce Motion** is in **Appearance**. The website example lets you swap sides and walk through setup without changing your desktop.

## Recover missing windows

Preview the missing windows before moving them. **Recover Missing UI** looks for space beside recovered panels so that two windows of the same size can both stay visible. Crowded screens and oversized windows can still overlap. Cancel leaves the layout alone.

## More fixes on Forever

- Keep panel placements across reloads when switching workspace profiles.
- Review the EllesmereUI layout before importing it and restore the previous layout if needed. Back up third-party profiles separately.
- Titan Panel auto-hide rows follow Mainhand. Disable Titan Panel Offhand and reload to use the built-in support.
- The Attune tracker returns to Mainhand when it is completely offscreen.
- DefaultUI++ keeps manually positioned bars in place and centers its stock bar on Mainhand.
- Forever Dungeon Routes keeps the boss explanation on Mainhand.

## Upgrading from Beta 53 or 54

**Coming straight from Beta 53 on WoW Forever?** Your saved percentage carries over, including the old 70% default. You can keep your profiles and calibration.

**Tried Beta 54, even briefly?** It could switch an existing 70% HUD to WoW’s scale. That can resize your bars and shift frames. Beta 54 saved the same setting for people who chose automatic sizing, so Offhand asks before changing it. You may see **Check your HUD size** on Mainhand once you span WoW with a keyboard and mouse, even if you switched back to Beta 53.

1. Return to your usual display arrangement. Choose **Preview 70%**. The preview returns to automatic sizing after 15 seconds unless you save.
2. If your HUD looks right again, choose **Save 70%**. If you prefer the size you had before the preview, choose **Keep automatic**. **Later** postpones the choice until a future login or reload.
3. Choose once per Offhand profile. Every character using it shares the choice. To change it later, open `/offhand` → **Display setup** and choose **70%**, another percentage, or **WoW**.

If you already changed your layout, restoring the scale cannot undo those edits. Check the selected Edit Mode layout and your HUD addon’s profile before moving anything else. New keyboard and mouse profiles follow WoW’s scale by default.

**Changed which monitors you use?** Click **Span WoW Now** in Companion, then run `/reload` in WoW to load the new arrangement. Until then, your HUD may look too large or cross the seam. Wait for the reload before moving frames or adjusting the scale.

## Known resize pause

On one Windows system using DirectX 12, resizing WoW after opening Collections could pause the game for about four seconds, even with Offhand disabled. If this happens, close Collections with **X** and run `/reload` before resizing. If you have already used **Restore Window**, try `/reload` before maximizing.
