# Forever QA9j and EllesmereUI 10.2.7

29 December 2026 · Forever 1.60.1.71619 · Windows · Companion 2.1.9-beta.10

The dedicated branch `codex/qa9e-forever-consolidated` combines [QA9e](qa9e-release.md), related Forever work and the Beta 56 addon changes for DefaultUI++, Attune and Titan Panel. The QA9e snapshot was checked against the previously tested addon archive. The Beta 56 merge includes commit `58a5948e`. Platform and native Companion development remain separate.

The local addon is 2.1.5-beta.56, candidate `forever-qa9j`, ZIP SHA-256 `3aa8da4b7bece11d36ce5faab91d3cdf967e5068957e5a9883d8c69c567ef7a2`.

## What changed

* The combined QA9f build did not recognize the new runtime version. On right Mainhand without padding, keyboard bars 6–8 centered at the seam (x 2560), the player at 2143 and chat text at 1448. With Offhand disabled the bars also centered at 2560. With padding bar 4 could land outside both displays. QA9g enabled the reviewed 10.2.7 runtime paths. Profile imports retain their separate checks.
* With the UI scale changing from 0.64 to 0.70, the provider set `_chatReanchor` after changing its clamp insets. The trace showed Offhand releasing an otherwise matching chat placement while that flag remained set. The 10.2.7 correction keeps the saved point, size, link, edit and ownership checks. It leaves the flag under provider control.
* In native Gamepad mode, the bridge now projects the recognized Forever Classic bottom link for the unit frames and individually checks the minimap and tracker against their wizard saves and live points. The provider controls bar visibility. The bridge leaves native controller controls, bindings and saved layouts alone.
* With aim off, bar 5 could remain near the center of the HUD. Matching both column saves allows the optional column to follow bar 4. The viewport scales the horizontal edge from height, while UIParent rounds its width independently. A 0.00014 UI-unit discrepancy reproduced the right-only failure in a fixture. QA9i accepted subpixel differences and rejected a 0.02-unit inset in that test. The live right-side centers changed from 5090 and 3932 to 4634 and 4564.
* QA9i still placed the columns next to the old tracker rectangle for several updates. On right Mainhand with aim off, bar 4's left edge was 4705 at update 3 and 4604 at update 10. QA9j uses the tracker's pending destination in the same placement pass.

## Test setup

Two 2560 × 1440 displays. The observer recorded frame bounds and client flags at world entry, loading dismissal, selected UI updates and after settling. Frame coordinates alone cannot establish which updates reached a physical display. The temporary test configuration loaded Offhand and EllesmereUI with Chat, Action Bars, Unit Frames, Forever Essentials, QoL, Bags, Minimap, Quest Tracker and Data Bars. It exposed optional columns and rows for the keyboard pass and used the provider's Gamepad visibility settings. Tests ran out of combat. The target was unselected, so target placement was covered in fixtures. Physical controller input and combat were outside this run.

## QA9j live results

[Settled measurements](qa9j-ellesmere.csv) are horizontal centers in physical pixels relative to the client. A dash indicates a hidden or unavailable element. With aim enabled the game sits at x 2560–5120 in the 7680 × 1440 client regardless of which side holds the workspace. With aim disabled, the 5120 × 1440 client has a seam at x 2560. Each configuration was applied in Companion and reloaded before measurement.

| Mainhand | Align Gamepad Aim | Keyboard bars 4 / 5 | Bars 6–8 | Chat / player in both modes | Native controller / XP |
|---|---|---|---|---|---|
| Right | Off | 4634 / 4564 | 3840 | 2921 / 3423 | 2560 at seam |
| Left | Off | 2074 / 2004 | 1280 | 361 / 862 | 2560 at seam |
| Left | On | 4634 / 4564 | 3840 | 2921 / 3423 | 3840 on Mainhand |
| Right | On | 4634 / 4564 | 3840 | 2921 / 3423 | 3840 on Mainhand |

The default keyboard layouts kept all eight bars, chat, stance buttons, player, minimap and EllesmereUI quest tracker on Mainhand. In Gamepad mode the keyboard bars remained hidden and the tested EllesmereUI elements stayed on Mainhand. No blocked or forbidden actions or bridge errors were recorded at the 14 settled QA9j samples.

[Early update comparison](qa9j-ellesmere-updates.csv) uses left edges, with one keyboard reload per configuration and build. On QA9i, both column positions were still changing after the third sampled update. On QA9j, bar 4 had reached its final left edge by update 2 and bar 5 by update 3 in all four cases. Both held through updates 5, 10, 25 and the settled sample. Early samples still contained initial positions. This check does not rule out a visible startup frame.

With a deliberate custom placement, QA9j retained chat at x 4785 and bar 5 at x 4825 even though the test placements overlapped other UI. Returning to the wizard positions restored x 2921 and 4564. QA9i likewise preserved custom chat and bar 5 with aim off. This was a provider save and reload check. No physical drag was performed.

**Remaining Gamepad limitation.** With alignment off, the native controller and XP bars stayed at x 2560. The left-side tracker overlapped them. The issue also appeared with Offhand disabled on the same unpadded span, including the visible tracker overlap on the left. The right control used the QA9h test setup and the left control used QA9i. Active Blizzard layouts and UI scale could differ after disabling. The controls establish that the seam placement also occurs independently of Offhand. With alignment enabled both controls centered on Mainhand and cleared the tracker. The protected layouts were left intact.

## Verification and cleanup

* The shared knowledge query for Forever 1.60.1.71619 and the EllesmereUI bridge lookup at revision `03bcdc68eaf8c7a4cf7d26109874e986f0a63275` supplied background. The installed provider source, including `EllesmereUIChat.lua`, `EUI_Chat_Position.lua` and the tracker registration, and the live measurements above supplied the behavioral evidence.
* The offline provider audit counted 22 modules, 741 Lua files and 71 point declarations. The unmodified wizard replay covered 11,280 selections over 1,128 spans, including 280 provider fallbacks and 140 stock Healer Hub pet bar overflows. The QA9j bridge replay passed 11,280 selections, 30 custom or override checks and 16 recovery cases. These are simulations.
* The compatibility check passed 310 Lua suites and the Python run passed 110 tests including the checker suite. The bridge audit and addon validation passed. The installed comparison matched the checkout and QA9j package. All 298 static package files matched by hash. Three runtime files are generated locally.
* Forever was closed. The observer and its live saved variables were removed. All 94 backed-up preference, layout and profile files matched the original snapshot along with all 22 enabled addon selections and Companion preferences. The original right Mainhand and enabled aim alignment were restored. QA9j remains installed.
* This is a targeted QA pass. The existing QA9e backpack and workspace restart receipts refer to a different archive. Both require a fresh live run before release. The source inventory remains unchanged so broader provider updates, untested modules, Unlock discard, transfer, replacement and release checks remain visible for review.
