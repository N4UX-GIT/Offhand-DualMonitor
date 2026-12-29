# Forever Mainhand recovery after a profile restore

On 27 December 2026, the QA5 test build corrected a **120-pixel shift** when Blizzard retained a generated Mainhand layout and Offhand had no corresponding scale record. Recovery uses the live layout without saving a new row, making it the preferred layout or changing chat.

## What players see

The Blizzard player and target frames sit on opposite sides of the game monitor's center, aligned with the bottom action bar. They have different spacing at different HUD scales. On a matching span, restoring older settings or losing the layout record no longer leaves the group shifted after login or `/reload`. If the layout was already correct, users need no refresh for this recovery.

A separate redraw remains visible. In three normal reloads, the first returning player frame already had the correct border and name position. The portrait and colored bars appeared about 71–85 ms later. These observations measure the player frame only. No target was selected. The target frame's center was read directly even while hidden.

## Why the group moved

A 5120 × 1440 client with Mainhand on the right needs a physical translation of 1280 pixels. Saving at the 0.64 native scale uses 1066.67 UI units. Offhand's 0.70 scale needs 975.24 units. Without the matching record, the native translation displayed as 1400 pixels. The previous [scale test](mainhand-scale.md) encountered this when the preferences were restored before the temporary layout was removed.

Recovery requires a character-specific Mainhand name and the original Modern player, target and micro menu offsets translated by the expected native distance. It verifies the main bar is still snapped to that menu. Matching includes Blizzard's one-decimal serialization. The first attempt rejected a valid row because the Modern preset supplied a `bottomBarOffsetX` hint that Blizzard omitted on save. The check now compares the attachment points and offsets. The stricter comparison remains on the two unit frames and menu.

All eight diagnostic attempts during a reload took place while a display change was pending. A pending scale event can now use the span when the physical dimensions, Companion plan, UI aspect ratio and current Mainhand rectangle agree. An unconfirmed span gets a single deferred check at the end of the display update. A newer display generation cancels stale work. The recovery path still skips conflicting records, custom saved positions, controller layouts, active editing, combat and replacement frame owners.

## Live observations

Forever 1.60.1.71619 ran with Companion 2.1.9-beta.9 and a QA5 Beta 55 candidate on 27 December 2026. Both launches started on Display 1 at 96 DPI with the 2560 × 1440 window setting, 2405 × 1353 drawable and 100% render scale. After spanning, the game occupied the right half of the 5120 × 1440 client. All x positions below are physical pixels from the left edge of that client, rounded independently. The expected midpoint is 3840.

| Stage | Player | Target | Midpoint | Micro menu |
| --- | ---: | ---: | ---: | ---: |
| Create and refresh temporary slot 9 with record | 3294 | 4386 | 3840 | 3993 |
| First attempt, no active or preferred record, reload | 3414 | 4506 | 3960 | 4113 |
| Corrected recovery, no records, reload | 3294 | 4386 | 3840 | 3993 |
| Final candidate, no records, reload | 3294 | 4386 | 3840 | 3993 |
| Stock reload, slot 9 | 3341 | 4339 | 3840 | Unmeasured |
| Final candidate, fresh login, slot 9 active and 8 preferred | 3294 | 4386 | 3840 | 3993 |
| Final candidate, same preferences, reload | 3294 | 4386 | 3840 | 3993 |
| Original slot 7 active and 8 preferred after cleanup | 3294 | 4386 | 3840 | 3993 |

A temporary panel called the normal Create and Refresh paths with the original five rows still present. The test cleared the character's main layout, per-mode records and preferred name and ID in the test session. The active serialized offsets were 766.67 and 1366.67 at height 250. The first recovery attempt exposed the missing preset hint and pending display event. The corrected version passed, then the final version added the guarded deferred check. Both ran without an active or preferred record. Only the initial candidate was used to generate the layout in this run. The final version was tested on the existing generated row.

For the stock comparison, all 19 third-party selections were disabled while retaining the three Blizzard modules. The temporary layout stayed selected. After an additional stock-only reload, Blizzard's `/dump` showed slot 9, UIParent width 4266.7, centers 2784.0 and 3616.0 and effective scales 0.64 for UIParent and both frames. For the second launch, the original settings and all 22 selections were restored while retaining temporary Blizzard slot 9. The normal diagnostic counted 18 loaded third-party components. The preferences named slot 8. The client loaded slot 9 with rounded offsets 766.7 and 1366.7. Recovery used these without adopting the layout.

The three corrected normal reloads had a median sample interval of 8.5 ms. For each, the player name was at the expected position on the first visible sample, with no return to the displaced position across 1,021, 1,007 and 1,000 post-load samples respectively. The first filled samples appeared 74.7, 70.6 and 84.8 ms after the first player frame. These intervals describe the captures. They cannot rule out a change between samples. The fresh login also returned at the expected position.

## Build, checks and restoration

The shared knowledge index had no build-specific declaration for `C_EditMode.GetLayouts`. The installed code and direct client readbacks supplied the evidence here. The development checkout and installed QA5 differ. Live tests used an isolated QA5 port with temporary controls appended to `Core/MainhandEditMode.lua`. The final QA5 source file had SHA-256 prefix `eb1823077024` before instrumentation and `7efdaeccb6d9` with the controls. The development checkout was tested in simulation. Its 268 Lua suites and 17 checker tests passed, as did 302 Lua suites and 18 checker tests for QA5. Backpack and workspace release checks still need separate live runs. Manual spans, reversed monitors, a visible target, replacement suites and combat were outside this live pass.

Cleanup reselected native slot 7 and removed only slot 9. Slot 8 remained preferred. After client exit, both native cache files matched the backups before file restoration. All 294 installed QA5 source files, 33 protected settings files and 22 addon selections matched after restoration. BugGrabber recorded no new errors. The game was closed and Companion and Battle.net remained open.
