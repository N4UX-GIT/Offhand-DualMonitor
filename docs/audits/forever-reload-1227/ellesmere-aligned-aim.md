# Forever Gamepad UI with Align Gamepad Aim

Tested on Forever 1.60.1.71619 with Companion 2.1.9-beta.10 and EllesmereUI 10.2.5. The baseline was QA6s. The local build is **QA6v**. The [measurements](ellesmere-aligned-aim.csv) contain settled frame positions without message content. The [incremental patch](ellesmere-aligned-aim.patch) applies to the combined QA6s sources. Runtime changes live in the Beta 55 bridge worktree. The older checkout lacks that bridge.

## What the screenshot shows

The native Gamepad interface hides the keyboard micro menu, bag bar and standard main action bar. The empty micro-menu container stays visible. These results matched with the stock client, Offhand alone, EllesmereUI alone and both together. A temporary read-only frame observer was present in all four cases. Its test controls handled reloads, UI style and temporary profile changes.

The Classic profile gives the right gryphon to the bag bar and the left one to its keyboard action bar. With keyboard actions visible, the left gryphon remains after the right one disappears. The XP bar stays centered but the keyboard action bar draws across it. In QA6s the XP container occupied x 3448.9–4231.1 at the bottom of the window. The keyboard bar occupied x 3056.1–3788.9 starting 2 pixels above the bottom. This overlap also occurred with Offhand disabled.

**Local configuration.** In EllesmereUI, Global Settings → Gamepad → Hide Bar When Using Gamepad is enabled for bars 1–8, Stance and Pet in the local Offhand HUD profile. This clears the duplicate controls while keeping chat and the native XP bar. Keyboard mode restores whichever bars were enabled there. The normal visibility of the optional rows is unchanged. The addon does not set these ten flags for other users. People who keep the keyboard main bar visible in Gamepad mode can still see the overlap.

## Live results

Two 2560 × 1440 displays were selected. With aim alignment on, the game occupied x 2560–5120 in a 7680 × 1440 window. Mainhand center was x 3840 in both orientations. Workspace left edge 0 means right Mainhand and 5120 means left Mainhand. Remaining space was padding. Blank metric fields indicate hidden or unavailable data. Offhand metrics were unavailable in controls without Offhand. Coordinates are physical pixels relative to the game window, with heights measured from the bottom.

| Condition | Sessions | Observed result |
| --- | --- | --- |
| QA6s, EllesmereUI only, stock, Offhand only | 17–20 | Menu and bags hidden in all four. Native XP and controller bar centered at 3840. |
| QA6s with all eight rows | 17 | Bar 4 started at 7620.9 and bar 5 at 5182.0. Without Offhand these were 7626 and 5067 at the smaller UI scale. |
| QA6t keyboard transition | 39 | Bar 5 outside Mainhand and bar 4 in the tracker area. |
| QA6u keyboard with Offhand on, off, on | 54–56 | The stance buttons covered the chat corner at span scale .70. At .64 with Offhand off, the text ended at 3082 and stance started at 3175. |
| QA6v Gamepad, keyboard rows hidden | 61 right, 66 left | Visible chat text started at 2638.7 with 101 messages. Controller bar, XP and reticle centered at 3840. |
| QA6v Gamepad, all eight rows enabled | 62 right, 63 and 65 left | All eight inside Mainhand. Bars 4 and 5 started at 5061.0 and 4991.4. |
| QA6v keyboard after style or display changes | 58, 60, 67–69 | Menu and bags visible. Bar 4 ended at 4764.1 before the tracker at 4772.2. The chat panel began at 204.9 above the stance buttons ending at 197.0. Both gryphons were also seen in the right-side keyboard check on QA6u. |
| Deliberate placements | 47, 50, 59, 64 | Custom bar 5 stayed at 4795 on both sides in QA6u and on the left in QA6v. QA6v kept the keyboard chat save of (720, 132) across a right-side reload. Restoring defaults brought back the repairs. |

The test set used EllesmereUI core, Chat, Action Bars, Unit Frames, Forever Essentials and QoL. Optional bars 5–8 were enabled for coverage. A hidden holder can still return bounds outside Mainhand. The comparison checks visibility and effective alpha first.

## Scope of the corrections

The bridge recognizes the sole Classic Bar 4 link to the provider's right strip and lets the provider propagate it. It corrects an unlinked bar 5 only when both saved captures match the original setup width and the live replay matches. It leaves space for a visible tracker. A matching Classic keyboard chat projection also accounts for the input strip below chat and the linked stance row. The bridge does not save these offsets, change controller bindings or edit Blizzard presets. The controls for visibility remain in EllesmereUI.

The source comparison used the installed provider after the exact-build knowledge lookup returned incomplete coverage. See EllesmereUI_LayoutSets.lua lines 858–884, EUI_ActionBars_Visibility.lua lines 156–160 and 299–359, EUI_ActionBars_Chrome.lua lines 137–155 and EUI_ActionBars_Bars.lua lines 580–610. The local anchor audit read 22 modules and 736 Lua files. The combined build passed 307 Lua suites, 18 compatibility checker tests, five anchor tests and four bridge audit tests. The installed-provider simulation passed 11,280 comparisons. These are separate from the live tests.

## Limits and local state

- The built-in Blizzard Gamepad preset was active. The minimap, tracker and buffs still follow the padded window edge there, including with Offhand disabled. No generated controller layout was active. The setup option **Create controller HUD layout** was available. No new server layout was created or tested.
- Early updates can carry old coordinates. In session 62 chat and bar 4 reached the measured positions on update 2 and bar 5 by update 4. In session 67 the keyboard panel and right column were in place by update 5. These are frame readings, not video evidence of which frames reached a monitor.
- The standalone keyboard reference at 2405 × 1353 reported both optional side columns at the same horizontal coordinate. QA6v scopes its new correction to padded spans. Real controller input, combat, other profiles, other builds and the reporter's hardware remain unverified.
- Forever was closed in keyboard mode. Display 1 is Mainhand, Align Gamepad Aim is enabled and the requested windowed resolution is 2560 × 1440. The test observer was removed. The 22 usual addon selections were reinstated, including Chattynator with EllesmereUI disabled. Blizzard layout files matched the baseline. Only the ten approved local Gamepad flags differed in the EllesmereUI profile. The test changes to row visibility and custom positions were removed.
- Installed package `zones-border-layout-qa6v` matched all 291 non-generated addon files. Three Companion-generated files were preserved. ZIP SHA-256 `8C1FDAA07ACA1303DFE5E33444071A695BBD2A15F8CEDEEEFA8AFF42DEBA9461`. This is private QA. No release or Discord message was sent.
