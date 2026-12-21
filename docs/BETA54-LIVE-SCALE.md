# Forever scale and seam checks

21 December 2026 · Forever 1.60.1.71542 · Companion 2.1.9-beta.9 · Windows at 100%

The local tests used one solo character outside combat, an existing generated Modern layout, and EllesmereUI 10.2.2. Positions below use physical pixels from the lower left of the client. The helper logged provider bounds, changed scale through the Offhand controls, called the real raid tier function and invoked the bag close button. Native key bindings opened bags and toggled Group Finder. The helper was separate from the tested ZIP. No player messages or account data are required to reproduce these checks.

## What changed during testing

- With private build 01, the hidden raid container started at x=2800 on right Mainhand at 64%. Changing to 70% moved it to x=263 instead of 2823, a full monitor left. It remained there for 38 seconds. The reverse transition moved it to 240 instead of 2800. The provider still reported the same LEFT offset of 200. The fix checks both pixel grids for the same stored position. Quest rows also overlapped until the provider refreshed its font metrics.
- Build 02 corrected both transitions. The real provider tier callback preserved the hidden container on the same monitor. The legacy 70% test removed only the explicit-choice marker on a backed-up test profile. Reload restored fixed 70%, a window restore reverted to native 64%, and re-spanning used 70% again. This exercised the migration with constructed state.
- On the dual landscape span at 70%, Chattynator 250 started at (2165, −69) with size 570 × 1509. Its right edge extended 175 pixels into Mainhand. Blizzard’s bottom stack centered at x=2560. Build 03 fit the primary chat window without writing its saved point or size and used live Mainhand bounds for the owned bottom stack even when the saved scale was stale. A startup trace still caught one late update after the loading-screen event.
- Build 04 refreshes chat when the display settles. It also invalidates an existing bottom clamp when the scale changes and the native center still disagrees with the requested one. Neither fix rewrites the Edit Mode layout.
- On the first portrait run, the actual micro menu started at x=3355, outside the 2560-pixel game. Blizzard’s main bar began at 2611, and the personal resource display at 2731. Even after restoring a 2530 × 1353 window, the micro menu still began at 2189. The saved landscape offset was still being used. Classic’s own visible bar and the native XP bar had different roots.
- Builds 05–08 reprojected untouched generated anchors for the active layout without changing its saved rows. This includes the native micro menu, the bar chain that owns bag slots and experience, a provider handoff to default player frames, and a separate resource-bar offset for the known Classic player placement. The stock damage meter and chat fit avoid collisions. An intentionally parked placeholder can have no visible content. The checks sampled the actual buttons and the drawn status bar.
- Builds 08–10 exposed native tracker overflow, an incorrect second horizontal displacement, and side bars reverting on spellbook open. A native fixed-height calculation followed the entire portrait canvas. On a scale change it could finish after Offhand’s update. At 12:41:48 even a tracker contained within Mainhand sat at x=805 instead of 2122 until another panel opened. Build 11 keeps the local clearance when the old native point survives a scale change. The test now checks adjacency as well as containment.

## HUD measurements on build 11

Private addon-only `qa-scale-raid-11`, SHA-256 `3ae6d34cbd419b024fc18d82696799953f2722f501d832c98a4b2bbcf6b6d27c`. The same 2560 × 1440 Mainhand was on the left of the 4000 × 2560 portrait span and on the right of the 5120 × 1440 dual landscape span. The third case used the restored window. The game scale was automatic 64% or explicit 70%. The portrait effective scales were 0.360 and 0.39375 respectively, with matching physical button sizes on both spans.

Representative measured x positions in pixels. The XP, menu and bag columns use the left edge. The swing column uses the center. These four readings agreed between Blizzard and EllesmereUI Classic.

| Configuration | XP | Micro menu | Bag slots | Swing | Native tracker | Classic tracker |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Window 64% | 587 | 1226 | 1574 | 1265 | 2118 | 2144 |
| Portrait 64% | 559 | 1239 | 1609 | 1280 | 2122 | 2149 |
| Portrait 70% | 491 | 1235 | 1640 | 1279.5 | 2081 | 2111 |
| Landscape 64% | 3119 | 3799 | 4169 | 3840 | 4682 | 4709 |
| Landscape 70% | 3051 | 3795 | 4200 | 3839.5 | 4641 | 4671 |

The Blizzard checks included the 60 visible action buttons, side columns, stance bar, the status bar, player, resource, cooldowns, micro buttons, bag slots, minimap, tracker, auras, warning and error anchors and spell overlays. The tracker’s right edge stayed 6–7 pixels left of the inner side bar. Repeated spellbook and talent toggles included the vertical bars. The custom native chat anchor remained fully on the left workspace in landscape and in Mainhand in portrait and windowed mode. This profile had a manual center-relative point. A different chat location should be tested with its own saved anchor.

With Classic active I checked 39 HUD frames and 67 children including 48 action buttons, plus the visible workspace windows. At portrait 70% the personal resource display occupied y=394–439 below the player at 479. The damage meter ended at x=2101 before the tracker at 2111. The same locations shifted by 2560 pixels on the landscape span. Chattynator’s right edge was 24 pixels left of the landscape seam at 70%. It was 16 pixels inside the portrait workspace. On restore, the former portrait column reported clamping disabled and all four insets zero. The chat window fit at (14,34), 490 × 1296.

## Closed OpenMap on a shorter client

With 0.8.19.2 and the quest pane visible, the closed map opened on Mainhand at (2581,383), 1755 × 904 twice, at 12:52:01 and 12:59:28. The second run kept providers enabled. After the first opening OpenMap had cleared its anchor and reset scale to 1. Reloading the open map obscured the failure by putting it back on Offhand. The previous point was near the top of a 2560-pixel-high window. OpenMap’s Window.lua queues ResetWindow when its title is above UIParent by more than ten units. Offhand previously handled the open-at-login path and the visible observer missed a closed map loaded on demand.

Build 12 checks a closed window during workspace restore. It only translates an unreachable title from a matching workspace snapshot if it fits the new workspace. It leaves changed points, sizes and scales alone. This check skips multiple workspace regions. The map remains closed until requested. The reviewed provider replay reproduced the failure before the change. All reviewed replays passed after it.

## Combined candidate 12

Private addon-only `qa-scale-raid-12`, SHA-256 `1d4b895d4b9697a559e6c989d2c0e21c4108deb727e1ad14f019fb6338406b1a`. Only the closed-map handling changed at runtime since the full HUD matrix. I repeated both spans, both scales and window restore with Classic on this ZIP.

At 13:05:36 the closed window was saved at (2569,1777), 1408 × 727. After switching pairs the first manual opening at 13:06:46 was (16,682), 1408 × 727. OpenMap retained scale 1.036853. The provider’s quest toggle reduced the width to 955 and restored it to 1408 with the same top left. Closing and reopening, changing scale back and reloading kept the map on Offhand.

The Blizzard combined backpack at (1980,16), 564 × 455 handed off to Baganator 876 with Syndicator 296 at the same origin, 564 × 627. It appeared before bag input, stayed open with B, remained closed through reload after the close button, and reopened with B. [Backpack observations](../tests/compatibility/forever-backpack-release.json)

At 13:08:37, 13:08:57 and 13:11:21 the five windows matched. Group Finder was deliberately closed for the intervening reload and full client restart. At 13:11:15, before any panel input in a fresh process spanned at character selection, the first four windows matched and Group Finder and Collections remained closed. [Restart observations](../tests/compatibility/forever-workspace-restart.json)

| Panel | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| OpenMap | 16 | 682 | 1408 | 727 |
| Baganator | 1774 | 29 | 564 | 627 |
| Chattynator | 2007 | 16 | 529 | 1399 |
| Character | 120 | 655 | 828 | 635 |
| Group Finder | 120 | 588 | 601 | 702 |

The helper located Chattynator 250 through its hyperlink handler. It called the provider's side-panel toggle for the quest pane and used Offhand’s panel-drag recording path for Character and Group Finder. Several workspace panels intentionally overlapped to test persistence.

## Login before spanning

At 13:14:20 the client entered the world in a 2530 × 1353 window with the one-screen prompt still visible. XP, micro menu and bag slots started at x=587, 1226 and 1574 respectively. The swing timer centered at 1265. The resource display ended at y=376 below the player at 412.

Spanning after login restored all five windows to the table above without a reload at 13:14:54 and 13:14:56. The XP, micro menu and bag slots started at x=3051, 3795 and 4200. The swing timer centered at 3839.5. The resource display ended at y=439 below the player at 479. Reload preserved those placements. The XP width varied by one pixel. Restoring the window at 13:15:29 reproduced the single-window positions.

Across 59 complete Classic snapshots on the combined candidate, the checks found no misplaced HUD targets, missing action buttons, off-center swing timer or overlap in the tested pairs. These snapshots group the frame readings by WorldFrame so a sample crossing a clock second stays intact. The two required Forever compatibility checks passed against the installed candidate and the private ZIP. After normal logout the original 297 installed files, account files, Config.wtf and Companion settings matched the backups. The test helper and its saves were removed from the client.

## Limits

On the fresh landscape login at 13:11:06 the loading-screen callback still reported a full-width WorldFrame and the previous Classic action bar. The first sampled update had the expected visible bar, XP, resource display and chat. The hidden raid root was still on the wrong side until update 28. This does not establish what reached the monitor on every rendered frame, or how a visible raid would behave. The live checks did not cover real roster changes, combat invites, secure click handling, other characters, other suites or every context-dependent frame. A solo run cannot establish combat or taint safety. Keep the [remaining group tests](BETA54-SCALING-RAID.md) open.
