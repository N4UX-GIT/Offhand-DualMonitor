# Forever reload and workspace redraw

The [QA10c validation report](qa10c-validation.md) covers the first Character open, provider windows crossing the seam, Chattynator reloads, provider review and the final backpack and restart cases.

The [QA10a consolidation and restart report](qa10a-workspace.md) covers the OpenMap stacking fix, backpack checks, full restart and Chattynator aim compensation.

The [QA9v map and HUD report](qa9v-map-hud.md) compares fresh login with reload and checks Blizzard, DaylightUI, DefaultUI++ and EllesmereUI editors on right Mainhand.

The [QA9t backpack and restart report](qa9t-workspace.md) covers the handoff, explicit closure, interrupted restore and full relaunch on the same ZIP. See the [254 measurements](qa9t-workspace.csv).

The [QA9t reload report](qa9t-reload.md) compares the displayed Gamepad portraits and chat backdrop with the startup coordinates, and checks OpenMap against the stock map. See the [alternating QA9r and QA9t captures](qa9t-reload.csv).

The [QA9r HUD comparison](qa9r-gamepad.md) covers the Gamepad preset and the Blizzard Modern reference with EllesmereUI 10.2.7 on each side, with aim alignment on and off. The [QA9r workspace report](qa9r-workspace.md) covers the backpack handoff and full restart on the same package.

The [QA9n Modern HUD comparison](qa9n-modern-hud.md) checks EllesmereUI 10.2.7 against Blizzard Modern on both sides with and without aim alignment. See the [frame measurements](qa9n-modern-hud.csv).

The [QA9e live release pass](qa9e-release.md) covers the backpack handoff, interrupted restore and full workspace restart. [Measurements](qa9e-live.csv) · [Backpack](forever-backpack-release-qa9e.json) · [Workspace](forever-workspace-restart-qa9e.json)

The [QA9e OpenMap investigation](qa9e-openmap.md) covers the reset after removing aim padding, with [matched live measurements](qa9e-openmap.csv) and the [fix against QA9d](qa9e.patch).

The [QA9d live tests](qa9d-providers.md) cover the four addon updates in both orientations with Align Gamepad Aim on and off. See the [frame measurements](qa9d-live.csv) and [combined patch](qa9d.patch).

The [QA9b live report](qa9b-release.md) covers the four publisher updates, backpack handoff and full restart on the installed build. It includes [panel measurements](qa9b-live.csv) and the [backpack](forever-backpack-release-qa9b.json) and [restart](forever-workspace-restart-qa9b.json) records.

The [QA8f investigation](qa8-updates.md) compares chat positions at loading screen dismissal and on subsequent UI updates. It includes the implementation plan for addon changes, the combined patch from QA7d and a trace of both chat providers.

The [QA7d live report](qa7d-release.md) covers Chattynator 251 on both Mainhand sides, interrupted map restoration, the Blizzard to Baganator handoff and the full restart. The [combined patch](qa7d.patch) applies to QA7. The [measurements](qa7d-live.csv), [backpack record](forever-backpack-release-qa7d.json) and [restart record](forever-workspace-restart-qa7d.json) identify the tested package.

The [QA7 Gamepad chat test](gamepad-qa7.md) compares early reload samples with QA6z, tests both choices in the overlap prompt and checks the individual controller buttons. The [incremental patch](gamepad-qa7.patch) applies to QA6z.

The [QA6z Chattynator Gamepad test](chattynator-gamepad.md) covers a saved keyboard chat zone, native Gamepad overlap, custom placements and Restore Window. The [incremental patch](chattynator-gamepad.patch) applies to QA6w.

The [QA6w Mainhand Gamepad test](mainhand-gamepad.md) covers the saved controller layout, minimap, buffs, quest tracker, native menu and bags, XP and the Formwise text correction on both Mainhand displays. The [incremental patch](formwise.patch) applies to QA6v.

The [QA6v aligned aim comparison](ellesmere-aligned-aim.md) covers both Mainhand sides, the stock Gamepad controls, the XP overlap, optional keyboard bars and switching interface styles with padding active. The [bridge patch](ellesmere-aligned-aim.patch) applies to QA6s.

The [QA6s Gamepad chat and action bar investigation](ellesmere-chat-gamepad.md) covers the missing chat report, an older saved pixel grid, Gamepad bar placeholders and the durability warning. Its [incremental patch](ellesmere-chat-gamepad.patch) applies to QA6p.

The [QA6d EllesmereUI live comparison](qa6d.md) covers linked action bars and the visible player and target on a span and a single display. The [positioning patch](qa6d-positioning.patch) applies to the Beta 55 or QA6c sources.

The [QA6g follow-up](qa6g.md) covers the reversed span, spanned disable and re-enable, the default Loot Feed and durability warning and the tracker on Restore Window. Its [incremental patch](qa6g-alerts.patch) applies to QA6d.

The [EllesmereUI anchor audit](ellesmere-audit.md) identifies four more defaults at the seam, explains the source change check and lists the next live scenarios. Its [offline-tested patch](ellesmere-audit.patch) applies to QA6g.

The [QA6j live comparison](ellesmere-live.md) covers all four widgets, progress bars, the level-up preview and chat dialogs on both displays. Its [incremental patch](ellesmere-live.patch) applies after the anchor audit patch.

The [QA6p comparison](ellesmere-bars678.md) covers EllesmereUI action bars 6–8 with all 36 buttons visible, individual custom placements, timer clearance and a live resize. Its [incremental patch](ellesmere-bars678.patch) applies to QA6j.

The [QA6c backpack and workspace restart pass](qa6c.md) covers oversized EllesmereUI action labels and a map that closed when Character or Group Finder reopened.

The [QA6 disable and restore test](qa6-lifecycle.md) covers the combined candidate, the misleading setup message, stock Forever, EllesmereUI and the return to one screen.

The [portrait and health bar comparison](portrait.md) covers the first empty frame on stock Forever, the impact of restoring both large panels and the behavior of a spanned window with Offhand disabled.

The [missing layout record follow-up](mainhand-metadata.md) covers the 120-pixel player and target shift, the first frames after loading and the stock comparison.

The [temporary Mainhand layout test](mainhand-scale.md) covers the scale change between the normal and stock interfaces, both frame centers and restoration of the original layouts.

The [action icon and Mainhand follow-up](action-icons.md) covers the stock redraw missed by the wider capture, the matched bag restore test and the saved player and target anchors.

The [QA5 follow-up](controls.md) compares stock Forever, Offhand alone, the remaining addons and the normal set. It also covers the display callback that could bypass the first fix.

On 27 December 2026, three attended reloads on Forever 1.60.1.71619 showed the same brief redraw after loading. The Offhand background image showed through the quest list on the first returning sample with the installed build. Both test patches removed that flash. There was no repeated movement of the panel borders.

## Matched observations

All three runs used Offhand 2.1.5 Beta 55 `zones-border-layout-qa4`, Companion 2.1.9-beta.9, OpenMap 0.8.19.2 and the same 22 enabled selections, including Baganator and Offhand User Media. The character was idle near Shadowfang Keep. The world overview, quest list and bag were open on the left. Display 1 on the right was Mainhand at 2560 × 1440, 96 DPI and 100% render scale. WoW fit the requested 2560 × 1440 startup size into a 2405 × 1353 bordered drawable. The saved span measured 5120 × 1440.

The first two times below start at the client log's loading enable marker. The remaining times start at the first visible world sample. Each row represents one reload. Small timing differences between runs do not establish a speed improvement.

| Build | Loading artwork | World visible | Quest headings reordered | Bag icons filled | Map detail settled |
| --- | ---: | ---: | ---: | ---: | ---: |
| Installed | 2.96 s | 8.59 s | 43 ms | 43 ms | 469 ms |
| Background hold with optional map preload | 2.65 s | 7.89 s | 84 ms | 125 ms | 497 ms |
| Final background hold only | 2.65 s | 7.90 s | 78 ms | 116 ms | 542 ms |

The final run captured 406 samples at 2560 × 720. The median interval was 39 ms and the longest gap was 50 ms. Across 130, 133 and 131 loading samples respectively, all pixel changes stayed inside the progress bar. A pink outline from the earlier capture appeared independently when window capture started on the idle spanned game. It was absent throughout the final run. Brief changes between samples and fine details below capture resolution remain possible.

On the final run the HUD portrait and action icons were visible by 78 ms. The sampled quest list stayed identical from then on. The bag and map header matched their final pixels by 116 ms and held for the remaining 6.7 seconds. Silverpine Forest tiles started appearing at 272 ms and the sampled terrain matched the final view at 542 ms. The [build-matched map detail layer](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_MapCanvas/Blizzard_MapCanvasDetailLayer.lua#L91-L105) waits for its texture group. Requesting a preload did not eliminate this delay in the trial. The samples cannot assign the timing of each redraw to a particular addon.

## Scope and cleanup

The final patch keeps the custom media's background color visible for two UI updates when the first Forever reload pass reopens a map on a workspace. It reads the actual destination after restore. It leaves native frames, input, panel timing and map content alone. An opaque cover would hide active controls while the quest list is changing.

The installed branch differed from the working tree. The test temporarily applied just the relevant hunks to that branch. Original file hashes, all 22 enabled selections and the 2560 × 1440 windowed launch size at 100% were checked after closing the client. The seven disabled audio packs from the earlier isolation pass remained parked. No new BugGrabber records appeared. This was a focused visual check. Combat, controller input and the complete release candidate still require their own passes.
