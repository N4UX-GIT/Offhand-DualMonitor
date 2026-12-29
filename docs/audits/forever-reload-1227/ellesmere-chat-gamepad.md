# Forever Gamepad chat and optional action bars

**QA6s reproduced and corrected one cause of missing chat on Mainhand.** On the test profile, EllesmereUI 10.2.5 continued drawing messages on the workspace when Forever used its native Gamepad UI. The private candidate moves the recognized default chat above the controller actions, keeps the default durability warning clear of its tabs and centers optional bars 6–8 on Mainhand. QA5 was restored after testing.

[120 live samples](ellesmere-chat-gamepad.csv) · [Incremental patch against QA6p](ellesmere-chat-gamepad.patch) · [Earlier bar tests and patch chain](ellesmere-bars678.md)

## What the Discord report establishes

The player used Gamepad UI and found chat again after disabling Chat in EllesmereUI. We do not have their preset, exact versions, display layout, fade rules, controller addon list or frame positions. We tested the comparable condition by disabling the Chat module and reloading. The exact in-settings interaction and the player's outcome still need confirmation.

In the local reproduction, switching off EllesmereUI Chat exposed Blizzard's text layer near the far left of the combined window. That is still the workspace with right Mainhand. Disabling Offhand by itself also left EllesmereUI chat on the left. Offhand skipped the correction for the entire native controller interface. The evidence supports a missing placement correction, with no indication that Offhand erased messages.

**Practical workaround for the current build.** Keep EllesmereUI Chat disabled if that already restored chat, or use EllesmereUI Unlock to place Main Chat deliberately in the desired area. Check both displays with workspace panels closed. If it persists, collect the client and addon versions, preset, Mainhand side, whether Align Gamepad Aim or another controller addon is active, and `/offhand diag chat` with Chat enabled. Redact private chat and account data before sharing. A single-window failure or a panel hidden by a visibility rule needs separate diagnosis.

## Live comparison

Forever 1.60.1.71619, Companion 2.1.9-beta.10, two 2560 × 1440 displays in a 5120 × 1440 window. The seam is x=2560. The single-window client area measured 2405 × 1353. Effective UI scale was 0.64 single and 0.70 spanned. Align Gamepad Aim stayed off. The isolated set used EllesmereUI core, Action Bars, Unit Frames, Chat, Forever Essentials and QoL, alongside Offhand and a temporary measurement addon. Chat and Offhand were switched independently. The controls retained the other modules.

| Session | Native Gamepad UI unless marked | Message left edge | Center of each row 6–8 | Warning center |
|---|---|---:|---:|---:|
| 6 | QA6p, right | 1165.8 | 2560.5 | — |
| 7 | Offhand off, Chat on | 1286.0 | 2560 | — |
| 8 | Both off | 66.0¹ | 2560 | — |
| 9 | QA6p, Chat off | 72.2¹ | 2560.5 | — |
| 13 | QA6p, single window | 22.5 | 1202.5 | — |
| 17 | QA6q, right | 2638.8 | 2560.5 | — |
| 23 | QA6r, right | 2638.8 | 2560.5 | 3840 |
| 29 | QA6s, first right span, keyboard | 2639.3 | 3840 | 3840 |
| 30–31 | QA6s, right including reload | 2638.8 | 3840.5 | 3840 |
| 32–33 | QA6s, left including reload | 78.8 | 1280.5 | 1280 |
| 34 | QA6s, left with custom chat on right | 3222.8 | 1280.5 | 1280 |
| 35 | Offhand off, Chat on | 1286.0 | 2560 | 2560 |
| 36 | QA6s re-enabled, left | 78.8 | 1280.5 | 1280 |
| 37 | QA6s, left keyboard | 78.4 | 1280.5 | 1280 |
| 38 | QA6s, right keyboard | 2638.4 | 3840.5 | 3840 |
| 39 / 41 | QA6s, right before and after Chat toggle | 2638.8 | 3840.5 | 3840 |
| 40 | QA6s, Chat off | 72.2¹ | 3840.5 | 3840 |
| 42 | QA6s, single window after reload | 22.5 | 1202.5 | 1202.5 |

¹ With the Chat module off this is ChatFrame1's edge. Other rows use EllesmereUI's actual scrolling message frame. A dash means the observer had no measurement. The CSV uses physical coordinates from the combined window's lower-left corner. `mainhand=off` means Offhand was disabled. `x` and `y` are provider offsets in UI units. The export excludes message contents, account names and raw saved variables.

- **Chat visibility.** Session 6 had 102 messages at full opacity in a 564.4 × 149.6 area on the left display, with the map closed. The replacement panel reduced opacity to 0.6 at idle on this profile. On right Mainhand in QA6s the rendered text started at (2638.8, 881.3). Direct visual inspection showed the tabs, text, input area, controller hints, three rows of twelve slots and separate durability notice. Left-side checks used measured frame bounds and message counts.
- **Custom placement.** On left Mainhand, the provider's registered save callback wrote CENTER (720, 132) in the disposable profile. The text stayed at (3222.8, 814.3) on the right through reload. Returning the exact wizard save (−847, −379) restored the left placement. The bridge makes no profile saves. Session 41 returned to the single-window position before reload. Session 43 ended with keyboard UI active.
- **First span.** In session 3 the old profile placed all three bars at 2560 before reload. QA6q, QA6r and QA6s placed them at 3840 immediately after the first resize, before reload. The map was visible in the earlier session and closed in session 29. The separate regression fixture isolates the grid mismatch with all other inputs held fixed.
- **First update.** The first update still measured the seam while Offhand flagged a display transition. In the seven QA6s spanned default Gamepad sessions with Chat and Offhand active, both chat and the rows matched Mainhand at updates 2–5, 10, 25 and the settled sample. The observer cannot tell whether the first update reached the monitor. It does not establish a flicker duration.

## Implementation and evidence

The knowledge query for this exact build returned unknown. The shared knowledge project now records the source and live findings. The [Forever input style setting](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_SettingsDefinitions_Shared/Gamepad.lua#L275-L292) distinguishes switching the native interface from attaching a gamepad. The [native chat initializer](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua#L166-L172) hides the button strip. The replacement module handles its own rendering.

- Installed `EllesmereUIChat_Engine.lua` (103, 345) suppresses the original text layer and renders through its own message frame. `EllesmereUIChat.lua` (1360–1384) positions the detached panel. `EUI_Chat_Init.lua` (1266–1327) registers the main chat mover. `EUI_Chat_Position.lua` (410–468) can reapply the saved point. `EllesmereUI_SetupWizard_Layout.lua` (367–374, 645–648) supplies the exact rounding rule.
- The new native path requires the reviewed core and Chat versions, the registered frame, paired wizard corners, matching rounded save and live center, sufficient space and no custom size or links. The existing panel callback keeps text aligned on a provider reapply. Other controller owners, combat, editing, active overrides and unapplied geometry remain guarded. The path does not enable general keyboard HUD recovery in Gamepad UI.
- The first-resize check corroborates the older physical pixel grid using three saved centers and an independent fractional MainBar position. In this example the previous 1369-pixel grid explains offsets of −25, −83 and −140 pixels, although the live grid already reported 1440. The single-row acceptance tolerance is unchanged. A deliberate save rounded to exactly the same data as a capture remains ambiguous.
- QA6q exposed the separate QoL warning crossing the tabs. QA6r corrected that warning, but the native bars used different anchors. A protected diagnostic call to GetDefaultAnchor for the parked rows failed inside Blizzard TableUtil. QA6s avoids that call on Gamepad UI. It requires the observed hidden TOPLEFT placeholders with zero offsets, the same scale, the expected height and valid provider captures. It moves the independent EllesmereUI holders only. The native controller bar and other linked HUD groups remain under their original owners and can still straddle the seam with Align Gamepad Aim off.

## Verification and cleanup

Runtime edits and regression tests are in the Beta 55 worktree. The older checkout lacks the same bridge implementation and carries this report and the incremental patch. The private combined QA6s build was constructed from QA6p with the two changed bridge files and three focused test files. Before staging, QA6s differed from QA6r in Layout.lua and the candidate manifests. Installed comparison passed after staging. The candidate SHA-256 is `FB4595F8E31774082937E003B6BFE283DA7AF0250BD0F1515BEAA794E281F69A`.

- Combined build passed 306 Lua suites, 18 checker tests, five anchor tests, four bridge audit tests, the 22-module audit of 736 installed Lua files and manifest validation. Beta 55 passed 302 Lua suites and 18 checker tests. The older checkout passed 268 Lua suites and 17 checker tests.
- The offline replay passed 11,280 comparisons, 30 custom or override checks and 16 setup and recovery checks. The knowledge compatibility scan still marks broader EllesmereUI source review partial. This focused pass supplies no release receipt. Physical controller input, combat transitions, Align Gamepad Aim on, unrelated presets, detached tabs, visibility rules and the reporter's configuration remain unverified.
- Forever was closed and the observer removed. All 294 QA5 runtime and manifest files and all 94 backed-up settings matched. The 22 enabled selections, layouts, profiles and original Companion preferences were restored with Display 1 on the right. Windows monitor settings were unchanged. The shared desktop reservation was released.
