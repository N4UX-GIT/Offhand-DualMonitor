# Default HUD placement on two landscape displays

See [HUD recovery during display changes](HUD-TRANSITIONS-LIVE.md) for the latest map, chat, bag, tooltip and editor measurements on all four UIs.

See [fresh calibration and resize measurements](FRESH-HUD-LIVE.md) for the follow-up on DPP Dispel and chat, EllesmereUI profile reuse, DaylightUI recovery and Blizzard Modern. The measurements below refer to the earlier builds.

## Reference and scope

The reference for each suite is its own reset layout in the supplied screenshots. Blizzard without a replacement HUD uses [Modern (Preset)](MODERN-PRESET-LIVE.md). Custom selections need their own comparison after acceptance of the defaults. In particular the other EllesmereUI wizard cards and DPP preset choices are outside this pass.

On Forever 1.60.1.71542 a temporary observer recorded each suite by itself with Offhand disabled. The reference client area was 2530 × 1353 inside the 2532 × 1385 window. The maximized client was 2560 × 1369. The Companion span was 5120 × 1440 with Mainhand on the right. The measured effective scale of GameFontNormal was 0.64 throughout the editor comparisons. The measurements below are physical pixels from the lower left of Mainhand. The title bar and window borders are excluded.

For each reference, the observations include regular play, Blizzard Edit Mode and the suite's editor. The observer recorded visible handles and real frames separately. Fixed anchors are compared from the edge or center that owns them, accounting for the change in client height. Decorations, hidden positioning parents, one-pixel screen guides and intentionally overlapping preview placeholders are distinct from visible frames. The frames shown only on hover or in combat do not have full coverage here.

## Profile history

The three prior character-specific Offhand rows were compared with their exports and removed in the client. The original provider profiles were preserved. The DaylightUI provider installed an account layout of its own while those rows were being removed. The account layout indices precede character layouts and can change. Use the layout name and recorded owner to resolve the current index.

## EllesmereUI 10.2

The reset Forever Classic source was Default. The interactive profile import created Offhand HUD. During the first pass the importer rounded stored links to pixel boundaries, and the cropped minimap used an anonymous parent. The recognizer missed that combination. The copy was kept and retested with the correction.

| Unlock Mode | Player | Main bar | Bars 2 and 3 y | Meter | Tooltip |
| --- | --- | --- | --- | --- | --- |
| Original single | 798, 420 | 587, 2 | 81 | 2085, 23 | 2192, 200 |
| Maximized single | 808, 424 | 594, 3 | 83 | 2109, 23 | 2218, 203 |
| Reloaded span | 783, 446 | 563, 2 | 86 | 2086, 24 | 2200, 214 |
| Restored maximized | 808, 424 | 598, 2 | 82 | 2109, 23 | 2218, 203 |
| Restored original | 798, 420 | 583, 2 | 82 | 2085, 23 | 2192, 201 |

All 30 Unlock Mode handles were inside Mainhand in the corrected span sample and both restored samples. Bar 2 and Bar 3 stayed level. The provider's pixel snapping changed the width of each bar by approximately four to five pixels. The test reloaded the UI after importing. The cropped raid manager in Blizzard Edit Mode uses the same negative inset for its collapsed drawer on both single-screen references. The full-screen drag canvas and screen guides belong to the unlock overlay.

Local evidence under `%LOCALAPPDATA%/OffhandQA/defaults-1219` includes `refe`, `refy` and `refd` for the reference sessions. The first corrected EllesmereUI session is `eui28`, samples 6 and 12 on candidate 27 and 42, 51 and 68 on candidate 28.

The last EllesmereUI session is `eui39`. After disabling DaylightUI its native account row remained selected on login, which put the experience bar near the top. This session explicitly selected Blizzard Modern on one screen before measuring EllesmereUI. Switching addons by itself does not select a new native layout. Samples 7 and 13 measured the saved copy at the two reference sizes on candidate 38. Activation on the span resolved the same character row by name at its new ID 7. Samples 30 and 37 measured the transition before and after reloading. The bars stayed level, with left edges differing by up to five pixels from scaled reference positions. The cooldown buff holder was nine pixels narrower. These results are approximate where the provider snaps to pixels.

The temporary opening lock was centered on the seam in sample 46. Its nominal 412-unit container measured 411.9992, which bypassed an exact dimension test. With candidate 39 the same animation centered at pixel 3840, halfway across the right display. Sample 55 confirmed its anchor and all 30 handles on Mainhand. Sample 63 confirmed the return to one screen with the same profile. The player, meter and tooltip positions matched the earlier restored original measurements. The left edge of the main bar was 591 instead of 583 in this run, four pixels from the original in the other direction.

## DefaultUI++ 0.8.5

The reset character profile reports Centered with no changes. This is the source for the new Offhand HUD copy. The setup window and settings opened fully on Mainhand during the earlier DPP window check. The profile was created using the same preview, review and import functions as Offhand's DPP control.

The wide display changed both the row of action bars and the raid anchor. Saving the stance and pet bars as manual moves also caused DPP to keep nine columns. The setup now leaves these two bars under DPP's control, restores their display offsets and uses a top growth point for the full raid grid. A chat holder position change caused repeated layout calculations. Using the existing screen clamp instead stops the alternation. In the problematic copy the observer counted 140 layout events by the second measurement on a single screen. The fixed span on candidate 33 settled at 59–60 FPS with four events after reloading. This describes this test only.

| Move Frames | Player | Main bar | Bar 2 | Meter | Tooltip | Raid |
| --- | --- | --- | --- | --- | --- | --- |
| Original single | 698, 282 | 976, 0 | 985, 82 | 1894, 5 | 2148, 95 | 259, 1012 |
| Maximized single | 706, 285 | 988, 0 | 997, 83 | 1917, 5 | 2173, 96 | 262, 1024 |
| Reloaded span | 676, 300 | 973, 0 | 982, 88 | 1884, 5 | 2153, 100 | 276, 1078 |
| Restored original | 698, 282 | 976, 0 | 985, 82 | 1894, 5 | 2148, 94 | 259, 1012 |
| Restored maximized | 706, 285 | 988, 0 | 997, 83 | 1917, 5 | 2173, 96 | 262, 1024 |

The fresh copy was created on candidate 34. Candidate 36 used the same copy on the span before and after a reload and on both single sizes. The measured game font scale was preserved. All 54 movers stayed inside Mainhand after activation. The largest change beyond three pixels was the variable width of the information strip, which remained exactly centered. The chat frame was 42 pixels from Mainhand's left edge on the span and 39 and 40 pixels after restoration. In an earlier run the editor was correct but actual chat was at x = 1404. The client reduced both clamp insets by the same factor when shrinking. The bridge now releases these scaled insets on return to one display.

See `dpp36` samples 201, 210, 217 and 223. During transition, sample 193 still had Modern selected before accepting the span. Sample 213 still had the spanned row active as WoW resized. Some frames were temporarily outside the new area. After selecting the matching layout, samples 198–203, 206–211 and 214–225 show no visible horizontal overflow in normal play, Blizzard Edit Mode or Move Frames. Allow the window to settle and accept the protected layout change when prompted.

The final cross-suite session is `dpp39`. EllesmereUI's previous recovery record named `Offhand Main - Moonweaver`. On switching to DPP the offer named `Offhand Main - Moonweaver (2)` instead and survived a reload. The observer invoked the visible Restore Saved Layout button in sample 22. The native selection changed from Modern to ID 8. Samples 27 and 36 confirmed the DPP copy before and after another reload. The measured font scale remained 0.64. DPP Setup and Settings were checked visually in separate openings. Both were inside the right display. The first login sample had seven stale positions before the provider finished applying its layout. They were correct in sample 2 and the following two editor checks. These results describe the activated layouts and allow for a transition during loading and resize.

After restoring the original window and accepting Use Modern, samples 53 and 60 measured the same player, meter, bars, chat, raid and tooltip positions as on candidate 36. In sample 60 after a final reload all 54 handles were within three pixels of the original single-screen reference. The native layout list retained the three DaylightUI account rows and two newly generated character rows. In DPP and EllesmereUI the vendor profile names are both `Offhand HUD`. Their Blizzard rows are distinct. No custom alternative preset was applied.

## DaylightUI 3.0.2

The two Offhand copies of DPS/Tank are `DPS/Tank Offhand` for the span and `DPS/Tank Offhand 2` for one display. They use DaylightUI's own account layouts. The original DPS/Tank stays in place. In this run the two copies used native IDs 5 and 6.

The first run exposed a second Blizzard player frame. The corrected bridge preserves the suite's ownership of that frame. The profile can be assigned before Blizzard acknowledges a layout switch. The bridge now verifies the selected slot and the native row before reloading. A separate issue appeared when moving from DPP on Modern to DaylightUI. A pending protected restore named the DPP row. Candidate 37 filters saved restores by suite and offers DaylightUI's own alignment for a known copy on Modern. The test used the real single-screen Apply button and the same popup's accept handler on the span.

The saved Unlock toolbar offset was still relative to the whole client. On candidate 37 the controls were visible but the toolbar started at x = 239 on Mainhand. Candidate 38 remembers where an offset was first observed so a position from one display follows the center of Mainhand. New drags keep their chosen display.

| Unlock | Player | Main bar | Bar 2 | Side bar y | Tooltip | Loot window |
| --- | --- | --- | --- | --- | --- | --- |
| Original single | 926, 310 | 1039, 29 | 1039, 67 | 29 | 2304, 0 | 0, 890 |
| Maximized single | 936, 313 | 1052, 30 | 1052, 68 | 30 | 2332, 0 | 0, 900 |
| Reloaded span | 919, 329 | 1040, 31 | 1040, 71 | 31 | 2320, 0 | 0, 947 |
| Restored original | 926, 310 | 1039, 29 | 1039, 67 | 29 | 2304, 0 | 0, 890 |

The toolbar returned to x = 1519 on Mainhand. Both side bars stayed level with the primary bar. The observer could compare 53 handles on each screen. A 54th handle for `qol.welcome` was intermittent even in the reference. Both the welcome line and the welcome screen had measurable frames inside Mainhand. See `day38` samples 68, 76, 83 and 90. Samples 70 and 71 show the interval while the old layout was active or the change was pending. After the reload, samples 72–84 had no visible horizontal overflow.

## Scope of verification

The installed addon and the local `hud-recovery-39` ZIP matched the comparison tool. The ZIP has SHA-256 `089ED2225E4C59A124E7ED9D10B3175E1217296F59FCC30E2EC52609BB8E9975`. The 287 Lua suites, 18 checker tests, four bridge audit tests and manifest audit passed. Numeric IDs above are observations from this character only.

This is placement QA. The previous backpack and workspace restart receipts require fresh runs for release. In particular the installed OpenMap was 0.8.19.1 and the earlier receipt used 0.8.19.2. Combat, controllers, manually selected alternative presets, a third display and acceptance on other configurations are outside these results.

The final installation has DPP and Offhand enabled. The temporary observer and its live saved data were retired. The initial window configuration was restored and compared by hash. The local test directory retains a pre-test backup and separate per-session measurements, including the earlier comparison runs. No vendor addon files were modified.
