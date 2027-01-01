# Gamepad chat placement on Forever 1.60.1.71619

This targeted QA run used Chattynator 250, Formwise 1.7.0, Offhand Companion 2.1.9-beta.10, the character's 22 enabled addons and one temporary observer. Both 2560 × 1440 displays were tested with Align Gamepad Aim enabled. The 7680 × 1440 client kept Mainhand at x=2560–5120. The workspace began at x=0 on right Mainhand and x=5120 on left Mainhand. The native layout was Gamepad layout 9.

## What changes for the player

The [QA6z investigation](chattynator-gamepad.md) explains why the saved keyboard chat position covers the player in the native Gamepad interface. QA7 offers to move the primary window when that collision remains stable and the entire window fits to the left on Mainhand. The offer waits for existing Offhand dialogs. It checks the current profile, the positions and sizes of both windows, and the available space again before applying a choice.

* **Move chat** adds a temporary screen boundary for that character and placement in Gamepad mode. The saved Chattynator point and dimensions stay in place. The keyboard workspace can still use its own assignment.
* **Keep position** leaves the overlap as it was and suppresses the offer for that character. Use `/ohpadchat fit` to opt in later while the windows overlap. Use `/ohpadchat off` to stop the adjustment.
* A different profile or placement does not inherit the adjustment. Dragging or resizing fitted chat takes priority. A deliberate new placement requires a fresh opt-in.

## Live measurements

The [coordinates](gamepad-qa7.csv) use physical pixels except for anchor offsets and the right inset, which are UI units. The signed horizontal gap is the player's left edge minus chat's right edge. Negative values require a separate check of both rectangles before concluding that they intersect. The observer sampled the prompt and its live buttons using temporary guarded UI bindings. The prompt itself was visually inspected in English.

| Check | Sessions | Observed result |
| --- | --- | --- |
| Saved fit, QA6z on right Mainhand | 4–6 | On entry and first update the gap was −520.07 px. The second update had +15.75 px. |
| Saved fit, QA7 on right Mainhand | 8, 9, 15, 18 | On entry the gap was −520.07 px. The first and second updates both had +15.75 px. |
| Keep position and reload | 10–13 | Both declines preserved the original rectangle. The decision survived reload. No prompt appeared in the settled and manual checks in session 13. |
| Move chat and reload | 14–15 | Chat moved from x=3156.56–3812.76 to 2620.74–3276.94. The player stayed at x=3292.69. |
| Saved fit on left Mainhand | 16–17 | The first update and settled samples had +15.75 px. Chat stayed 60.74 px inside Mainhand on both displays. |
| Single window | 2, 3, 7 | In the 2405 × 1353 client, clearance was +13.53 px on the second update with QA6z and the first with QA7. |

In the three original right-side runs, 130–150 ms separated the first two updates according to the client's precise clock. QA7 restores an approved boundary during session setup when viewport and UI dimensions agree, even if display settling is pending. Chat was clear one update earlier. The initial entering-world sample still saw the original point. Neither callback timestamps nor frame visibility flags show when the client actually displayed those pixels.

## Controller button bounds

In session 14, the original chat rectangle intersected 16 of 32 visible controller action buttons. After approval that count fell to zero. On both displays the player, Formwise bars and Formwise shift icons also cleared all 32. Testing the enclosing action bar alone would count empty space as an overlap. The custom Moonweaver HUD intersected six upper button rectangles before and after moving chat. Its saved position was preserved. Rectangle intersections do not measure how much of an icon is obscured.

## Hands-on checks and cleanup

The observer recorded 33 sessions. The CSV includes timing and event rows. Blank cells mean an observation was unavailable or intentionally skipped. Session 27 has the addon disabled. A profile match denotes a stored approval for that profile, which is inactive in keyboard mode.

* In session 19 the player tested a physical controller and entered and left combat on right Mainhand. The observer recorded four changes of active input and both combat events. The gap was +15.75 px before combat, on exit, two seconds later and at handback. While locked down the observer recorded event names only. There were no recorded errors in that session. Aim accuracy and individual frames during combat were not independently measured.
* Restoring the window gave +13.53 px. The temporary profile cloned from Default did not inherit Default's fit despite identical dimensions. The adjustment could be explicitly enabled on the clone. The desktop tool triggered resize callbacks but did not change the actual dimensions in sessions 21 and 22, with and without the adjustment.
* In session 23 the player resized the fitted clone and dragged its General tab. The temporary inset dropped to zero and the character's fit cleared. The resulting x=139.10, y=107.97 and size 459.70 × 483.31 persisted in sessions 24–26. The initial size had been 563.70 × 566.31. The two manual operations were tested in sequence.
* In sessions 20 and 27 the Chattynator Profiles menu produced an `ADDON_ACTION_FORBIDDEN` warning naming Chattynator and `SetPreferredGamepadInteractTarget()`. The stack passed through Blizzard gamepad navigation and the action bar's `UpdateInteractIcons`. Session 27 disabled only Offhand on this character and confirmed that it was unloaded. The other addons were unchanged. This reproduces the warning independently of Offhand without identifying the first source of taint. No bypass or third-party edits were made. No other sessions recorded BugGrabber errors, and the bridge reported none.
* The original profile was reselected and the clone removed in Chattynator. After re-enabling Offhand the existing restore prompt offered layout 9. Restoring layout 9 and the original fit returned chat to +15.75 px through another reload. Across all eight approved spanned reloads in QA7, the first update and settled gap were +15.75 px. The keyboard workspace reclaimed chat at x=1963.71–2542.94 in sessions 31 and 32. Session 33 restored the original single-window keyboard rectangle at x=615.40, y=18.97, size 563.70 × 566.31.

After closing Forever the only difference in the Chattynator profile data was a width change from 499.9582824707031 to 499.9580078125 UI units. The provider saves dimensions on size changes. The exact step producing the rounding was not isolated. Only this value was restored from backup and all profile data then matched. New message history was retained. The Gamepad world map had a new drag offset, which was preserved as a custom placement.

The temporary observer and its in-game saved data were removed. The original 22 addon selections, Edit Mode rows, keyboard preference 8, Gamepad preference 9, character's Default fit, tracker setting and Companion configuration were verified. Forever closed in keyboard mode with the single window restored and the requested resolution back at 2560 × 1440. Display 1 is Mainhand and Align Gamepad Aim remains enabled.

## Candidate

The [incremental patch](gamepad-qa7.patch) applies to the combined QA6z source. It includes the Chattynator bridge, the regression suite and all 11 locale dictionaries. The matching Forever layout worktree received the same changes. The primary checkout predates the shared bridge services. The private QA7 addon ZIP has SHA-256 `5A8452112F4552C35E4178B60F79E8015A38DF75D18F0727179CE8A4271EC716`.

The combined candidate passed 308 Lua suites, 18 compatibility checker tests, four bridge audit tests, five EllesmereUI anchor tests, both source audits and six-manifest validation. The separate layout worktree passed 302 Lua suites, 18 compatibility checker tests and its bridge audit. Automated coverage includes a stale offer, an intervening profile or anchor change, combat deferral and existing clamp ownership. This targeted check does not certify the full release matrix.

All 297 packaged files outside the three Companion-generated paths matched the local installation. The final checker requires new Forever backpack and workspace restart tests for this exact package. Existing release receipts refer to earlier builds.
