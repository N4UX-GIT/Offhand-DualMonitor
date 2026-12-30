# Detached chat and interaction checks on visual QA10e

On 30 December 2026 both secondary chat windows matched their original settled positions after a UI reload and a full client restart. Escape, docked backgrounds and explicit closure behaved correctly with Prat and with native chat. No reproducible Offhand regression was found. This supplements the [earlier release pass](visual-qa10e-release-check.md) for the same private ZIP.

## Live test setup

* Windows, English keyboard UI, Forever 1.60.1.71619, one isolated character on the same two 2560 × 1440 displays with right Mainhand. Companion 2.1.9-beta.10 spanned the game at character selection.
* Offhand 2.1.5-beta.56, runtime `aaf0129d`, candidate `visual-qa10e-release-check`. Add-on ZIP SHA-256 `1bec3db45e5904a55f055a359c1a184c5dc86bb4c9a08590927837adaae15896`. Companion EXE SHA-256 `c94144b4c7589963da98ac64f26a20ada904789ab360c097556af4cd060ceee4`.
* The original installation differed in ExpandedMap, locales, Controls, Onboarding, Options, SetupVisuals, Wizard and manifests. Staged all 305 files and matched each byte before launch. The fresh package and installation check passed, including OpenMap v0.8.19.2. Only topology, coverage and Forever state changed after running.
* The character started with Chattynator 251 enabled and Prat 3.9.117 disabled. Temporarily turned off Chattynator and its Undo/Redo extension. Staged two unused native chat slots with no subscribed channels. The observer used Blizzard's chat functions to place the detached windows and trigger the normal save hooks. The position fixture did not exercise creating a Guild tab or undocking one from the main dock.
* [218 samples](visual-qa10e-interactions.csv) cover 184 with the candidate and 34 with Offhand unloaded. Timings are local client times. Rectangles give left, bottom, width and height in physical client pixels. A dash denotes an unavailable value or hidden rectangle. West and east correspond to native slots 5 and 6. The Native columns are the shown bits from GetChatWindowInfo. The Escape columns count entries in UISpecialFrames. The bag column tracks Baganator single view only. The observer recorded no names or chat messages.

## Chat observations

| Check | Result |
| --- | --- |
| Opposite screens | Both panes measured 564.38 × 157.50. West was at (537.60, 748.80) on Offhand and east was at (3507.20, 864.00) on Mainhand. The baseline at 16:58:51 and settled sample at 16:59:19 after reload matched, including the tabs. |
| Full restart | Exited process 24256 after measuring at 17:00:40. Relaunched via Battle.net as 46772, spanned and checked both frames at 17:02:53 before pane input. Both rectangles and saved sides matched. Unloading Prat preserved them at 17:03:25. Early loading samples can differ before settlement. |
| Escape and backgrounds | With Prat and again without it, switching General and Combat Log left only the selected tab's background visible. Opening and closing the Game Menu kept the secondary chat panes in place. Neither secondary frame was registered as an Escape-close frame at the settled checkpoints. |
| Minimize and restore | With Prat and with native chat, Escape preserved the minimized window. Reload brought back the full pane at 16:59:48 and 17:04:46. The same happened with both Offhand and Prat unloaded at 17:06:12. The native shown flag remained set while minimized. After re-enabling Prat and Offhand, clicking minimize at 17:06:34, using Escape and clicking maximize restored the same workspace rectangle at 17:06:43. |
| Explicit close | With Prat unloaded, closing east through FCF_Close cleared the saved position. It remained closed at 17:04:01 after reload. With Prat loaded, the tab menu's Close Window cleared west at 17:07:03. Both stayed closed through Escape and reload at 17:07:22. |
| Drag travel | In sessions 4, 5 and 9 the desktop input generated drag start and stop events on the unlocked tab. The message rectangle did not travel even with Offhand and Prat unloaded. Physical dragging is still unverified. |

There were zero current-session BugGrabber errors, blocked or forbidden actions or failed observer samples. Offhand reported zero resilience issues while loaded. The control sessions ran with Offhand, Chattynator, Prat and Baganator unloaded. No combat occurred.

## Interaction diagnostics and limits

* Used `/offhand diag gamepad capture`, toggled the backpack and map with the keyboard, then read `/offhand diag gamepad`. The client reported zero connected controllers. With Baganator 879 and Syndicator 296 the independent observer saw the backpack and map open and close. The gamepad trace lists only Blizzard bag roots, as documented in [compatibility](../../COMPATIBILITY.md). Repeated with Baganator disabled. The trace then reported ContainerFrameCombinedBags with the map both open and closed and cleared it after B.
* `/offhand diag merchant capture` and `/offhand diag merchant` correctly reported a hidden merchant at the beginning and end of an idle trace. No merchant or bank session, purchase, item operation, travel or combat was initiated.
* The 314 Lua suites, 18 compatibility checker tests and bridge audit passed. Repeated 19 focused simulations including Baganator vendor auto-open, merchant focus and close routing, bank placement, protected frame handling, controller Back and combat transitions. Mocked scenarios cannot verify a real NPC, hardware events or live lockdown.
* The shared knowledge search identified earlier Chattynator measurements and lacked a direct FCF_UnDockFrame hit. The local Blizzard UI reference at d3c9f5a2632e742b0314bd01ac547abf30d4b8f5, FloatingChatFrame.lua and its XML were used to interpret the native actions. Observations above are from the running client. Offline provider planning flagged incomplete source reviews for EllesmereUI, Spoken, Lore Forever and Questie. None was active in the chat test.
* Removed the observer, restored the prior add-on selection, chat cache, user settings and installation, and reopened the Store Companion. All 713 original files matched by hash and the screenshot inventory matched. No publication.

## Remaining attended checks

| Requires a person | What to verify |
| --- | --- |
| Combat | Open workspace panels out of combat, then check protected prompts, native bindings and deferred updates on entering and leaving combat. Record blocked actions and recovery. |
| Physical controller | Compare actual Back, stick tilt and click, focus, free-look hover and item or pin tooltips before and after map and bag use. Capture the gamepad trace while reproducing. |
| Merchant and bank | With Baganator visible on Offhand and keep-open enabled, check B and Escape before, during and after each NPC interaction. Check the native focus return, bag position and absence of flicker. Separate item actions require their own test. |
| Chat | Physically drag a detached tab, verify actual travel and saved placement and repeat on the affected user's Guild setup. |

The original release limits for other display pairs, character switches, provider versions, MoveAny, raid roster changes and quest pane width remain. This result applies to the exact private ZIP above.
