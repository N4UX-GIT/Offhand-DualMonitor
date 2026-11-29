<!-- offhand-companion-version: 2.1.9-beta.4 -->

# Offhand Beta 45

Offhand warns when Second Monitor Panels (`SegundaPantalla`) is loaded. That addon can move the game view after Offhand has centered it. The warning appears in the calibration wizard and directly below the viewport bounds result in `/offhand diag`.

## Install on Forever

Close WoW and extract the single `Offhand` folder into `_forever_/Interface/AddOns/`. Keep your existing Companion 2.1.9-beta.4 and your saved settings. If Companion supplied your layout, keep a copy of the installed `Offhand/Core/CompanionTopology.lua` and `Offhand/Core/ForeverState.lua` and put them back into the updated addon before starting WoW. This lets you compare both runs with the same saved layout. If you still have the separate `Offhand_Placement` folder from the original Beta 44, move it outside AddOns while WoW is closed.

## Check the warning

1. Enable Second Monitor Panels and enter the game with your usual window position. Open `/offhand wizard` and read the warning. Close the wizard and run `/offhand diag`. The warning should follow the bounds result, even if the check reads PASS.
2. Disable only Second Monitor Panels in WoW's AddOns list and click **Reload UI**. Keep the same window and calibration. Open the wizard and run the diagnostic again. Both warnings should be gone.
3. Wait at least ten seconds. Check whether the character stays centered on Mainhand. If the view shifts, capture `/offhand diag full` with Beta 45 visible and include the actual and planned WorldFrame bounds.

## Check a quest tooltip on a shorter Offhand monitor

With the usual side-by-side game window active, open **Display & HUD > Remembered Window > Measure Offhand height**. Click just inside the visible game area on the Offhand monitor, first at its top edge and then at its bottom edge. Keep the title bar and desktop taskbar outside the measurement.

Hover a long quest in the last visible row of the map's quest list. The full tooltip should stay above the monitor's bottom edge. Reload and try the same row again. If it still clips, run `/offhand diag tooltip capture`, hover that row, and include the capture with `/offhand diag full`. **Use full window height** resets the measurement.
