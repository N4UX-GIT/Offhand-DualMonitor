<!-- offhand-companion-version: 2.1.9-beta.5 -->

# Offhand 2.1.5 Beta 45 and Windows Companion 2.1.9 Beta 5

Find the addon window that opens over your seam, center it on Mainhand, or save a custom place on Offhand. Beta 45 also adds new ways to plan panels before opening them and improves maps, detached chat and bags. Open `/offhand whatsnew` to browse eight in-game pages grouped under **Features & improvements** and **Bug fixes**. The guide uses your Settings border and waits for a login recovery prompt to finish before appearing automatically.

## Find Addon Windows on Forever

Suppose an addon's options window opens over the seam. You can see whether Offhand recognizes it, then choose where it opens next time.

1. Open **Addon Tools > Find Addon Windows** in Offhand Settings and select **Review windows**.
2. Open the addon's options window normally and leave it visible for a few seconds. In the finder, search for the addon's folder name. The top **Previous** and **Next** buttons browse addons. The lower pair browse windows belonging to the selected addon. DaylightUI lists eleven known windows, including Bags and Auction House, even before you open them.
3. To move eligible default windows from the middle of the span to your game screen, select **Center default windows on Mainhand**. You can exclude individual windows in the active profile. **Review windows** leaves their positions alone.
4. To save a specific workspace position, choose **Addon Tools > Remember a Window**. Open the window, drag it to the spot you want on Offhand, click **+ Add** on its border, then **Done**. Close and reopen the addon window to check the placement.

Offhand leaves protected windows and windows controlled by a dedicated mover to their respective controls.

## New panel tools

- **Place a closed panel** in **Panel layout > Where panels open**. Drag its preview and choose **Apply position**. The **Offhand map, Mainhand character** starter preset saves that combination for the eligible panels. Outside combat, use the **Cycle Offhand panel presets** binding, `/offhand preset next`, or `/offhand preset load <exact name>`. `/offhand preset` shows the current preset.
- For a small display, open **Panel layout > In-game window scale > Show advanced options**, select its workspace, try **Preview 150%**, then **Apply size**. Use **Preview previous size** and apply it to return. **Recover Missing UI** lists which elements it can return to Mainhand and rechecks them when you confirm.

## Improved maps and navigation

- On Forever, drag the windowed World Map by its title to use the destination display's scale. With OpenMap, choose **Auto-Fit** to keep all four edges inside the display on later drags, reopens and spans after login. A reopened map that already fits keeps its placement. Use a fixed percentage for a particular size, **Move OpenMap to Offhand** to send it to a workspace, or **Recover OpenMap title** to bring its title back to Mainhand.
- Mapster keeps its own map mover and scale. OneForAll's move and resize settings work independently, and you can finish dragging its map before Offhand handles Escape. To keep Leatrix Maps in charge, use its mover and scale controls. On Forever build 71139 with Leatrix Maps 1.60.38, enable **Use Offhand map controls** under **Offhand Monitor > World Map Scaling & Navigation**. Open `/ltm`, turn off **Unlock map frame** and **Scale the map**, then type `/reload`. Use **Move world map to Mainhand** or **Move world map to Offhand**. The small Zone Map keeps its separate Leatrix controls.
- The small Blizzard Zone Map has its own destination. Open it with the usual binding (Shift-M by default), then choose **Offhand Monitor > World Map Scaling & Navigation > Zone Map location**. Choose Mainhand or a workspace. **Let WoW place it** restores the former Blizzard position.

## Improved addon coverage on Forever

- Supported windows, prompts, buttons and alerts from Beastfinder, EasyFishing, ForeverLedger, Gathercraft, MobInfo2, Questie/QuestieTrace and RareScanner can appear on Mainhand. Their custom anchors still take priority. Thanks to Kintrok for these integrations and the additional Blizzard popup handling.
- Questie sizes its tracker and places quest-item tooltips relative to Mainhand. RareScanner's **Reset position** remembers its Mainhand spot. More Blizzard dialogs, including Add Friend, can follow Mainhand. Protected windows such as Quick Keybind keep their Blizzard placement on Forever build 71139.

## Improved setup for uneven displays

- Opening the calibration wizard keeps the saved seam. **Check display clarity** in the first-span guide puts a pattern on your game display, offers standard Windowed mode, and explains which screenshots help diagnose a blurry picture.
- For a remembered side-by-side arrangement, use **Display & HUD > Remembered Window** to mark the workspace's visible top and bottom. Quest tooltips and workspace panels stay on the shorter display.
- If you place WoW manually, keep Companion monitoring with auto-span off. Let it measure a change, type `/reload`, then open the wizard or `/offhand diag` to see which edge is clipped and by how many physical pixels. Both flag Second Monitor Panels (SegundaPantalla) when its viewport setting could move the camera after calibration.

## Bug fixes on Forever

- Detached chat windows keep their Mainhand or Offhand positions after restarting WoW. Two floating Prat tabs with a large saved profile stayed in place whether WoW was spanned at character selection or after entering the world. Docking or closing a tab still releases its placement.
- Restore respects Blizzard's equipped-bag bar after Edit Mode and custom bag positions from Move My Bags. If WoW restricts a bag visibility read during reload or exit, Offhand can finish saving the other open panels. Separate Blizzard bags can stay open while Escape closes Trainer or Inspect. Bag tracking resumes when control returns after travel or crowd control.
- Questie's tracker holds its position when other panels open and close. Dialogue UI's reward tooltip includes a raised 3D preview when fitting to Mainhand. Curator keeps both anchors that size a panel, and Offhand can bring a clipped Angler's Journal book onto a screen that fits its original size.
- DaylightUI keeps a breath timer that you placed fully on Mainhand when it saves the spanned layout. Thanks to Kintrok for reproducing this and contributing the fix. On a controller, leaving a workspace panel open preserves an action already bound to Back.

## Windows Companion Beta 5

**New features.** Under **Configuration > Test WoW Span**, check which screen will hold the game and select **Start test**. **Keep span** saves it. **Undo**, Escape in the trial dialog, or the 20-second timeout returns to your previous window. Type `/reload` after keeping a new layout. If you place WoW manually, background monitoring can now measure which edges clip the intended displays.

**Improvements.** The span review shows the planned pixel area compared with Mainhand. When WoW is measurable, the activity log also gives the pixel change from the current client. Check **Advanced > Display Diagnostics** for gaps or offsets that add unused pixels. If a Forever window shrinks after a manual span, **Copy Display Diagnostics** distinguishes an observed resize from a Restore performed by Companion.

**Bug fixes.** Windows duplicate displays, such as a monitor mirrored to an HDMI receiver, are selected as one desktop. Reselect the affected desktop and Mainhand if Windows changes its group. The dashboard's **X** hides it in the notification area. **Exit Companion** stops monitoring, releases the tray menu and avoids a shutdown error from pending updates. Reopen **Help > What's new** for the Windows guide.

## macOS and Linux test builds

Companion test builds for **macOS and Linux** are available in the project Discord. Join the Offhand channels for the builds and feedback. [Offhand Discord](https://discord.gg/J2P3SM6pAY)

## Install or update

Close WoW and exit Companion. For the addon, extract the single `Offhand` folder into your WoW client’s `Interface/AddOns`. On a manual upgrade, back up your existing `Offhand/Core/CompanionTopology.lua` and `Offhand/Core/ForeverState.lua` if Companion generated them, then restore those two files after extraction. Keep this release’s `Core/CompanionWindowCoverage.lua`. If you still have the separate `Offhand_Placement` folder from the original Beta 44, remove that obsolete folder while WoW is closed.

Extract the portable Companion ZIP outside the WoW installation, then open **Offhand.exe** and select the same client. The addon Settings header reads **Beta 45** and the Windows Companion version reads **2.1.9-beta.5**. Microsoft Store updates follow their own schedule. [Official releases and checksums](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases) · [Microsoft Store](https://apps.microsoft.com/detail/9PL4PW84Q90W)

## Reports still open

The affected setups still need confirmation for an RTX 5070 dual-4K freeze, a laptop disconnect, a spontaneous span shrink and physical HDMI receiver reattachment. The reports of missing incoming chat messages and a Hunter's blank EllesmereUI target also remain open. For a repeat Windows issue, include display sizes/scaling, the time of the failure and **Copy Display Diagnostics**. For an addon issue, include its version, the affected window and the action that triggered it. [Report an issue](https://github.com/N4UX-GIT/Offhand-DualMonitor/issues)
