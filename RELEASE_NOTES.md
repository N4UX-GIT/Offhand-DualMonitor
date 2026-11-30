<!-- offhand-companion-version: 2.1.9-beta.5 -->

# Offhand 2.1.5 Beta 45

## Install the paired Windows test build

Extract the complete ZIP to a folder outside WoW. Close the game and the running Companion. Copy the single `Offhand` folder into the target client's `Interface/AddOns` directory, following the existing-layout instructions below. Run the extracted `Offhand.exe` and select that same client. The addon Settings header should show **Beta 45** and the portable Companion should show **2.1.9-beta.5**.

## Mirrored displays, detached chat and quest rewards

- When Windows duplicates a desktop to an HDMI receiver or another screen, select that desktop once in Companion. If the mirror changes, reselect the affected display, choose Mainhand, then click **Span WoW Now** and confirm. For a custom layout, reselect the affected areas in **Advanced → Workspace layout** and save before spanning.
- Companion stops its dashboard polling timer when the window is disposed. This prevents a late activity-log update from showing a .NET error during shutdown. Closing the window to the system tray still keeps monitoring active.
- On Forever, a detached secondary chat window can keep its saved Offhand position when the game starts on a single display and spans later. Dragging the tab back to Mainhand or docking it still updates your layout.
- When you hover a quest reward in Dialogue UI, Offhand fits the tooltip and its visible item model together on Mainhand when space allows. Shift comparison keeps the vendor’s scale. If the contents exceed the display, the top-left stays visible.

## First span and display clarity

Use **Check display clarity** during setup to inspect the square and fine lines on your physical Mainhand display. If the pattern looks stretched or blurry, try **Set to Windowed** and repeat the check. **Still blurry?** opens the screenshot comparison checklist. For a useful report, include the WoW client and build, window mode, monitor sizes, and what changed between a single window and the span.

## Forever addon windows

Open **Addon Tools** beside Settings search. **Find Addon Windows** discovers eligible windows and lets you review which ones should open on Mainhand. Use **Remember a Window** to save a custom workspace position. Check your own anchors after switching between a span and a single display. Built-in bridges cover Beastfinder, EasyFishing, ForeverLedger, Gathercraft, MobInfo2, Questie and RareScanner.

**Browse installed addons** now hides Offhand itself and lists 11 known DaylightUI windows even with scanning off. Choose `DaylightUI` for the eight base windows, `DaylightUI_Bags` for Bag and Bank, or `DaylightUI_AuctionHouse` for the auction window.

### Forever checks to repeat on this package

With DaylightUI's layout active, save the breath bar on Mainhand in DaylightUI unlock mode. Reload, go underwater and check that the bar appears at the saved spot. The bridge now preserves a saved timer that fits on Mainhand when DaylightUI writes its layout.

With the separate Blizzard backpack open, use Escape after a trainer interaction and after Inspect. Check that Escape closes the interaction and the backpack keeps its position. For the restart check, leave the map, backpack and Character open and Collections closed. Quit WoW fully. On separate launches, span once after world entry and once at character selection. Check that the same three panels return to their saved positions and Collections stays closed.

## Conquest of Azeroth on Windows

Select the Ascension client in Companion before spanning. On CoA 3.3.5a build 12340, reload after Span and Restore. With DragonUI 3.0 installed, try generating a Mainhand HUD preset, moving the World Map, and returning to your single-display layout. Please identify your CoA build and DragonUI version when reporting an issue.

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
