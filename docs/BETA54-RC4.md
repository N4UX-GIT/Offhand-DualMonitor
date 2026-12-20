# Offhand 2.1.5 Beta 54 RC4

20 December 2026 · Forever 1.60.1.71542 · Companion 2.1.9-beta.9

Both [Forever release checks](COMPATIBILITY.md#forever-release-pass) passed on the same character and two 2560 × 1440 landscape displays. Mainhand was on the right, starting at x = 2560. All rectangles below use physical pixels from the lower left of the 5120 × 1440 window. The game used the Blizzard HUD and automatic redirection. The other HUD and monitor comparisons in [earlier testing](BETA54-RC.md) apply to those earlier builds.

- Addon ZIP SHA-256 `13c08fae1694bd123842e86eab10aab0b3374bef08472de2a58b4a4a60e43d88`
- Companion SHA-256 `71abb17940c44bbee407bb6aa3b58f26e5b53b49272996d9ff936786bdf38329`
- Tested source snapshot `8c176e48912a445d73001a936f032e5ad809eeb7`

## Group and loot prompts

The [community review](COMMUNITY-REVIEW-2026-12-20.md#group-and-loot-prompts-above-mainhand-during-combat) records the portrait replay, the eligible dialogs and the remaining live test. RC4 redirects eligible invitation, join request, role selection and loot confirmation dialogs during combat. Blizzard retains control of the responses. A rejected placement on one root no longer stops other roots from being checked.

A private helper opened a neutral Blizzard static popup outside combat. In both clients, it measured (2368, 1190) on show and (3648, 1190) after placement, size 384 × 88. Its center moved from the seam to x = 3840. The first settled sample was at 18:02:14 and the second at 18:09:38 with all five workspace windows open. These samples measure settled placement only. They do not exclude a transient first frame at the seam.

The portrait cases used Blizzard's stack logic with simulated combat and frame permissions. Real in-combat response buttons, taint, blocked actions, protected roots and the reporter's setup still need confirmation. No invitation, group response or item use was automated.

## Backpack handoff

Blizzard combined bags were open at (2030, 14), 516 × 416 at 18:02:28. After enabling Baganator 876 with Syndicator 296 and reloading, Baganator alone was visible at (2022, 14), 523 × 574 before the first bag key. With keep-open enabled, B left the bag there. The close button hid it. It remained closed after reload at 18:03:18. B reopened it at (2037, 26), 523 × 574 at 18:03:28.

## Native panels and shortcuts

During the first attempt on RC3, I hid Group Finder at 17:50:51 but the saved open flag stayed set. Group Finder returned after reload at 17:51:05. RC4 observes the result of the Forever toggle to distinguish closing a saved panel from switching tabs.

- With Group Finder on Offhand, I from Browse returned to tab 1 and preserved the open state. A second I cleared it. The panel stayed closed after reload. I opened it at the saved position. Its X also kept it closed through reload.
- Shift+P opened Collections on Mainhand. After placement at (120, 563), 844 × 727, Shift+P cleared its saved open state. It stayed closed on reload. Both clients reloaded before restoring the window. This sequence leaves the [Collections resize issue](BETA54-RC.md#isolating-the-resize-pause) open.
- Character moved from (2752, 661) on Mainhand to (120, 709) on Offhand. The player unit frame and resource bar remained on Mainhand at the compared samples. Blizzard primary chat was at (2602, 174) before switching to Chattynator.
- P and N switched the shared Player Spells frame between Spellbook and Talents. Spellbook measured 692 × 864 at (2752, 378) on Mainhand and (120, 426) on Offhand. Talents measured 1462 × 850 at (2752, 392) and (120, 440). Talents recovered on Offhand after reload. After closing Spellbook with P, the logout snapshot cleared the open flag and the window stayed closed after reload.

## Reload and full restart

The first process (40600) retained all five rectangles between 18:06:05 and 18:06:20 through reload. After I closed Group Finder, a further reload retained the four remaining windows at 18:06:42. Companion restored the window and the game exited normally. A new process (15300) loaded the same character and spanned the same two displays.

| Window | Saved bounds, x and y, width × height | First check after restart, 18:09:23 | After I, 18:09:32 |
| --- | --- | --- | --- |
| OpenMap 0.8.19.2 | 314, 50, 1932 × 1361 | Matched | Matched |
| Baganator | 2022, 26, 523 × 574 | Matched | Matched |
| Chattynator 250 detached window | 1979, 36, 521 × 1380 | Matched | Matched |
| Blizzard Character | 120, 709, 757 × 581 | Matched | Matched |
| Group Finder | 120, 648, 550 × 642 | Closed | Matched |

The OpenMap quest pane was visible with `widenForLog` off. The character and Group Finder windows deliberately shared the same upper-left point for this persistence test.

## Method and limits

Native keyboard input and the actual Companion window drove the live checks. A temporary helper recorded positions, submitted placements to Offhand, invoked close buttons and provider UI functions, selected addons and requested reloads. Chattynator used its hyperlink handler. These were out-of-combat measurements. The trace recorded no Lua errors or changes to the sampled Edit Mode layout codes. All 387 backed-up files matched after restoration. The helper was removed and the tested addon left installed.

The automated pass covered 298 Lua suites, six manifests, 79 Python tests and the reviewed OpenMap replays through 0.8.19.2. This run did not repeat the complete display, UI replacement or character matrix. Controller hardware, merchant and bank use, unrelated community reports and reporter acceptance remain separate.
