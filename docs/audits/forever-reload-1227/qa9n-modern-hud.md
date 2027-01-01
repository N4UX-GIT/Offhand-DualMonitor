# Forever Modern HUD with EllesmereUI styling

29 December 2026 · Forever 1.60.1.71619 · Windows · EllesmereUI 10.2.7 · Companion 2.1.9-beta.10

The reference is Blizzard's Modern preset (layout 1) on one 2560 × 1440 monitor. The comparison uses the same preset with the recognizable EllesmereUI Forever Classic wizard configuration. This is a difference from [QA9j](qa9j-ellesmere.md), which checked containment but accepted the columns on the wrong side of the tracker.

## What the controls showed

* With only the geometry observer enabled, the stock column points were RIGHT at (−5, −77) and (−55, −77). Each stock column was 45 UI units wide. The two right edges were 6 and 66 physical pixels from the monitor edge at scale 0.64. The two columns of buttons began and ended at the same height.
* With EllesmereUI alone and bar 5 temporarily enabled, the provider put both columns against the same edge, about 65 pixels apart vertically. Bar 4 follows the provider's right edge at its own height. Bar 5 is an independent saved capture.
* With QA9j on right Mainhand and aim alignment on, Offhand put the columns to the left of the tracker. The outer edge was 457 pixels inside the visible edge, and the two bottoms differed by 71 pixels. The tracker used a saved absolute position while the UI scale changed from 0.64 to 0.70. Its left edge moved from x 2282 at loading dismissal to 2496 and finally 4671 on the third update. The visible monitor started at x 2560. The hidden Blizzard tracker was not the visible list.

## Changes

Offhand checks the real preset, Blizzard's original column anchors, the 10.2.7 modules and the recognizable wizard links and saves. It projects the provider's edge and asks EllesmereUI to place its own linked elements. The default inner column is independent. A moved or hidden inner column is left alone. The default tracker uses the available width beside the columns, with its top 286 UI units below the top edge. Its top-left corner accounts for the pending scale before normal recovery starts.

The minimap starts in Blizzard's MinimapContainer for one update. The bridge accepts this parent during entry, with the same UIParent point and saved-position checks. The unit pair uses EllesmereUI's render offsets. They are registered only if both are free and removed on release. Direct unit repositioning in QA9k was undone by the provider. QA9l showed that the offset table is created lazily in this module set. The wizard chat panel moves above the portrait if there is insufficient horizontal space. The bridge does not save these changes. Gamepad has its own rules for native buff and debuff anchors.

QA9m passed the four Modern runs and returns from Gamepad, but the stance bar and optional rows 6–8 still began at the seam on a standard span. QA9n also resolves those rows during entry, after the unit links.

## Verification

The [frame measurements](qa9n-modern-hud.csv) use physical pixels from Mainhand's lower-left corner. The observer recorded geometry without message contents. The first sample shown is loading dismissal. The maximum deltas compare that and subsequent sampled updates to settled geometry. They include UIParent resizing and provider initialization. The observer sampled frame geometry and could miss a brief visual change between samples. The observer checked for blocked and forbidden actions and recorded bridge faults.

The test used Moonweaver on Forever, with a temporary configuration of the installed EllesmereUI suite, the Offhand HUD profile and optional bars enabled. The reference used the single display at scale 0.64. At scale 0.70 the spanned viewport has 1.3125 physical pixels per UI unit. The game window was 5120 × 1440 with aim alignment disabled and 7680 × 1440 with it enabled. Each visible Mainhand was 2560 × 1440.

| Mainhand | Align Gamepad Aim | Modern run IDs | Gamepad control | Modern tracker top-left movement |
|---|---|---|---|---|
| Right | Off | 54, 56 | 55 | under 0.01 px |
| Left | Off | 57, 59 | 58 | under 0.01 px |
| Left | On | 60, 62 | 61 | under 0.01 px |
| Right | On | 63, 65 | 64 | under 0.01 px |

The eight Modern loads include returning from Gamepad. The tracker's top-left stayed at the same location within rounding across 157 samples from loading dismissal through settling. Its height can increase as the quests load. Runs 66–68 separately checked the custom column (saved 750, 40 and measured 750.095, 40 after pixel snapping), restored defaults, and hidden bar 5. The default tracker moved 65.63 px toward the edge when the inner column was hidden. A custom bar can overlap another element by design. The automated test also checks a manual tracker placement.

The vertical pair sat at the right edge. Its outside margin was 6.97 px, with 6.16 px between columns. The bottoms differed by 0.44 px. The default two-column tracker ended 6.56 px before the inner column and started 40.03 px below the minimap. The unit frame anchors were within one pixel of Modern's ±300 and 250 UI-unit offsets. The target was hidden at rest. Only its geometry was checked.

The keyboard checks include bars 1–8, stance, the micro menu, bag slots, the actual XP container, chat, minimap, aura roots, unit roots and cooldown containers. Styled art and spacing differ from Blizzard's. The stock action bar and XP manager roots can remain at the full-window center even when the actual visible buttons and XP fill are on Mainhand. The UI scale still changes once. The chat backdrop can report the old position at loading dismissal before the first UI update. The message frame is measured separately.

The additional Gamepad checks used Blizzard's stock preset 3, without changing bindings. Its tracker remained on the selected display but shifted by 38 px horizontally and 19 px vertically during scale handoff. The buff and debuff roots were inside Mainhand after startup. They can still report the full-window edge until the second update. With aim alignment disabled, Blizzard's controller row and XP bar still center on the full span. With alignment enabled they center on Mainhand. These Gamepad observations are separate from the Modern pass.

## Scope and reproducibility

The local knowledge query for Forever 1.60.1.71619 provided context. The actual layout points, startup timing and provider behavior came from this client and the installed 10.2.7 source. Key files were `EUI_UnlockMode_Positions.lua`, `EUI_UnlockMode_PointAnchors.lua`, `EUI_Minimap_Apply.lua` and `EllesmereUIQuestTracker_Custom.lua`. The earlier QA9j report documents the previous suite. No credentials or user messages are included in the measurements.

The QA9n build passed 310 Lua suites, 110 Python tests including the compatibility checker tests, the bridge inventory and the manifest and Lua validation. The installed EllesmereUI source replay passed 11,280 cases. These are offline results. There were no blocked or forbidden addon actions or bridge errors in the final live samples. Physical controller input, combat, visible target artwork and conditional pet, boss or raid frames were not tested here.

The local package is `Offhand-v2.1.5-beta.56-forever-qa9n.zip`, SHA-256 `11c14c613a473bc125b717797e421d108713b01e51bee1edd0f1ef6ce7dba7b8`. The installed comparison passed for all 298 non-generated files. The three generated files depend on the Companion and client. The observer was removed. All 94 backed-up settings files, 22 enabled addon selections and Companion preferences matched after cleanup. The local build stays installed. This is a HUD QA pass. The QA9e backpack and workspace restart receipts do not cover this archive.
