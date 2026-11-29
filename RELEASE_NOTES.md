<!-- offhand-companion-version: 2.1.9-beta.5 -->

# Offhand 2.1.5 Beta 45

## Arrange panels on Mainhand and Offhand

Open `/offhand` and choose **Panel layout → Where panels open**. Use **Place a closed panel** to drag a preview and save its next opening position. The map and character starter offers the placements available in your current setup and saves them as a separate preset. Use `/offhand preset` to see the active name, `/offhand preset next` to cycle, or `/offhand preset load <exact name>` to return to one by name.

Under **Offhand Monitor → World Map Scaling & Navigation**, choose a **Zone Map location** to keep the local map visible while browsing the World Map. Under **Panel layout → In-game window scale → Show advanced options**, choose **Preview 150%** and **Apply size** to enlarge supported panels on one workspace. **Preview previous size** lets you return to the earlier setting. **Recover Missing UI** now lists the windows and HUD elements it can return to Mainhand before you confirm.

In Windows Companion, choose **Configuration → Test WoW Span**, check the selected displays and choose **Start test**. **Keep span** saves the layout for the addon. **Undo**, Escape or the 20-second timeout returns WoW to its previous window.

## Check which edge is off-screen

Windows Companion 2.1.9-beta.5 can measure a manually positioned WoW window. If part of Mainhand or the workspace falls outside your displays, the calibration wizard and `/offhand diag` identify the edge and the number of physical pixels clipped. Before you calibrate, Offhand can report the edges of the whole WoW window.

1. Leave Windows Companion running with background monitoring on and select your local WoW client. For manual placement, leave auto-span off.
2. Place the game window, give Companion a couple of seconds to measure it, then type `/reload`.
3. Open `/offhand wizard` or `/offhand diag`. After moving or resizing the game window, repeat the measurement and reload to see its new position.

## Keep tooltips on a shorter workspace display

For a remembered side-by-side window, open **Display & HUD > Remembered Window > Measure Offhand height**. Click just inside the visible game area on Offhand, first at the top and then at the bottom. Offhand uses those edges when positioning supported tooltips and panels. **Use full window height** resets the measurement.

## Second Monitor Panels

When Second Monitor Panels (`SegundaPantalla`) is loaded, Offhand warns in the wizard and `/offhand diag` that it can move the game view after Offhand centers it. Disable Second Monitor Panels and reload if you want Offhand to control the viewport.

## Manual addon installation

Close WoW and extract the single `Offhand` folder into your client's `Interface/AddOns/` folder. If Companion supplied your existing layout, keep a copy of its generated `Offhand/Core/CompanionTopology.lua` and `Offhand/Core/ForeverState.lua` and restore those two files after extraction. Keep the new `Core/CompanionWindowCoverage.lua` from this beta. If you installed the original Beta 44 manually, remove its separate `Offhand_Placement` folder while WoW is closed.
