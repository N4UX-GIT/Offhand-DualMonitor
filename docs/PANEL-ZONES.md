# Panel zones on Forever

Panel zones divide the Offhand workspace into up to six slots. Each slot can hold one supported window or stay empty. A slot stores a window type, such as World Map or Combined Bags. When you open the window normally, Offhand identifies the current frame for that type and places it in the slot. An installed replacement uses its existing bridge. Baganator can supply the backpack, and OpenMap can supply the windowed world map.

1. Span with Companion, open **/offhand > Window placement**, and find **Panel zones (experimental)**.
2. Select a slot. Use **Assign panel** or drag a window label onto another slot. Dropping onto an occupied slot swaps the two assignments. Dropping onto an empty slot moves it. Choose **Empty zone** to unassign a window.
3. Split a slot to add another. Drag a divider in the settings preview or use **Edit zones on screen** and drag it on the workspace. Drag the window labels in either editor to move assignments. The outlines show the draft. **Apply** moves the open windows and saves the layout. **Cancel**, Escape, or entering combat discards the on-screen draft.
4. Open and close the windows using their usual controls. A closed panel retains its assignment. The active workspace profile stores the layout across reload. Turning zones off or unassigning a window returns it to its normal placement.

For a docked map, use **Map & windows > Map size in zone**. **Auto-Fit** uses the available slot space within the supported scale range. A manual percentage caps the map size in that slot. Its effective size can shrink as the slot gets smaller. The map's content, including its quest pane, scales with the window. OpenMap keeps its free-window position and scale for when the map is unassigned.

Zones and their editor outlines start inside the workspace theme border. Use **Zone spacing** in the panel settings to set the padding inside each zone, then click **Apply zone layout**. Lower values give windows more room to fit. At zero, a window can meet the inside edge of the workspace border or a neighboring zone. New layouts start at 6 UI units per edge. Older layouts keep 12 until you change the setting.

Character and Combined Bags keep their current frame sizes. The primary Chattynator window can shrink to 75% of its usual scale without changing its saved dimensions. If a window does not fit, resize its zone or choose a larger zone. If a provider has not created its frame, open the window once before assigning it. Additional Chattynator windows and Baganator's bank are outside the prototype.

## Position a window inside its zone

In **Edit zones on screen**, drag an open window in the blue preview on Mainhand or click its label on the workspace. The preview shows measured window sizes in pixels where space permits. Drag a cyan divider in either view to resize the neighboring zones. Both views edit the same draft. The gold outline shows the selected window’s proposed position. Drag that rectangle to move the window within its padded area. Dragging the label moves the assignment to another zone. The real window stays where it is until **Apply**. Its own title bar still belongs to the window and leaves the assignment in place.

* Use the eight arrows to align to a side or corner, or the middle button to center the window. A new assignment starts at the top left. The position follows the window on swaps. It is saved as a proportion of the room left over on each axis, so bottom alignment still works when the bag changes height. A filled axis keeps its preference for when space becomes available again.
* X measures from the left of the padded area and Y down from the top. The number after the slash shows the maximum in physical pixels. Type a value and press Enter. With a window selected and no text field focused, the arrow keys move it one pixel at a time. If the map fills the width, reduce **Map size in zone** before trying to move it horizontally.
* Click **Grid** to cycle between **Selected**, **All zones** and **Preview**. The preview always has a grid. Selected shows lines only in the active zone and starts on the first measurable open window. A profile that had the old grid switched off starts in Preview. Applying the layout saves the choice.
* Click the pixel value to cycle through 16, 32, 64 and 8 px. The grid starts just inside the theme border and stays aligned across dividers. **Snap** starts off and works in all three views. Turn it on to snap the dragged window or divider to the grid. Nearby edges and centers take priority. Hold Shift for free movement.
* Drag a window to see X and Y in pixels from its padded top-left corner. Gold guides show alignment with Snap enabled. Drag a divider to see the widths or heights on either side. The editor keeps the real windows in place until Apply.
* Drag the **Panel placement** title to move the editor on Mainhand. Use **−** to collapse it and **+** to expand it. Apply and Cancel stay available. Reopening the editor resets its position and expands it.
* A red outline marks a measured window that will not fit. Open a closed window and click its label to measure it. Apply checks the layout again. After a successful Apply, Offhand checks the edges of eligible open windows once and warns if a frame extends past its zone by more than a physical pixel. Decorations can extend beyond the measured frame.

### Full-height map with bags above chat

Start with the map in the left 77% of the workspace and split the remaining column at 55%. Set **Zone spacing** to 1. Open all three windows, then select **Edit zones on screen**.

1. Click **Fit to bags** to size the backpack's row to its current height plus spacing. If the immediate divider is vertical, this fits the column width instead. The divider stays within 20–80% of its parent. The adjustment is refused if a neighboring window cannot fit or be measured.
2. Select bags and click the bottom-left arrow. Select chat and click the top-left arrow. At spacing 1 the rectangles can come within two UI units of each other. Later inventory changes leave the divider in place.
3. Click **World Map**, keep Auto-Fit and choose the center point to distribute spare space. Try **Grid** and **Snap** at 16 px. Confirm with **Apply** or discard with **Cancel**.

On a narrower display, Offhand can temporarily widen the bag column if the adjacent map has room to shrink. This keeps your saved percentage intact. The placement check uses the divider on screen. The editor still validates your chosen split, so a layout that is too narrow to save may require widening the bag column before you can apply a change.

## Verification for the QA9t placement build

The private `forever-qa9t-grid2` candidate builds on the Beta 56 QA9t and placement editor merge (`69f983d3`) and its first interactive preview (`a3930a02`). If upgrading from the original QA9t during play, use `/reload`. If WoW still has the old file list, restart the client once to load the new editor. The [QA9t backpack and workspace restart record](audits/forever-reload-1227/qa9t-workspace.md) covers the original QA9t ZIP only. Repeat that pass on the combined ZIP before promotion.

The local knowledge project's offline compatibility check for Forever 1.60.1.71619 identified OpenMap 0.8.19.2, Baganator 879, Syndicator 296, Chattynator 251, DefaultUI++ 0.8.8 and EllesmereUI 10.2.7. The provider checks below use the versions pinned in the merged checkout. The editor converts physical pixels with the viewport ratio for each axis. The [narrow workspace case](audits/forever-regression-qa5/README.md) exercises the temporary divider adjustment.

The supplied grid1 screenshot shows a 2560 × 1440 workspace at spacing 1 with all three measured windows and a 16 px grid. It does not cover grid2. The local knowledge query for Forever 1.60.1.71619 returned no generated declarations for GetCursorPosition or SetPoint. The editor uses the existing viewport conversion and anchor calls from grid1.

The Lua fixtures in [workspace-zones.lua](../tests/workspace-zones.lua) and [workspace-planner.lua](../tests/workspace-planner.lua) simulate window geometry, provider handoff, profile round trips, draft input and combat cancellation. The provider replays exercise reviewed vendor code separately. Neither is a live test of this ZIP.

To match the QA9t live run, use Companion 2.1.9 Beta 10 with landscape Mainhand. Recheck the layout above on Forever before and after `/reload`, change the quest pane, reopen bags, verify the chat anchor, test a six-zone swap, then enter combat with an unsaved change. Check that cancellation preserves the saved layout. A real flight is separate. With the optional private observer present, use `/ohflight` before travel and `/ohflight status` after landing. Record the loaded candidate and any skipped samples.

## Provider review

Run `python scripts/check-zone-providers.py --replay`. Add `--installed-addons <Interface/AddOns>` before a Forever test. The checker identifies the latest stable Forever file IDs and verifies their ZIP hashes. It compares installed runtime files when supplied, uses Chattynator's reviewed save functions in the zone replay, and runs the backpack handoff, placement and persistence fixtures. A changed provider needs source review and live checks before updating its pin. Recheck the map and backpack when a provider changes its frame lifecycle. Recheck primary chat positioning and the vendor's saved position and dimensions when its window or save methods change.

Reviewed publisher files include Baganator [878](https://www.curseforge.com/wow/addons/baganator/files/10537166) and [879](https://www.curseforge.com/wow/addons/baganator/files/10692411), [Syndicator 296](https://www.curseforge.com/wow/addons/syndicator/files/10457115), and Chattynator [250](https://www.curseforge.com/wow/addons/chattynator/files/10366901) and [251](https://www.curseforge.com/wow/addons/chattynator/files/10688436).

