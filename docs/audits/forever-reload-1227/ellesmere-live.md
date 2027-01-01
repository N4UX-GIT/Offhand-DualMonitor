# EllesmereUI defaults on both Mainhand displays

28 December 2026 · Forever 1.60.1.71619 · EllesmereUI 10.2.5 · Companion 2.1.9-beta.10 · Offhand Beta 55

**QA6j placed all eight tested anchors within half a physical pixel of the gameplay center in all 11 spanned preview samples.** The first update could still report seam coordinates during a display change. On both sides the six persistent anchors were correct by update two in every reload where that update was sampled. QA5 and the user's settings were restored after the test.

[Measurements](ellesmere-live.csv) · [Incremental QA6h to QA6j patch](ellesmere-live.patch) · [Source audit and QA6h baseline](ellesmere-audit.md)

The subsequent [QA6p test with bars 6–8 enabled](ellesmere-bars678.md) distinguishes the retained Blizzard captures from custom placements. The hidden bar observations below describe QA6j.

## What the client showed

The game used two 2560 × 1440 displays, with the workspace on the opposite side from Mainhand. These are horizontal centers in physical pixels from the left edge of the window. The seam was at 2560. The disabled controls used the client's 0.64 UI scale. The enabled span used 0.70. Compare placements relative to the window center across these controls, rather than widget size.

| Anchor | QA6h left / right | QA6j left / right | Coverage |
| --- | --- | --- | --- |
| Active Stance | 1280.5 / 3840.5 | 1280.5 / 3840.5 | Hidden frame |
| Bobber Indicator | 2560.5 / 2560.5 | 1280.5 / 3840.5 | Hidden frame |
| Junk Items | 1280.5 / 3840.5 | 1280.5 / 3840.5 | Visible window |
| Waypoint Arrow | 2560 / 2560 | 1280 / 3840 | Visible holder, artwork depends on navigation |
| Level Up | 2560 / 2560 | 1280 / 3840 | Provider preview, including repeat |
| Copy Chat | 2560 / 2560 | 1280 / 3840 | Visible dialog and editor |
| Custom XP | 2560 / 2560 | 1280 / 3840 | Visible bar |
| Custom reputation | 2560 / 2560 | 1280 / 3840 | Hidden bar |

**Control and recovery.** Disabling Offhand while spanned and reloading put all eight anchors within 0.5 px of the seam on both orientations. Re-enabling recovered the selected side. The original EllesmereUI defaults use the full window center. Offhand's previous bridge missed two rounded positions and lacked handling for four more frames.

**User choices.** On each side the test saved six independent positions through the registered EllesmereUI elements. The four optional widgets and both progress bars stayed at x=3039.5–3137.5 even when those choices placed them in the workspace. Clearing the saves restored the selected side. Default measurements showed no new position saves. The automatic checks also cover explicit saves identical to the current point, links and fallback targets.

**Other bars and units.** The visible main bar, bars 2–4, stance bar, menu, bags and queue holder stayed inside Mainhand once settled. The player and hidden target centers were 862.5 and 1695.5 on the left, 3422.5 and 4255.5 on the right. The pair's midpoint was 1 px left of the gameplay center. The pet bar was hidden. Bars 5–8 were hidden with saved placements. Bars 6–8 retained their saved seam coordinates. They were left alone. A user enabling those saved bars may need to reposition them. This run did not test enabling them.

**Chat.** The copy dialog and its scrolling editor shared the same center. The editor had focus in the settled samples. Pressing Escape closed it and released focus on each side. The separate URL prompt followed the cursor, including when the cursor was in the workspace. Its own Escape handler closed the test prompt. No message was sent or URL opened. Pointer clicks and text selection inside the editor remain unverified.

**Restore Window.** The original 2560 × 1440 windowed setting produced a 2405 × 1353 drawable area at scale 0.64. On a fresh launch, immediately after restoring from right Mainhand, and after a single-display reload, all eight centers measured 1202.5–1203.0. The single-display control used the same temporary modules.

## Cause and changes

1. The 10.2.5 provider rounded the anonymous bobber point to (0.38, −180.19) and the waypoint holder to (0, 220.19) at 70%. The 0.01 UI-unit comparison missed both. The bridge now allows half a physical pixel of rounding for verified provider defaults. It retains the original coordinates and checks ownership before release.
2. The level-up animation and chat host place their dialogs when shown. The bridge observes the reviewed callbacks, checks the actual frame shape and moves the dialog while leaving its parent, text and keyboard handling alone. The progress bars are handled separately when EllesmereUI replaces Blizzard data bars. Blizzard Edit Mode owns Encounter Bar. The Forever provider excludes Extra Action Button and House Favor. No matching holders appeared in the client.
3. QA6i still reported seam positions at update 10 and correct positions by update 25. QA6j starts checking independently of MainBar and checks again after provider position replay and data bar registration. A diagnostic run recorded a pending geometry transition at update one. The bridge waits until the dimensions are safe. All seven QA6j spanned reloads sampled at update two had the six persistent anchors in place by then. The observer measured addon updates, so it cannot rule out a visible first-frame flash or measure its duration.

## Evidence and limits

The live run used a temporary observer, Offhand, EllesmereUI core, Forever Essentials, QoL, Chat, Action Bars and Unit Frames. The observer collected frame rectangles, effective scale, visibility, ownership, focus and selected saved-position flags. The CSV contains selected measurements from QA6h, QA6i and QA6j. In the `visible` column, numbers 1–8 correspond to the eight table rows in order. A blank coordinate means the holder had no measured bounds. The `mainhand` column on CONTROL rows records the selected Companion side. A session can include multiple previews or a transition to a single display.

The live controls did not exercise combat, real fishing, stance changes, navigation, a level gain, reputation tracking, manual Unlock dragging, a full replacement suite or other provider versions. The installed-source check covered 22 modules and 736 Lua files. Position replay with simulated frames passed 11,280 cases, 30 custom or override checks and 16 span-created cases. The combined candidate passed 304 Lua suites, 18 compatibility tests, 4 bridge audit tests, 5 anchor audit tests and validation of 6 manifests. The separate Beta 55 worktree passed 300 Lua suites. These checks supplement the live measurements.

The implementation is in the Beta 55 worktree `Offhand-forever-ellesmere-1025`. The older development tree contains this report and the patch. Apply it after [the QA6g to QA6h patch](ellesmere-audit.patch). Forward and reverse application were checked against the combined sources. The private QA6j package SHA-256 was `9B4E9BFC4A17AF1B9436FC0E9FC11ACC5A437F516C8BB414E50C9B9A8352C1DB`. This is a focused QA pass. No release or release receipt was produced.

Forever was closed after the last reload. All 294 QA5 Lua, XML and manifest files and 94 backed-up preferences matched their pre-test hashes. These include Edit Mode layouts, EllesmereUI profiles, game configuration and addon selections. The original 22 enabled selections, Display 1 primary on the right, Display 2 workspace and Companion configuration were restored. The temporary observer and its saved variables were removed. Windows monitor settings were unchanged.
