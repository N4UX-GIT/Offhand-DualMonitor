# QA6c backpack, workspace restart and EllesmereUI text

On 28 December 2026 both Forever live checks passed on the private **Offhand 2.1.5 Beta 55 QA6c** ZIP. The installed QA5 build was restored afterward. The candidate has two runtime changes from QA6. It corrects EllesmereUI 10.2.5 slot text after resizing and keeps the workspace map open while restoring Character or Group Finder.

## Action bar text

The test used EllesmereUI 10.2.5 with Action Bars and Unit Frames. On the same numbered main bar button we read the hotkey, macro name and item count font heights, two Blizzard reference fonts, the effective button scale and button width. The profile requested 12 for all three labels. The button remained 45 UI units wide.

| Setup | Before span | After span | After Restore Window |
| --- | ---: | ---: | ---: |
| EllesmereUI alone, label heights | 12 | 21.73 | Not sampled |
| EllesmereUI and QA6 | 12 | 21.73 | Not sampled |
| EllesmereUI and QA6b | 12 | 12 | 12 |

Without Offhand the two reference fonts also read 21.73 on the span. On QA6 they had returned to 12 while the action labels remained enlarged. The screenshots showed conspicuously oversized letters and clipped key combinations on QA6. The raw height ratio alone does not measure the visible size. The same resize with QA6b preserved the intended proportions.

The bridge only visited buttons from 10.2.2. We reviewed the installed 10.2.5 `EUI_ActionBars_Apply.lua` and verified the numbered button names, label fields and per-bar font settings. QA6b also accepts that specific version. Offhand's existing resize check still requires matching font styles, unchanged preferences and matching resize ratios. We did not edit EllesmereUI, its profiles, key bindings or pet and stance labels. The new simulation covers distinct per-label sizes and an unreviewed version.

The font retest ran on QA6b. Its EllesmereUI bridge is byte-identical in QA6c. The subsequent runtime change is in `Core/Canvas.lua`. The QA6c backpack and restart tests used the normal addon selection with the native Blizzard HUD.

## Why the map disappeared

On QA6b the map was saved open. It reappeared and then closed as Offhand asked Blizzard's panel manager to show a saved workspace menu. With Character alone the map appeared at 1.648 s and hid at 2.413 s. With Group Finder alone it appeared at 1.652 s and hid at 2.404 s. These times are relative to the diagnostic addon loading. The native map hide callback showed Blizzard's panel manager on both stacks. Within another 34 to 50 ms the saved open flag cleared. The same problem occurred with both menus saved open.

The fix checks the live map position again when each delayed restore runs. If the independent workspace map is still shown and marked open, Offhand shows just these two saved Blizzard panels without requesting a competing panel slot. The existing restore guards still apply. Mainhand, unknown or closed map positions retain the normal path. It never forces a closed map to reopen. The trial showed map, Character and Group Finder becoming visible at 1.685, 2.448 and 2.641 s respectively, with no map hide.

The change applies to automatic restoration. During a separate manual check, pressing C to reopen Character after closing it hid the map once. The panel manager also closes it in some ordinary Mainhand interactions. The manual case was not isolated to Offhand. Two attempts at title-bar dragging did not move Character. We used Offhand's opening-position planner and a temporary saved Group Finder position for the persistence tests. Physical dragging remains unverified.

## Live setup and results

Forever 1.60.1.71619, Companion 2.1.9-beta.9, Baganator 878, Syndicator 296, OpenMap 0.8.19.2 and Chattynator 250. Mainhand was the right 2560 × 1440 monitor at 96 DPI and 100% render scale. Before each release launch the client measured 2405 × 1353 inside the window border. Companion applied a 5120 × 1440 span at character selection. A separate temporary addon displayed frame visibility, the bound keys and rectangles in physical pixels from the bottom left. The chat rectangle came from Chattynator's primary window via its hyperlink handler. No chat text is needed to reproduce the measurements.

The first backpack pass and the map diagnosis ran on QA6b with a living character. The QA6c login showed a ghost at the graveyard. With permission we continued out of combat in ghost form. The final restart also showed a ghost on entry. By the subsequent Group Finder check the character was alive. The tester did not issue a resurrection action. The cause of the state changes and any durability impact were not measured.

### Backpack on QA6c

1. With Baganator disabled, we closed the native combined backpack and pressed B. At 01:12:32 it was open at (1964, 857), 564 × 566. We enabled Baganator for the character with the bag still open.
2. After reload, before another B press, Baganator single view was visible at (1964, 688), 572 × 735. The left and top edges matched the native backpack. At 01:14:47 pressing B with keep-open enabled left its bounds unchanged.
3. We closed it using the X at 01:14:56. After reload at 01:15:30 all three observed backpack roots were hidden. At 01:15:39 B reopened the same view at its earlier bounds.

### Workspace on QA6c

The five panels matched before and after reload. Closing Group Finder with I left the other four unchanged on the next reload. We restored the window, exited the client normally, relaunched via Battle.net and spanned at character selection. No panel input preceded the first restarted measurement.

| Window | Left, bottom | Width × height | 01:16:18 reload | 01:17:02 after closing Group Finder | 01:19:23 restart |
| --- | --- | --- | --- | --- | --- |
| OpenMap | 16, 38 | 1946 × 1385 | Matched | Matched | Matched |
| Baganator | 1964, 688 | 572 × 735 | Matched | Matched | Matched |
| Character | 118, 651 | 828 × 635 | Matched | Matched | Matched |
| Chattynator | 1964, 66 | 579 × 582 | Matched | Matched | Matched |
| Group Finder | 1142, 571 | 601 × 702 | Matched | Closed | Closed |

At 01:19:32 I reopened Group Finder at its earlier bounds. All five were visible. This checks the primary chat window placed on Offhand. It does not cover a separate detached chat tab, other monitor orders, combat, controller input, bank or merchant interactions.

## Build and cleanup

The private ZIP is `Offhand-v2.1.5-beta.55-zones-border-layout-qa6c.zip`. SHA-256 is `60169ad639cebcd46a0fb91a2612672c2214fb2d484aef37fe9b289f8959539f`. The local candidate and its source, receipts and verification logs are in `dist/qa6-pass-71619`. The QA6c source passed 302 Lua suites, 18 compatibility checker tests, four bridge audit tests, the bridge audit, and syntax and XML validation. Both live scopes and OpenMap matched with the fresh-live checker against the exact ZIP and the actual Forever installation. These results apply only to this build. The older development checkout passed 268 Lua suites and 17 checker tests.

We removed the temporary observer after the client exited and verified all 294 QA5 runtime and manifest files, 77 saved files, the original 22 addon selections, the Blizzard layout caches, and the EllesmereUI settings. The saved launch resolution was 2560 × 1440 at 100% render scale. The last recorded BugGrabber timestamp predated the run. No public release was made.
