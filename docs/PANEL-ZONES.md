# Panel zones on Forever

Panel zones divide the Offhand workspace into up to six slots. Each slot can hold one supported window or stay empty. A slot stores a window type, such as World Map or Combined Bags. When you open the window normally, Offhand identifies the current frame for that type and places it in the slot. An installed replacement uses its existing bridge. Baganator can supply the backpack, and OpenMap can supply the windowed world map.

1. Span with Companion, open **/offhand > Window placement**, and find **Panel zones (experimental)**.
2. Select a slot. Use **Assign panel** or drag a window label onto another slot. Dropping onto an occupied slot swaps the two assignments. Dropping onto an empty slot moves it. Choose **Empty zone** to unassign a window.
3. Split a slot to add another. Drag a divider in the settings preview or use **Edit zones on screen** and drag it on the workspace. Drag the window labels in either editor to move assignments. The outlines show the draft. **Apply** moves the open windows and saves the layout. **Cancel**, Escape, or entering combat discards the on-screen draft.
4. Open and close the windows using their usual controls. A closed panel retains its assignment. The active workspace profile stores the layout across reload. Turning zones off or unassigning a window returns it to its normal placement.

For a docked map, use **Map & windows > Map size in zone**. **Auto-Fit** uses the available slot space within the supported scale range. A manual percentage caps the map size in that slot. Its effective size can shrink as the slot gets smaller. The map's content, including its quest pane, scales with the window. OpenMap keeps its free-window position and scale for when the map is unassigned.

Zones and their editor outlines start inside the workspace theme border. Use **Zone spacing** in the panel settings to set the padding inside each zone, then click **Apply zone layout**. Lower values give windows more room to fit. At zero, a window can meet the inside edge of the workspace border or a neighboring zone. New layouts start at 6 UI units per edge. Older layouts keep 12 until you change the setting.

Character and Combined Bags keep their current frame sizes. The primary Chattynator window can shrink to 75% of its usual scale without changing its saved dimensions. If a window does not fit, resize its zone or choose a larger zone. If a provider has not created its frame, open the window once before assigning it. Additional Chattynator windows and Baganator's bank are outside the prototype.

## Provider review

Run `python scripts/check-zone-providers.py --replay`. Add `--installed-addons <Interface/AddOns>` before a Forever test. The checker identifies the latest stable Forever file IDs and verifies their ZIP hashes. It compares installed runtime files when supplied, uses Chattynator's reviewed save functions in the zone replay, and runs the backpack handoff, placement and persistence fixtures. A changed provider needs source review and live checks before updating its pin. Recheck the map and backpack when a provider changes its frame lifecycle. Recheck primary chat positioning and the vendor's saved position and dimensions when its window or save methods change.

Publisher files used in this review are [Baganator 878](https://www.curseforge.com/wow/addons/baganator/files/10537166), [Syndicator 296](https://www.curseforge.com/wow/addons/syndicator/files/10457115), and [Chattynator 250](https://www.curseforge.com/wow/addons/chattynator/files/10366901).

