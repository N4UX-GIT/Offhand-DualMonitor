# Beta 54 RC5 verification

## Result

On December 20, 2026, the release checks for the backpack handoff and workspace restart passed on **Forever 1.60.1.71542**. The test used Blizzard Modern and two 2560 × 1440 screens with Mainhand on the right. Companion was Windows 2.1.9 Beta 9. The addon ZIP SHA-256 was `9201a0712eea21a281185892b98a90f430bbb6820a29f02cf50ff3b8e1286be7`.

## Player guidance

The test profile had last acknowledged Beta 53. On login, the guide opened on **Your Mainhand HUD**, without a Companion update reminder. Next showed UI scale. Keyboard navigation reached HUD addons, then Pop-ups and windows. The English opening and final pages fit the maximized single-screen window, with the navigation and both links visible. Done closed the guide. A manual reopen through the addon on the span returned to page one. The guide stayed closed through reloads and a full client restart.

The Lua tests cover all 11 locales on a narrow layout, the single-page guide on other clients, older and current Companion metadata, gamepad event handling, the /offhand whatsnew command, recovery labels, and a French DaylightUI wizard. These are simulated checks. The live run used English, keyboard and mouse. The shared knowledge query for this build returned no specific notice guidance. The source for these checks was UI/WhatsNew.lua, the locale catalogs and the observed Forever behavior.

## Live workspace checks

Positions are physical pixels from the lower left of the span. The first process (46912) recorded these windows at 18:55:44 and again at 18:55:58 after reloading. All five matched. Closing Group Finder by keyboard and reloading left the other four unchanged at 18:56:24. Companion restored the game to a window. After a normal exit, a new process (28464) loaded the same character. The first manual sample after spanning was taken before reopening any panel.

| Window | x, y | Width × height | Restart at 18:59:05 | After reopening Group Finder at 18:59:14 |
| --- | --- | --- | --- | --- |
| OpenMap 0.8.19.2 | 314, 50 | 1932 × 1361 | Matched | Matched |
| Baganator 876 | 2022, 26 | 523 × 574 | Matched | Matched |
| Detached Chattynator 250 | 1979, 36 | 521 × 1380 | Matched | Matched |
| Blizzard Character | 120, 709 | 757 × 581 | Matched | Matched |
| Group Finder | 120, 648 | 550 × 642 | Closed | Matched |

- The Blizzard combined bag at (2030, 14) measured 516 × 416 before enabling Baganator and Syndicator 296. Baganator alone was open at (2022, 14), 523 × 574 before the first bag key. B left it open with keep-open enabled. Its X closed it, it stayed closed through reload, and B reopened it at (2037, 26).
- OpenMap recovered with its quest pane visible and `widenForLog` off. Group Finder switched from Browse to tab 1 on I, then closed on the next I. Both the shortcut and X kept it closed across reloads. Shift+P closed Collections on Offhand and it stayed closed.
- Character moved from Mainhand at (2752, 661) to Offhand. Character and Group Finder shared the same top-left position intentionally. The player and personal resource frames were on Mainhand at the compared samples. Primary chat measured (2602, 174) before enabling Chattynator.
- Spellbook measured 692 × 864 at (2752, 378) on Mainhand and (120, 426) on Offhand. Talents measured 1462 × 850 at (2752, 392) and (120, 440). Talents returned to the same Offhand bounds after reload. After P closed Spellbook, the saved open flag cleared at logout and the panel stayed closed on reload.
- A neutral static popup outside combat measured (2368, 1190) on show and (3648, 1190) after placement, 384 × 88, on both runs. Its settled center was x = 3840. These measurements cannot rule out a transient frame at the seam.

## Scope and cleanup

The checks used the normal Companion UI and keyboard bindings. A temporary test addon recorded bounds, called placement and provider functions, toggled addons, invoked close buttons and requested reloads. The 226 samples recorded no Lua errors or changes to the sampled Edit Mode layout codes. The client was closed normally and the helper removed. All 406 backed-up files matched after restoration, including the original DefaultUI++ selection. The tested RC5 addon remains installed.

Real combat invites and loot confirmations, controller hardware, merchant and bank use, Decursive hover, other display arrangements and the complete HUD preset matrix were outside this live pass. Earlier tests and [community findings](COMMUNITY-REVIEW-2026-12-20.md) are separate evidence. The [Collections resize pause](BETA54-RC.md#isolating-the-resize-pause) remains a known limitation. This run reloaded after closing Collections before resizing.
