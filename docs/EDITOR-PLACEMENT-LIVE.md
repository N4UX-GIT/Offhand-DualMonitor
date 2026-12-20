# Live editor placement on two landscape monitors

The [Modern preset follow-up](MODERN-PRESET-LIVE.md) covers the later repair of the player position before reload, bar alignment, text scaling and both returns to a maximized window.

Tested 19 December 2026 on Forever 1.60.1.71542 with Companion 2.1.9-beta.9 and Offhand 2.1.5-beta.53. This follows the [display recovery session](DPP-WINDOWS-RECOVERY.md).

## Editor fixes and retest

The [initial findings](#initial-findings) below describe builds 10 and 11. The follow-up used the same right-hand display and maximized window. Local evidence and the frame comparison are in `%LOCALAPPDATA%/OffhandQA/editor-repair-1219`. Each sample records the candidate that actually ran.

### DefaultUI++ 0.8.5

On build 13 I cycled the migrated Centered copy and all nine fitted presets on both sizes. The sequence was play, Blizzard Edit Mode, close, Move Frames, close. The spanned test restarted after a disconnect. The completed sequence is in `dpp13/data.lua`, samples 2–51 and 62–111. Samples 57–61 also check the original Centered profile on the span.

- All 20 fitted cases kept the player and main bar inside their intended display. All 20 revealed target, focus and their two target frames inside the display in Blizzard Edit Mode. Centered kept the player at x = 680 on single and x = 3199 on span, including the corresponding Move Frames handle. The original Centered profile also stayed at 3199 on the span.
- The Focused meter stayed at x = 4468 on the span, including in Move Frames. Compact kept the meter hidden and showed its mover. Across the other 18 cases, the visible meter and mover agreed. The real player tooltip at the default anchor cleared the measured visible bars, unit frames and meter in all 20 play samples.
- The toolbar, cast and raid warning handles stayed on the game display. The spanned raid warning holder started at x = 3352 and its handle at 3353. No repair prompt blocked the sequence. The raid grid resized during editing on some presets, with its handle tracking the grid. The workspace retained the map, chat and whisper controls.
- The bridge lets DPP compute its own mover positions with temporary offsets. This pass covers entering and exiting both editors. It does not verify a saved drag or the contents of a live encounter warning. The earlier recovery session covers wizard calibration, profile creation, individual reloads and the provider label.

### Daylight UI 3.0.2

Build 12 ran both editors on single, span, span after reload and restored single. The player and its handle stayed at x = 3473 on the span. The raid grid began at 2584 and the leader control at 2821. The test panel no longer extended below either client. The test included opening the raid preview and the player position editor, then locking the UI again. See `dui/data.lua` samples 2–8, 10–16, 19–25 and 28–34.

### EllesmereUI 10.2

Build 14 still showed a 117 × 111 px player/target intersection on the maximized window. On the span, the target overlapped Bar 4 by 48 × 122 px and target-of-target covered the player. The player has its own visibility wrapper. The bridge now checks that exact relationship before correcting this combination of saved anchors. It leaves unrelated wrappers and new user placements alone.

On build 15 I measured x = 1188 for the player, 1461 for the target and 1735 for target-of-target in single-screen Blizzard Edit Mode. On the span, the player stayed at x = 2912 and the inset handle began at 2936. The main bar stayed on Mainhand in both editors, including after reload. The raid handle began at 2560. The intentionally parked BuffBar selection no longer accepted input in the samples. These checks used the existing suite profile.

Build 16 adds bounded startup retries because the suite reapplies saved offsets during deferred initialization. In `eui16/data.lua`, samples 1–3 ran in one tick and showed the original clamped positions. Sample 4 was clear, sample 5 caught the second reset, and 6–10 were clear. On the maximized reload sample 12 showed stacking and sample 13 was clear 0.34 seconds later. Timing samples bound when the correction occurred. They do not establish how many frames the user could see. A brief startup overlap remains possible. The single-screen checks used **Use Modern**. Leaving the protected span active can stack the Blizzard menu and bags until the player chooses a suitable layout.

### Blizzard recovery after a suite is disabled

In `blizz15/data.lua`, sample 14 recorded that the saved row was eligible for a refresh but the popup still offered only the ordinary restore. The popup had been built while the resize was in progress. Sample 19 reproduced the stuck player and pet after restoring and reloading.

Build 16 waits for the settled dimensions even when there are no linked layouts. On this character, **Use Modern** on one screen followed by spanning now presented **Restore and refresh**, **Restore Saved Layout** and **Keep Modern**. Choosing the first option backed up the remembered layout and refreshed the positions that Blizzard had regained. Only the third character export changed. A restore without refresh remains available for users who want their existing positions.

| Sample in `blizz/data.lua` | Player x | Player selection x | Main bar x | Result |
| --- | ---: | ---: | ---: | --- |
| 11, maximized Modern | 673 | 696 | 594 | 35 of 35 selections inside |
| 15, combined repair before reload | 1912 | — | 3108 | Reload requested |
| 19, Edit Mode after reload | 3192 | 3216 | 3108 | Only chat in Offhand |
| 24, Edit Mode after second reload | 3192 | 3216 | 3108 | Same 35 selections |

The player can remain in the workspace until the requested reload. Keeping the spanned layout active on one screen can also overlap the menu, bags and bars. The live test explicitly chose Modern and accepted the combined repair. Restoring the starting exports for test isolation means the character may need to accept the same repair on a future switch to the Blizzard HUD.

### Build 16 and evidence boundaries

All four providers ran on `Offhand-v2.1.5-beta.53-hud-recovery-16.zip`, SHA-256 `7778106C284D6AA16D31975AFF86EEDB47785941CD5EEA3CD4EF957C0D916BFC`. EllesmereUI repeated the maximized, span, reloaded span and restored checks in samples 21–25, 29–33, 36–40 and 43–47. The spanned main bar started at 2808 and at 2818 after reload. The player stayed at 2912 in both editors. Chat remained in the workspace.

Daylight repeated its four cycles with matching positions in `dui16/data.lua`. DPP repeated all ten cases at both sizes in `dpp16/data.lua` samples 2–51 and 61–110, plus original Centered on the span at 56–60. All 20 player tooltips were inside the selected display. No repair popup appeared on editor exit. Comparing the pre-run and post-run DPP files showed identical profile assignments and 814 unchanged coordinate records in 103 profiles. That includes all 145 fitted placements. The test copies were isolated from the user's own database.

The comparison file shows selected visible rectangles at each step. Some hidden frames have only a handle. A selection can be inset or padded. The report includes the failed Blizzard restore from build 15 and the intermediate states before the player accepted the repair or reloaded. The native exports and account data are kept outside the repository.

### Returning to one screen on builds 17 and 18

I repeated the Daylight UI sequence with extra measurements for 15 Blizzard frames, including empty containers. The initial window and restored window were both maximized. I chose **Keep Current Layout** on both ends to isolate the effect of changing the window size. For ordinary use, **Use Modern** selects a one-screen Blizzard layout.

On build 17 the top-center widget, alerts and other temporary placements returned to their original anchors. Only the countdown timer still had span coordinates at sample 28 of `dui17/data.lua`. The next reload cleared the error. Forever enumerated the two timer corners in reverse order, so the ownership check missed Offhand's own placement. Build 18 compares both named corners and still yields to a different placement.

| Build 18 samples in `dui18/data.lua` | Client size | Player and handle x | Top-center widget x | Timer bounds |
| --- | --- | ---: | ---: | --- |
| 2–8 before span | 2560 × 1369 | 936 | 1279 | Native corners |
| 10–16 on span | 5120 × 1440 | 3473 | 3839 | Mainhand |
| 19–25 after reload | 5120 × 1440 | 3473 | 3839 | Mainhand |
| 28–35 after restore | 2560 × 1369 | 936 | 1279 | Native corners |

All 15 sets of anchor points matched their starting values before a single-screen reload. I compared the anchor, reference point, UIParent relationship and offsets rounded to 0.01 UI units. I measured the player in both editors and the matching handle in Daylight's Unlock mode and position panel. The raid leader tab stayed at x = 2821 on the span. The empty containers provide placement evidence only. No encounter was triggered.

The protected Blizzard raid-warning frame shows why anchors and drawn bounds need separate checks. Keeping layout 6 retained its two-screen offset. The hidden frame measured x = 2022–2935 after restore, extending beyond the 2560 px window. It returned to x = 1647–2560 on reload, confirmed at samples 38 and 41. It was hidden throughout, including in the editors. There was no false repair popup. Choose **Use Modern** when returning to a single screen, or reload after keeping the span. Offhand leaves the player's explicit choice of a protected layout intact.

### Candidate and local evidence

The installed addon matched `Offhand-v2.1.5-beta.53-hud-recovery-18.zip`, SHA-256 `9F2243CCC8E2FBDC69265BBF24B098054083F6BDFBF49CFB0137F72B5220B9F2`. Comparing the build 16 and 18 archives showed changes only to `Core/HUDTransientFrames.lua` and six candidate manifests. The complete four-provider pass used build 16. The added restore checks used Daylight on builds 17 and 18. Fresh setup and individual DPP imports ran during the earlier recovery session.

The local evidence directory contains `Editor-placements.html` and `Editor-placements.csv` with 32 groups, 163 phases and 1,061 selected visible frame records. The seven records beyond Mainhand belong to the earlier failed Blizzard restore, the pending choice and the state before reload. `Window-anchors.csv` separately records both timer corners and includes hidden frames on builds 17 and 18. Coordinates are in client pixels from the bottom left, with anchor offsets in UI units.

The 282 Lua suites, 18 compatibility tests, four bridge audit tests and bridge audit passed. BugGrabber remained at 114 entries and 2,169 occurrences. I closed the client, verified all three original Blizzard exports and active layout 6, restored 64 files and the original window configuration, then removed the test helper. The Offhand persistence revision advanced to 505 to prevent a stale Companion snapshot from replacing the restored account settings. The separate backpack and workspace restart release checks still require a new run on this package. The installed OpenMap is 0.8.19.1 and the historical workspace check used 0.8.19.2.

## Initial findings

- The right display was Mainhand. Its horizontal range was 2560–5120 px on the 5120 × 1440 client. Offhand occupied the left 2560 px. Single-screen samples used a maximized window with a 2560 × 1369 client. Intermediate window sizes during Restore Window are excluded.
- A temporary local addon recorded actual frame rectangles, effective visibility, editor states and available handles in client pixels from the lower left. A frame counts as inside if all four edges fit within 2 px. A handle and its underlying frame can disagree. Chat, map, full-screen containers and editor backgrounds can legitimately extend beyond Mainhand.
- Each pass opened the actual Blizzard Edit Mode panel with the character's existing preview choices. Each suite was tested separately with its own editor. I closed the editors without dragging or committing new placements. These results cover sampled controls and previews. They do not establish drag, undo, combat or controller behavior.
- The local WoW knowledge index provided background. Installed suite code, the live client and recorded bounds establish the results below. The local session records are in `%LOCALAPPDATA%/OffhandQA/editor-1219` and are excluded from the addon.

## DefaultUI++ 0.8.5

I used the matched Offhand display history and copies of the previously tested DPP profiles. In order, the copies were migrated Centered, Centered, Classic, Bottom, Side, Focused, Compact, Tank, Healer and Damage. Each profile was measured before entering Blizzard Edit Mode, in that mode, after closing it, in DPP Move Frames and after closing it. The ten-profile pass ran on both window sizes for each build. I also tested the original Centered profile. A preliminary run without the corresponding Offhand history is archived separately as `unpaired`. Its offscreen positions are excluded from the matched comparison.

### Blizzard Edit Mode

On `hud-recovery-10`, the player and main bar stayed on the maximized window, but target, focus, target of target and target of focus were outside the window for every fitted copy. The Centered target started at x = 3989. Offhand measured these frames while hidden, then skipped them when applying their new positions. `hud-recovery-11` accepts hidden measurements only for the unit rows that passed the DPP zone and anchor checks. All 40 revealed frames were inside the window on the repeat pass. The fix changes temporary offsets without showing a hidden frame or writing its position into a DPP profile.

### DPP Move Frames

For the original Centered profile on the span, both the player and its handle moved into Offhand. For the fitted profiles on one display, both moved partly or fully outside the client. DPP 0.8.5 computes its handles, drag coordinates and saved offsets from its own full-window zones. Offhand releases temporary projections while Move Frames is active. Changing the outlines alone would misrepresent what DPP saves.

| Test | Play | Blizzard Edit Mode | Move Frames | Closed |
| --- | ---: | ---: | ---: | ---: |
| Original Centered, one screen, build 10 | 680 | 680 | 680 | 680 |
| Fitted Centered, one screen, build 11 | 680 | 680 | **2994** | 680 |
| Original Centered, span, build 11 | 3199 | 3199 | **1919** | 3199 |
| Fitted Centered, span, build 11 | 3199 | 3199 | 3199 | 3199 |

Values are the player frame's left edge in pixels. On the span, all ten fitted player frames, player handles and main bars were inside Mainhand. On one screen, all ten fitted players and main bars were inside before and after editing, and all ten were at least partially outside in Move Frames. For now, edit the original profile on one screen and a separately fitted copy on the span. Opening the editor alone did not permanently move the player.

Remaining differences on the span include the following.

- The Move Frames toolbar spanned x = 1984–3137. Player cast, pet cast and defensive aura handles also crossed the seam on all ten fitted profiles. Some optional controls, including vehicle exit and totem handles, appeared in Offhand. These measurements establish the position of the editor controls only.
- When cycling profiles, Focused and Compact showed the raid grid at x = 280 during Move Frames. Compact's handle was at x = 2840. In separate build 10 checks after reloading each profile, Focused hid the grid and Compact's grid and handle both measured x = 2840.
- Focused's drawn DPS meter moved from x = 4468 to x = 3188 in Move Frames and returned on exit. That shift also occurred after reloading Focused. Compact's meter was hidden. A position inside Mainhand can still differ from the preset.
- To reproduce on build 11, inspect samples 56–61 for the original profile on the span, 62–111 for the fitted sequence on the span and 2–51 for the fitted sequence on the maximized window. The older build's isolated Focused and Compact checks are in samples 111–126.

## EllesmereUI 10.2

I retained the existing setup, reloaded after the suite's cooldown tracking update, then opened Blizzard Edit Mode and EllesmereUI Unlock separately on one screen, on the span, after reloading on the span and after returning to a maximized window.

- The player stayed at x = 2912 on Mainhand. Its inset handle started at x = 2936. Both were inside. The native PlayerFrame was hidden.
- The main bar moved from x = 2808 to x = 1982 in both editors, then recovered. After reload it moved from 2818 to 1992 in both editors and again recovered. The Unlock raid and party handles were at x = 1469. The damage meter crossed the seam in the first editor pass. It was on Mainhand in the post-reload editor pass.
- The focus frame extended below the client in Blizzard Edit Mode. Its bottom edge measured y = −88 on the first span pass and about −62 on one screen. The reminder region crossed the seam in some normal and editor samples.
- The cooldown tracking update changed all three native layout exports on login. Daylight left those same three exports in place. I verified and restored the originals before the Blizzard-only measurements.

## Daylight UI 3.0.2

The cycle included Blizzard Edit Mode, Daylight Unlock, the raid test, the player position editor and locking again. I repeated it before and after reload on the span and on both maximized single-screen visits. The initial automatic samples at login and reload preceded player visibility. The settled manual checks and editor checks showed the following.

- The player and its handle both started at x = 3473 on the span and x = 936 on one screen. The main bar, player editor and raid grid stayed inside. The raid grid began at x = 2584 on the span.
- The leader indicator appeared in Offhand at x = 1541 in the raid test, including after reload. Bank, bag viewer and mirror timer handles crossed the seam. The test panel extended 86 px below the span and 60 px below the single window. The editor and preview were closed at the end of each pass.

## Blizzard UI with all three suites disabled

Modern on the maximized window had all 35 visible selections within bounds. After spanning, I chose **Restore Saved Layout**. The saved layout still reflected prior suite ownership. While **Refresh Mainhand HUD Layout** was offered, the original player and pet selections were in Offhand. I closed Edit Mode, accepted the refresh and reloaded. I then repeated Edit Mode and the reload check.

| Spanned Edit Mode sample | Player | Player selection | Target | Main bar | Selections outside Mainhand |
| --- | ---: | ---: | ---: | ---: | --- |
| 16, restored saved layout | 1912 | 1936 | 2926 | 3108 | Player, pet, chat |
| 23, refreshed and reloaded | 3192 | 3216 | 4206 | 3108 | Chat |
| 28, second reload | 3192 | 3216 | 4206 | 3108 | Chat |

Chat belongs in the workspace. Only the third character layout changed during the refresh. Back on one screen, the original span layout had overlapping bottom bars, bags and menu even though its selection rectangles were inside the window. **Use Modern** removed those measured overlaps. No captured recovery prompt identified RaidWarningFrame in these passes.

## Test boundaries and cleanup

The live pass used OpenMap 0.8.19.1 with DPP. OpenMap and the other HUD suites were disabled for the individual EllesmereUI, Daylight UI and Blizzard passes. The BugGrabber baseline held at 114 entries and 2169 occurrences. Private QA bindings and the capture addon were removed. The three original Blizzard exports matched their starting hashes, layout 6 was selected and the saved game resolution was 2560 × 1369. Restoring the original layout for test isolation means a future switch to Blizzard may again require the refresh. The original addon selection and profiles were restored. Only the Offhand account revision was advanced to prevent the Companion from reapplying the test copy.

The initial editor pass used `Offhand-v2.1.5-beta.53-hud-recovery-11.zip`, SHA-256 `E7C540DB613999B476626C01B023E3C87094169B1C9159BD3A5CB3594A8CFE42`. These editor passes do not renew the independent Forever backpack and workspace restart release checks. They do not repeat every wizard import from the earlier recovery session.
