# Forever QA9r HUD comparison

29 December 2026 · Forever 1.60.1.71619 · Offhand 2.1.5-beta.56 · Companion 2.1.9-beta.10 · EllesmereUI 10.2.7

The [QA9n comparison](qa9n-modern-hud.md) established Blizzard Modern as the keyboard reference with EllesmereUI styling. It also exposed separate problems in the native Gamepad preset. This pass repeated Modern with optional bars enabled and tested the stock Gamepad preset with and without the suite. The [workspace pass](qa9r-workspace.md) records the tested ZIP and the separate restart checks.

## Results

Both physical displays measured 2560 × 1440. With alignment off the window measured 5120 × 1440. With it on the window was 7680 × 1440 and the visible game occupied x 2560–5120 regardless of side. All positions below are in pixels relative to the bottom left of Mainhand.

| Mainhand | Align Gamepad Aim | Modern with styling | Gamepad with styling | Gamepad without EllesmereUI |
|---|---|---|---|---|
| Left | Off | 29 | 30 | 31 |
| Right | Off | 34 | 33 | 32 |
| Left | On | 39 | 38 | — |
| Right | On | 35, 40 | 36, 37 | — |

The [HUD table](qa9r-hud.csv) contains 210 settled frame records. Parent positions and visible contents can differ. For example, the XP bar was measured at MainStatusTrackingBarContainer. A zero in the target visibility column means the anchor was measurable with no target selected.

- **Right columns.** In Modern the outer column ended 6.97 px from the edge. The second column sat 6.16 px inward from the first, with a 0.44 px difference between their bottom edges. The tracker cleared the inner column by 6.56 px. The minimap, buffs, debuffs, stance bar, bars 1–8, XP, micro menu and bag slots were inside Mainhand. The unit frames matched Modern's inner-edge offsets of ±300 UI units and bottom offset of 250 within a pixel.
- **Tracker.** The top-left corner was (2058.63, 1064.62) in Modern and (2111.56, 1064.62) in Gamepad. It stayed below the minimap in all ten styled loads. Movement was below 0.01 px across 98 observations per input mode, including loading dismissal. The list can grow downward as quests arrive.
- **Gamepad.** The controller row, XP container, essential and utility cooldown groups and cosmetic reticle stayed centered at x 1280 within 0.1 px in 138 samples across seven loads. The keyboard bars, micro menu and bag strip were hidden by the active UI. XP was below the controller controls. With the suite absent the native player and target anchors also centered as a pair. Native chat, minimap, tracker and aura roots stayed within Mainhand.
- **Chat and unit frames.** The settled message window and background cleared the player in both modes. The chat background can report its old position at loading dismissal. The message frame already sits on Mainhand then. The background follows on update 1. On unpadded Gamepad loads 30 and 33, the styled unit frames initially followed the full window through update 1. They reached their Mainhand anchors on update 2. For example, in run 33 the player left edge went from −520.91 to 710.25. This timing was specific to the styled Gamepad pair in this matrix. The keyboard pair stayed on Mainhand. UI scale still changes from 0.64 to 0.70, which alters some edges even when centers are stable.

## Diagnosis and changes

The [startup samples](qa9r-startup.csv) include the earlier failures and the final runs. Columns l, b, width and height are client pixels. Subtract game from l for Mainhand-relative left. The center_x_mainhand column already applies this subtraction. In the stock control Offhand metrics were unavailable. The time column t is elapsed milliseconds within a load. Tags u1, u2 and u3 indicate successive UI updates. The extra single-window sample 28 is outside the matrix.

1. In QA9n runs 2, 4 and 7, disabling alignment left the Gamepad row and XP centered at x 2560 in the 5120 px window. Removing EllesmereUI produced the same result. The Mainhand center on the right was x 3840. The keyboard preset logic had no matching branch for the registered Gamepad defaults. QA9r projects those defaults only for the active native preset on a ready span. The shared status manager carries the native XP stack. Saved Gamepad copies, custom points and other owners retain control. The runtime correction does not save a replacement layout.
2. The full-height styled tracker could be pushed upward by the screen clamp after its header appeared. The Gamepad corner plan now reserves the same 286 UI units of headroom as Modern and uses the pending UI scale. Offhand handles native aura defaults in one place.
3. QA9p corrected the controller row but the cosmetic reticle still started at the seam. In QA9q run 24 it reached 1280 on update 1, slipped to 1160 when the scale changed and returned on update 3. QA9r refreshes the existing reticle adapter on world entry, loading dismissal and geometry changes. It leaves bindings and input routing alone.
4. The stock control in run 17 also showed tight vertical spacing between the controller controls and cooldown groups. Their bottom offsets were 110, 121 and 81 UI units for controller, essential and utility. Offhand retained that native spacing.

The installed EllesmereUI source supplied the action-bar and data-bar ownership checks. The live frame points and timings are specific to this Forever build. No UI errors were recorded in the final matrix. Event measurements do not establish which frames reached the display. This pass did not exercise physical controller input, live combat, a visible target portrait, custom drag travel or other monitor sizes.

## Validation

The installed QA9r package passed the strict live compatibility check for backpack and workspace restart. The run also passed 310 Lua suites, 110 Python tests including the compatibility checker, six manifests, the bridge inventory, 11,280 installed EllesmereUI replay cases and ten OpenMap replays. The provider inventory flagged 40 installed sources for review. Passing these specific live checks does not clear all provider updates for release.
