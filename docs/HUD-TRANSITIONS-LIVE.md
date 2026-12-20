# HUD recovery during display changes

[Measured frames](HUD-TRANSITIONS-LIVE.csv) · [Single-display references](DEFAULT-HUD-LIVE.md) · [Fresh setup measurements](FRESH-HUD-LIVE.md) · [Spell and dispel checks](CENTER-ALERT-LIVE.md)

## Method

Forever 1.60.1.71542 with Companion 2.1.9-beta.9. Both physical displays were 2560 × 1440. The maximized game had a 2560 × 1369 drawable area. The Companion produced a 5120 × 1440 client with Mainhand on the right. The unmaximized 2530 × 1353 rows are the intermediate window produced by Restore Window before maximizing again. Coordinates start at the lower left of the client. Compare the horizontal center to 1280 on one screen and 3840 on the span. Text sizes are GetFont heights. Physical glyph sizes also depend on the effective scale. The selected userFontScale was 1 and UIParent effective scale was 0.64.

A temporary observer captured visible rectangles and editor selections. It also logged changes across updates around the layout click, editor exits and bag opening, including the end of Offhand’s bag controller. This measures UI geometry. It cannot establish which intermediate states the graphics driver displayed. Login and resize samples can include old geometry before the display or layout is ready. Spare or hidden roots such as UIParent, the empty status manager and the DPP effects parent can cover the client. The check uses the drawn controls, children and editor outlines.

In the CSV, blizz and after-b mean Blizzard Edit Mode and the return to play. Move and after-m cover the replacement editor and its return to play. On stock Blizzard those two readings are normal play. A manual sample records the current UI, often with the map or bags open. Blank cells mean no visible rectangle or no measurement. Layout numbers are session-local. A saved workspace placement is intentional for windows such as bags and the map. The test temporarily selected Mainhand for the world map, then returned it to the prior destination.

The installed private candidate was `hud-recovery-74` on Offhand 2.1.5-beta.53. Its SHA-256 is `16F29275ABDE8ACFD0D34868033E35BCBCA996C136A7AFD52BACF9F52C43EE61`. Runs named with 74 use that build. An additional DPP repetition including reload is labeled dpp72. The only Lua changes from 72 to 74 are in the DaylightUI and EllesmereUI bridges. The Companion binary was unchanged.

The [update trace](HUD-TRANSITIONS-EVENTS.csv) keeps the change samples. Empty columns need no new coordinate at that point. Elapsed time is measured from the first retained span sample of the run. Update numbers restart on a UI reload. Early and late are two observer phases. Proxy records the completion of the bag controller pass. QA1 starts a watch, QA2 and QA3 are recovery or creation, and QA7 and QA12 cover the single-screen or map controls depending on provider. An immediate action snapshot can differ from the next update. The comparison traces day72 and eui73 preserve the earlier regressions.

## What reproduced

* A warmed world map and the recovery prompt could grow from 12 to 20.90 or shrink to 6.89 during the reverse transition. The fix asks Blizzard to refresh fonts when both scale ratios drift together. It also handles pooled breadcrumb labels without replacing a suite skin. No UI scale settings are changed.
* Modern’s personal resource bar was left at x1948 on the span before approval. The temporary projection matches the stock point and also recognizes a confirmed Daylight single-screen copy. It leaves custom anchors and protected layout selection alone.
* DPP’s small map had a visible border while its scrolled content ended left of the viewport. The bridge relocates the default window and repositions the canvas on resize.
* DPP could move chat to x42 during recovery or a refresh while Move Frames was open. Its layout solver must measure the original holder before Offhand restores the Mainhand clamp. The fix pairs those reads using DPP’s scheduler, including consecutive refreshes. The bridge yields to actual drag, size and profile changes.
* The native map could retain the workspace scale of 2.03 in the restored window. A first fix restored 1.2, then DPP’s panel manager multiplied it again to 1.44. Releasing the workspace fit now preserves the original before fitting and identifies the matching DPP quest log setting. It yields to a newer scale, fullscreen map or separate map owner.

## Live results

* **DefaultUI++ 0.8.5.** One full cycle on candidate 74 and two extra cycles on 72, including a spanned UI reload. The resource bar started at x698 and moved to x3228 before each restore click. The small map moved from x32 to x2594 with terrain visible. Its absence while viewing the large map is expected. On Mainhand the map navigation labels measured 12. The recovery prompt body also measured 12. The windowed map returned to the initial rectangle (572, 319, 1417, 731) and 1.20 scale all three times, including the no-reload path. Chat stayed at x2602 during recovery and both editor passes once the geometry settled, then returned to x40. The spell effect center was x3840 while spanned.
* **Combined bags.** On three DPP opens the first read of the native frame was x4592 and the controller completion read was x2030 in the same update. On Modern those readings were x4472 and x2030. The next update still read x2030 in all four cases. This was the requested workspace destination. The internal initial assignment still occurs. The observer found no full update at the wrong destination after the controller ran.
* **Blizzard Modern.** Applying a temporary copy of Modern moved the protected bars and chat onto Mainhand. In UI units relative to the display center the player and target centers were −416 and +416 at bottom y250. The paired bars were at the same y72 during play and y88 in Edit Mode on both sizes. The main bar bottom remained y2. The two bottom decorations extended two UI units below each window. The closed raid drawer retained its stock −200 offset and was clipped to Mainhand. Those match the single-display measurements. The HUD tooltip’s right inset was 9 UI units at both sizes. The temporary copy was removed only after matching its original serialized layout.
* **DaylightUI 3.0.2.** Single profile 6, span 5, single 6. The Mainhand map was opened before and after accepting the matched profile. Chat sat at x17 on one display and x2578 on the span. On candidate 72 the native dock detached to x42 for 186 ms on Blizzard Edit Mode exit. Candidate 74 used DaylightUI’s own positioning routine for this detached state. Two exits stayed at x2578. The invisible native chat's editor selection extends beyond the display by about 21 pixels, matching its single-screen inset. The replacement chat itself was inside. The suite bag opened at x3446. One reading of GameTooltip at x−429 matches DaylightUI_Tooltip/Tooltip.lua’s Tip.Park exactly (TOPRIGHT to UIParent BOTTOMLEFT, −100, −100). This deliberately suppresses a fading native world tooltip. The DaylightUI tooltip holder was at x2332 single and x4880 spanned. The map’s own active tooltip was on Mainhand at x3928 in both span checks.
* **EllesmereUI 10.2.** Candidate 73 still reapplied the old chat point for 217 ms on entry to Unlock Mode after Edit Mode. An isolated Unlock opening also reproduced it for one update. Candidate 74 retained x2632 through both sequences, including the isolated opening after reload. It corrects the provider’s saved center only for a known projection before the movers take over. The bag opened at x4273. On recovery, the immediate synchronous click sample at x1286 preceded correction within the update. No change to x1286 appeared in the update trace at that click. On a physical resize the observer did see x1285 for 1,015 ms before x2632. During both UI reloads chat reached x2632 on update 3.

### Alignment after setup

The following pairs compare each suite’s own single-screen editor to its projected editor. Values are offsets in the 1200-high reference coordinate system. Player X is the center relative to the game display center. Y is measured from the bottom. Rounding to a physical pixel depends on the drawable height.

| UI | Player X single / span | Matched bar positions single / span |
| --- | ---: | --- |
| Blizzard Modern | −416 / −416 | Both upper bars at y88 / y88 in the editor |
| DPP | −401.5 / −401.8 | Main bar centered at x0 / x0.2, both right bars at y146.4 / y146.7 |
| DaylightUI | −207.8 / −207.7 | Left, main and right bars all at y26 / y26 |
| EllesmereUI | −317.8 / −318.3 | Bars 2 and 3 both at y72.3 / y72.6 |

DPP’s dispel mover retained a bottom offset of 142. Its horizontal distance from the left edge of the game display was about 602 at both sizes. It was inside Mainhand.

## Performance and limits

DPP’s earlier long stalls coincided with the layout solver reading shifted chat bounds. The [earlier control and replay](FRESH-HUD-LIVE.md) isolate the costly layout search. In this run settled play was around 60 FPS. The largest DPP UI_SCALE_CHANGED interval on 74 was 707 ms. A separate 970 ms interval appeared in a short FPS bucket during the second span on 72. These are client update intervals, including render and resize work. The earlier DPP control with Offhand disabled also paused 668 ms on span and 464 ms on restore. There is still a perceptible pause when changing window size.

Display changes, reloading and protected layout approval are separate stages. Offhand waits 750 ms after the last display notification because changing scale can trigger another resize. Initial updates can still contain the previous window’s coordinates. In dpp74, chat moved from x42 through x67 to x2602 over the first five updates, about 2.08 seconds including the resize stalls. On DaylightUI, the cooldown containers were still centered on the span until the matching profile was applied and reloaded. With the stock UI, chat was still at x67 before creating the spanned layout. When switching back, the previous spanned resource position could still be at x1915 until selecting Modern or the matching single layout. Protected layouts require a player selection. Tests of these transitions do not establish combat, controller, merchant or third-display behavior.

## Automated checks and cleanup

The final offline run passed 291 Lua suites, all six manifests, 18 compatibility checker tests and four bridge audit tests. Provider replays covered 20,304 DPP cases across nine layouts, 2,256 DaylightUI copies and 11,280 EllesmereUI selections. The EllesmereUI solver used 280 vendor fallbacks. Offhand constrained 140 stock Healer Hub pet bars in the replay. See [custom layout coverage](CUSTOM-HUD-LIVE.md) for the distinction between these simulated configurations and hardware tests.

This is private development evidence. The older backpack release and workspace restart receipts still require retesting. OpenMap was disabled and the installed version differed from the historical release fixture. Independent reporter acceptance is also outstanding.

The four candidate 74 runs logged no Lua error lines. All five starting native exports matched at the end of each run. The observer was removed. All 82 backed-up settings files matched their original hashes after cleanup. Offhand and DPP were enabled as before. The installed addon matched the ZIP apart from the three generated Companion files.
