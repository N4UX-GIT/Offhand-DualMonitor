<!-- offhand-companion-version: 2.1.9-beta.5 -->

# Offhand 2.1.5 Beta 45 and Windows Companion 2.1.9 Beta 5

Beta 45 gives the World Map and Zone Map their own display choices. It also restores detached chat windows more reliably after a restart. Windows Companion Beta 5 lets you try a span for 20 seconds and return to your previous window.

## Maps and panel placement

- On Forever, drag the windowed World Map to another display to use that display’s scale. With OpenMap, **Auto-Fit** keeps the map inside its destination and remembers your choice for later drags, reopens and spans after login. Mapster and Leatrix Maps keep their own movement and scaling controls. Offhand respects OneForAll’s separate move and resize settings.
- Move Blizzard’s small **Zone Map** to Mainhand or a workspace. **Let WoW place it** returns the map to Blizzard’s saved position.
- Under **Panel layout**, preview where a closed panel will open. Save the World Map and Character arrangement as a named preset, then switch with a key binding or `/offhand preset`. You can also preview 150% window size on a workspace or use **Recover Missing UI** to see which elements can return to Mainhand.

## Chat, bags and addon windows

- On Forever, a detached chat tab keeps its saved position whether you span at character selection or after entering the world. Moving it back to Mainhand, docking it or closing it updates the saved placement.
- Restore respects Blizzard’s equipped-bag bar after leaving Edit Mode and leaves custom bag positions to Move My Bags. A restricted bag visibility read during reload or exit no longer interrupts the save of other open panels.
- Questie keeps its tracker position when other panels open or close. Dialogue UI’s reward tooltip takes its visible item preview into account when fitting to Mainhand. Offhand preserves Curator’s two-corner panel anchors and can bring a clipped Angler’s Journal book onto a display that fits it at its original scale.
- On Forever, **Addon Tools > Find Addon Windows** can find eligible addon windows and remember where they should open. You can review the available DaylightUI windows before opening them. Offhand also preserves a gamepad action already bound to Back when a workspace panel stays open.

## Windows Companion and setup

- Choose **Configuration > Test WoW Span** to preview the selected displays. **Keep span** saves the arrangement. **Undo**, Escape or the 20-second timeout restores the previous window.
- When WoW shrinks a few seconds after spanning, **Copy Display Diagnostics** distinguishes the observed resize from a restoration performed by Companion. **Restore Window** remains available. If you duplicate a display to an HDMI receiver, select the mirrored desktop once. Reselect it if Windows changes the mirror group after reconnecting.
- The calibration wizard preserves your saved seam when opened. **Check display clarity** shows a pattern you can inspect on your physical Mainhand monitor. With Companion monitoring a manually positioned window, `/offhand diag` reports which edge is clipped and by how many physical pixels.
- The Windows beta also includes the Conquest of Azeroth 3.3.5a test path. Select the Ascension client in Companion and reload after Span or Restore.

## Install or update

Close WoW and the running Companion. The addon-only ZIP contains one `Offhand` folder for your client’s `Interface/AddOns` directory. For a manual upgrade with a Companion-generated layout, back up `Offhand/Core/CompanionTopology.lua` and `Offhand/Core/ForeverState.lua`, then restore those two files after extraction. Keep the new `Core/CompanionWindowCoverage.lua`. If your original Beta 44 manual installation still has a separate `Offhand_Placement` folder, remove that obsolete folder while WoW is closed.

For the portable Windows Companion, extract its ZIP outside the WoW installation before running `Offhand.exe`, then select the same WoW client. The addon Settings header should read **Beta 45** and the portable Companion should show **2.1.9-beta.5**. The Microsoft Store updates on a separate channel.

If you still see a shrinking span, a disconnect or a graphics error, include the WoW build, display sizes and scaling, what happened before the failure, and Companion’s **Copy Display Diagnostics** output. For a chat or addon window issue, include the addon version, affected window and the action that triggers it. [Report an issue](https://github.com/N4UX-GIT/Offhand-DualMonitor/issues)
