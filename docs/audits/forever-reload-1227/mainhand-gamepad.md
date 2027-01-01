# Mainhand Gamepad layout and Formwise text on Forever

**Result.** The dedicated character layout fixed the minimap, buffs and quest tracker on both Mainhand displays. QA6w also fixes Formwise 1.7.0's oversized resource text and shift counts following a live resize. The [frame measurements](mainhand-gamepad.csv), [font measurements](formwise.csv) and [QA6v to QA6w patch](formwise.patch) accompany this report.

## How to use the layout

- With the span and Align Gamepad Aim active, switch to the Gamepad interface. The test character returned to **Offhand Pad - Moonweaver** automatically from keyboard mode. If Offhand offers the saved layout, choose **Restore Saved Layout**.
- When returning to one display, choose **Gamepad** in the recovery prompt. While the prompt is open, Forever still uses the previous anchors. In a 2405 × 1353 window the wide layout put the minimap at x 54 over the controller hints. Accepting Gamepad returned it to x 2151.
- QuestTrackerHider was configured to hide the tracker. Its own `/qth toggle` made it visible for measurement. Its original hidden preference was restored after testing.
- The keyboard micro menu, bag slots and backpack button hide when the native Gamepad interface takes over. Keyboard mode brings them back. The native XP bar stayed centered and readable below the controller buttons.

## What changed on Mainhand

Forever 1.60.1.71619 ran with Companion 2.1.9-beta.10, the normal 22 addon selections and a temporary observer. Chattynator and Formwise were active. EllesmereUI was inactive. The earlier [EllesmereUI comparison](ellesmere-aligned-aim.md) covers that separate configuration. Testing used the native Gamepad interface with keyboard and mouse. Physical controller input and combat remain untested.

The two 2560 × 1440 displays used a padded 7680 × 1440 window. The game occupied x 2560–5120 and the workspace started at 0 on right Mainhand or 5120 on left Mainhand. The built-in Gamepad preset placed its right-edge systems at the full window edge. On right Mainhand this put them in padding. With Mainhand on the left they appeared on the workspace.

The existing QA6v generator created a single Gamepad copy using `Mainhand:CreateOrUpdateEditModeLayout()` from preset 3 and reported 44 changes. In the test character's layout list this was ID 9. The saved top-right offsets in UI units were approximately −1950.5 for the minimap, −2205.5 for buffs and −2060.5 for objectives. The same layout worked in both orientations. No runtime repositioning patch was needed for those systems.

| Visible item | Gamepad preset, x | QA6w right, x | QA6w left, x |
| --- | ---: | ---: | ---: |
| Minimap | 7384.03 | 4824.00 | 4824.00 |
| Buff icon | 7286.25 | 4726.22 | 4726.22 |
| Quest tracker | 7332.19 | 4634.34 | 4634.34 |
| XP bar center | 3840 | 3840 | 3840 |
| Controller bar center | 3840 | 3840 | 3840 |
| Reticle center | 3840 | 3840 | 3840 |

Positions are physical pixels from the left of the game window. The first three rows give the left edge. The tracker top was 25.6 pixels below the circular minimap. The XP bar's lower edge was 15.75 pixels above the window bottom. The observer sampled frame visibility, effective alpha, bounds and active layout. Right Mainhand was also checked visually. The desktop capture showed the workspace during left Mainhand tests, so those results use in-client measurements.

## Oversized numbers under the player frame

The two resource bars and shift counters came from Formwise 1.7.0. The size change appeared as the window expanded, before the restore prompt was accepted, and persisted after choosing the new layout. Reloading returned the labels to their configured sizes. Shrinking a freshly reloaded span caused the inverse problem.

| Transition | QA6v resource / shift height | QA6w resource / shift height |
| --- | ---: | ---: |
| Fresh single window | 10 / 14 | 10 / 14 |
| Live expansion, restore prompt open | 26.61 / 37.25 | 10 / 14 |
| Saved Gamepad layout applied | 26.61 / 37.25 | 10 / 14 |
| Live shrink after reloading the span | 3.76 / 5.26 | 10 / 14 |

Formwise's `Bars.lua` caches the font file for the resource values and percentages and combines file and icon size for its shift counters. Those keys survived a change in the client's font heights. The new Formwise bridge registers explicit labels and their configured sizes with Offhand's existing resize handling. It checks the installed version and skips protected labels and inherited resource fonts. The viewport restores a previous height only for a matching binding and a height change consistent with the two reference fonts. Formwise files, saved settings and shared font objects were left alone.

The first QA6w single-to-span test kept all 48 matched labels at the intended heights before a reload. The same held for the reverse transition and a clean expansion to the other display. All 23 QA6w measurement rows had zero deviation to the recorded precision. The counts include alternate clipped labels. The test checked settled rendering and did not measure individual frames during the resize.

## Live sequence and limitations

- QA6v sessions 1–5 covered the baseline, tracker toggle and creation. Sessions 6–9 checked repeated reloads on right and left. Sessions 10–16 checked keyboard switching, the original Gamepad preset with the same addons, a return to the saved layout and the original orientation.
- A fresh client launch confirmed layout persistence. Sessions 17–24 checked the one-display prompt, the return to the saved layout, and the font issue. The initial attempt to click Restore Saved Layout in the padded window left the prompt open. Subsequent checks invoked the visible prompt's accept button through a temporary, guarded test key. This verifies the handler and the resulting layout. Mouse hit testing of the restore button on a padded window remains unconfirmed.
- QA6w sessions 25–26 checked right Mainhand and shrinking the window. Session 27 applied the reversed span while the addon still reported the previous workspace origin. Sessions 28–30 confirmed the updated origin after reload, restored layout 9, verified the tracker while visible and restored its hidden preference. Sessions 31–34 checked the keyboard controls on each side, switching to Gamepad and back, then the final single window. All recorded settled samples reported zero BugGrabber errors.
- **Remaining overlap.** The saved Chattynator 250 window overlapped the player frame and part of the controller UI. Sessions 13 and 14 measured identical chat and player bounds on the dedicated layout and the built-in preset. The chat anchor matched the original saved offset. The test preserved this custom placement.

## Build and cleanup

The combined QA6w candidate passed 307 Lua suites, 18 compatibility checker tests, the bridge and EllesmereUI audits and six-manifest validation. The Beta 55 development worktree passed its separate 303 Lua suites and 18 checker tests. The patch applies to the combined QA6v source. This checkout's older runtime lacks the matching resize service.

QA6w remains installed. All 297 package files outside the three Companion-generated paths matched the private ZIP. SHA-256 was `44C2265E60727D5B651BCA0D71CDDFDD2ABBCB50621B2BC9BD7A57EC51468CA5`. The original account layout file and existing character layout rows were preserved. The character file gained one Gamepad row and its selection. Keyboard preference 8 remains separate. The client was closed unspanned in keyboard mode with Display 1 selected for Mainhand, Align Gamepad Aim enabled and the requested 2560 × 1440 window setting restored. The observer, temporary bindings and its live saved data were removed. The original addon list and QuestTrackerHider file matched their backups. This was a targeted live test of a private build.
