# Forever window recovery follow-up

19 December 2026 · Offhand 2.1.5-beta.53 · Companion 2.1.9-beta.9

This follows the [overnight regression run](DPP-WINDOWS-LIVE.md). The client was Forever 1.60.1.71542. Two 2560 × 1440 landscape displays gave a 5120 × 1440 span with Mainhand on the right. On one screen I maximized the window and checked its 2560 × 1369 client area. Companion first restores an ordinary window, so its intermediate dimensions count only for transition checks. Positions below use client pixels from the lower left.

The installed provider sources and live measurements take precedence over the stale local WoWKB index for this build. I used the stock DPP 0.8.5 layout and tooltip code, the matching provider modules and a temporary, local QA addon. The addon recorded bounds and drove provider previews and the Offhand wizard. The reload actions used keyboard input. These are out-of-combat results. They do not establish controller behavior or combat safety.

## DefaultUI++ 0.8.5

The fresh start used a separate DPP database on candidate `hud-recovery-07` and retained Offhand's calibration. Welcome was open during the change to two displays. I repeated all nine previews on both sizes. The probe invoked the normal default tooltip anchor with two lines of sample text. This tests DPP's real offset from the holder. It does not cover every NPC, item comparison or cursor tooltip.

On the span, Tank twice put the tooltip bottom at y = 181 while the visible meter reached y = 191. The Tank holder had shrunk to 135 UI units and the tooltip still subtracted about 77 units. Offhand now reserves the taller stack when placing that holder. The test checks the drawn tooltip as well as its anchor.

On `hud-recovery-08` I returned to the existing DPP database, selected the original one-screen profile and previewed all nine layouts on both sizes. The Tank tooltip now started at y = 254, about 63 px above the drawn meter. One single-screen Damage sample already had a tooltip on screen, so the probe measured it without replacing it. No sampled visible action bar, unit frame or meter intersected the tooltip in the 18 previews. Compact on one screen used the transparent menu and bags region. I did not test mouseover reveal there.

- **Welcome and Settings.** Welcome moved from x = 888 to x = 3401 on span. DPP marked the panel movable in both states. The settings panel started at x = 3279 on Mainhand. I measured these without dragging either panel. The shared setup button previously hard-coded EllesmereUI. The provider-aware label from `fd7c554a` is included in the tested ZIP. I saw no incorrect provider label in the DPP session.
- **Chat.** Chattynator 250 moved from x = 14 on one display to x = 2010 on the workspace. The bridge temporarily limits the visible window with a screen clamp, leaving the original TOPLEFT x offset of 1649.231 UI units intact.
- **Startup.** The first five-second sample on a fitted profile had InfoBar outside the single window. The next sample in the same recorded second was back on screen. An earlier candidate also showed a transient seam crossing at startup on the span. The main bar was in place at both five and ten seconds on the final spanned check.
- **Wizard.** The test advanced through detection, placement, seam, scale and HUD using the existing Companion calibration. It cycled ten saved copies with settings open before starting Fit on the older Centered profile. The test used Review, Create and activate for each import. It used Finish Setup on the migration and checked the return to the wizard and the transfer summary on subsequent imports. Focused required a source reload before the destination reload.

| Source | Anchors checked after reload | Largest error (px) | Meter left edge (px) |
| --- | ---: | ---: | ---: |
| Existing Centered | 17 | 0.4995 | 4537 |
| New Centered | 14 | 0.3746 | 4537 |
| Classic | 15 | 0.3126 | 4537 |
| Bottom | 15 | 0.3126 | 4719 |
| Side | 15 | 0.3126 | 4537 |
| Focused | 13 | 0.3746 | 4468 |
| Compact | 14 | 0.4375 | Hidden |
| Tank | 14 | 0.3126 | 4826 |
| Healer | 14 | 0.3746 | 4826 |
| Damage | 14 | 0.3750 | 4537 |

All 145 fitted anchors were within half a pixel at activation and after reload. There was no measured drift on the final pass. The ten selected profiles persisted. In Damage Edit Mode, the target-of-target frame cleared the raid grid by 4.6 px. No raid warning repair dialog was recorded on exit. The original popup named RaidWarningFrame, a different frame from the raid grid. The run used the character's existing Edit Mode preview settings.

After switching back to the fitted Centered profile and restoring the maximized window, the main bar returned to x = 988 and chat returned to x = 14. One scheduled probe skipped a sample during the display change because geometry was unsettled. The resize, manual and logout captures agreed after the transition. The BugGrabber count stayed at 114.

## Other HUDs

I enabled each suite separately and disabled DPP, Chattynator and OpenMap for these passes. The native map remained open across Restore Window. Candidate `hud-recovery-09` differs from 08 only in EllesmereUI recovery, the guard for a restored Blizzard layout prompt and the candidate tags in the manifests. The DPP and Chattynator Lua files are identical.

### EllesmereUI 10.2

Build 08 still left the main bar at x = 1982 across the seam even 20 seconds after spanning. The suite changed anchor names and rounded its offsets on resize. Offhand treated this as a player edit. Build 09 compares the resulting unclamped positions and keeps the fixed tooltip slot clear. The main bar started at x = 609 on one screen, moved to x = 2808 on the span before reload and measured x = 2818 after reload. Settings fit at x = 2565–4065. The separate Blizzard layout refresh no longer appeared on the span. Chat used the workspace.

The four-second login sample showed overlapping bars before recovery ran. By the next manual check, the meter had moved to x = 1071 and the tooltip slot to x = 1508 on the maximized window. A provider hover can reset the slot before the next refresh. The check measured the slot and did not cover every tooltip.

### Daylight UI 3.0.2

On build 09 the main bar occupied x = 1052–1508 on one display and x = 3596–4084 on the span. The center tracked Mainhand at x = 1280 and x = 3840. The XP panel stayed at x = 4802–5105 on Mainhand. Both Blizzard status bars were hidden, although their empty manager still spanned the seam. Daylight settings opened at x = 3073–4606. I found no sustained overlap in the monitored action bars, player frame, minimap and chat. The map moved from x = 2579 on the span to x = 18 in the intermediate window and stayed at x = 18 when maximized.

### Blizzard Edit Mode

The test used the original three character layouts, selected layout 6 and the previous DPP ownership record. On one display the saved span layout overlapped the bags, menu and bottom bars. **Use Modern** cleared those three overlaps. On returning to the span I chose **Restore Saved Layout** and **Refresh Mainhand HUD Layout**. The refresh changed only the third character slot. After reload the player's left edge moved from x = 1912 to x = 3192. The visible XP bar started at x = 3114. Its empty parent still crossed the seam.

A wider check found that build 09 moved the native chat dock from the workspace onto the first button of the bottom action bar. The chat window overlapped the button by 19 px and the input box by 39 px. The overlap survived Edit Mode and another reload. Build 10 preserves an existing workspace chat dock during both translation and fitting. Fresh layout creation follows its regular path.

On the first attempt to repeat this test, Companion's copy retained the previously refreshed ownership record. Restore succeeded, but there was no refresh prompt. I excluded that attempt and repeated the test with matching pre-refresh account and character data. I checked the old ownership signatures after reload before spanning again.

On `hud-recovery-10`, samples 13–24 showed chat at x = 43–567 and the input box at x = 37–586 on the workspace. The action bar started at x = 3108. The player occupied x = 3192–3474 and the target preview occupied x = 4206–4488. No intersections over 3 px in both directions were found between the sampled chat controls, player, target, action bars, stance bar, bags, micro menu, minimap and visible XP bar. The positions held through Edit Mode and two further reloads.

The map moved from x = 2579 to x = 18 on restore, even before maximizing. On the maximized window the spanned layout still overlapped bags and bars until I selected **Use Modern**. Samples 28–33 confirmed those overlaps were gone and Modern remained selected through reload. On the span, a player with the old suite layout must accept **Restore Saved Layout**, choose **Refresh Mainhand HUD Layout** if offered and reload to complete the repair. Changing display size alone does not grant Offhand permission to replace a protected layout.

## Verification scope and cleanup

- The QA addon used temporary local bindings to sample frames, operate the visible recovery prompts and verify layout exports. I restored the three original character layouts after the test. The final live sample after reload matched all three original exports exactly with layout 6 selected. The retained profiles therefore still have their original contents. The live tests did not leave demo copies behind.
- On normal exit I restored the original addon selection, profiles, character caches and game configuration. I advanced the Offhand account revision past the QA snapshot so the Companion copy cannot override the restored files. The saved game resolution was 2560 × 1369. The QA addon was removed. I left the new Offhand candidate installed.
- BugGrabber stayed at 114 records and 2169 occurrences during the final smoke runs. Timing during startup remains a limitation. These checks cover the recorded frames and the selected span. They cannot establish the placement of every hidden child, every mouseover state, a third monitor, combat or controller input.
- The package and installed files matched `hud-recovery-10`. Its only runtime Lua change from 09 was in `Core/MainhandEditMode.lua`. All 282 Lua suites, 18 compatibility checker tests and four bridge audit tests passed. The stock DPP and ten OpenMap replay checks were offline. This is a QA build. The independent backpack and workspace restart release checks still require new evidence on this ZIP. The installed OpenMap version was 0.8.19.1 and the previous restart receipt used 0.8.19.2.
- Local evidence lives under `%LOCALAPPDATA%/OffhandQA/recovery-1219`. The 155-sample DPP session is in `dpp8` with `DPP-CONTROLS.csv`. The fresh session is in `fresh7`. The `eui9`, `dui` and `blizz` folders contain `SMOKE-CONTROLS.csv` for each final provider run. The `blizz9` and `blizz10bridge` folders retain the failed and skipped cases separately. These local records contain character-specific data and are excluded from the package.

The private build is `Offhand-v2.1.5-beta.53-hud-recovery-10.zip`. Its SHA-256 digest is `CE0F66ABEA5D60457FF84A9681368419CCA37676C0DB7093C7111B5E6A38FC54`.
