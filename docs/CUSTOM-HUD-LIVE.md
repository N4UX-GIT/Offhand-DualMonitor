# Custom HUD checks on Forever 1.60.1.71542

See [the follow-up spell effect and seam checks](CENTER-ALERT-LIVE.md) for live editor measurements, restore checks and build 62.

Worktree `codex/dpp-display-change`. These are development checks. The local knowledge index stopped before this client build. The installed providers, the 71542 Edit Mode data and the client's measurements supplied the version-specific evidence. The private QA helper and provider sources are outside the addon and ZIP.

## Coverage and limits

| Provider | Check | What was measured |
| --- | --- | --- |
| Blizzard Modern | 402 simulated display and scale combinations | Replay of native system anchors, managed roots, scale and restoration, including a separate replay with a captured 59-system preset |
| DefaultUI++ 0.8.5 | 20,304 simulated runs | Nine choices on 1,128 display scenarios with both stock and saved configurations, using DPP's solver and simulated frame APIs |
| DaylightUI 3.0.2 | 2,256 simulated runs | DPS/Tank and Healer on 1,128 display scenarios, using Daylight's own profile and Edit Mode code with simulated storage |
| EllesmereUI 10.2 | 11,280 simulated runs | Five choices, two looks and 1,128 display scenarios, with vendor placement functions for action bars and units, simulated Unlock, a second refresh and restore |

`tests/support/display-matrix.lua` covers 273 left, 273 right, 291 upper and 291 lower Mainhand cases, with 64%, 80% and 100% scales. It includes matching landscape, ultrawide, 720p through 4K, 4:3, 5:4, 3:2, 16:10, 5120×1440 and 5120×2160, mismatched heights, 768×1366 through 2160×3840 portrait and multiple alignments. These 1,128 cases use 37 ordered display pairs. Some alignments give the same Mainhand rectangle. There are 256 distinct Mainhand and canvas rectangles and 768 combinations with scale. The larger counts include repeated geometries with different layouts and profile states. The Blizzard matrix has separate coverage. A pass in these scripts establishes selected anchor and state properties. It cannot establish every rendered pixel, drag behaviour, frame times, save persistence on the server or driver behaviour.

The installed EllesmereUI wizard itself substitutes Classic Center for Forever Classic in 280 very narrow cases across the two looks. On 140 stock Healer Hub cases it puts the pet bar 3 or 29 UI units over the left edge. The bridge checks that the spanned pet bar fits and the saved position stays intact. Extremely narrow Mainhands can be smaller than the artwork or whole bar group at the requested scale. On 12 Healer Hub cases at 3:2 and 80%, the visible focus fits, while its padded root extends past the right edge. The bridge fits the root to that edge without changing the save. The Edit Mode card keeps an existing profile on resume. The provider uses Classic Center for that card on a new profile.

## Local provider replays

Run from the checkout root with the installed provider folders. These tests use vendor files only as inputs.

```powershell
python scripts/dpp-mainhand-qa/stock.py "$addons/DefaultUIPlusPlus"
python -B -c "import runpy,pathlib,sys; d=runpy.run_path('scripts/test-hud-profile-providers.py'); d['replay_daylight'](pathlib.Path(sys.argv[1]), pathlib.Path.cwd())" "$addons"
lua scripts/test-ellesmere-layouts.lua "$addons/EllesmereUI"
lua scripts/test-ellesmere-bridge.lua "$addons/EllesmereUI"
lua tests/forever-modern-preset.lua
```

## Physical desktop

Two landscape displays. The maximized single client measured 2560×1369 inside the window border. Companion spanned 5120×1440, with the right 2560×1440 as Mainhand. Offhand's existing Companion calibration persisted. The temporary QA bindings called the installed providers' own options and wizard paths while idle outside combat. Measurements came from live frame bounds and editor handles, with snapshots saved at reload or exit. These tests do not replace the release evidence or the previous full first-run wizard checks.

* DPP candidate 46 exposed four to six Move Frames handles to the left of Mainhand on several choices. Candidate 49 exercised Classic, Centered, Bottom, Side, Focused, Compact, Tank, Healer and Damage on a new temporary profile with Modern on single and the saved Offhand native layout on span. All nine saved with no unsaved or trial state. Samples 46–72 contained all visible Move Frames handles on Mainhand. The recorded FPS samples were 59–60 during those editor measurements. This is not a worst-frame measurement. The cleanse control itself stayed in Mainhand where visible. Its UIParent-sized parent is not a placement failure.
* DaylightUI candidate 47 switched from the existing DPS/Tank profile to a new Healer profile and then to a new Healer Offhand copy. The copy was active after reload. Samples 17 and 29 each measured 55 Unlock handles. All were contained. Loot had a different native anchor, and the raid handle differed by about three pixels after height normalization. Returning to single hit the client's five-account-layout capacity. The attempted extra copy was refused, leaving the span copy active. The two test layouts were removed by exact name and serialized identity. The five earlier rows retained their original names and serialized data.

* The installed DaylightUI has two profile names. DPS and Tank share one. Healer is separate.
* With EllesmereUI, switching to Forever Classic from Low Profile on candidate 50 immediately changed native layout 7 to 1. After the reload six of the 30 Unlock handles were outside Mainhand and leaving Blizzard Edit Mode raised the Loss of Control repair prompt. The provider selects Modern at the end of its wizard. The dedicated setup popup also centered across the seam. On 51, setup opened on Mainhand. A direct manual selection of the generated Mainhand layout restored the native anchors. The first three subsequent changes retained the full-width chat position and misplaced the Battle.net notification.
* On 52 the wizard kept the same generated copy active after its internal switch to Modern. The warning cleared. Moving from Healer Hub back to Forever Classic revealed a retained meter on the opposite screen in sample 117. On 53 the same transition moved the meter to x = 24, y = 1236 inside Mainhand, with its fixed tooltip at x = 2200, y = 214. The Battle.net toast was at x = 2. Values are lower-left physical pixel coordinates relative to Mainhand.

| EllesmereUI wizard choice | Candidate | Unlock sample | Handles outside Mainhand |
| --- | --- | --- | --- |
| Wide Angle | 52 | 128 | 0 of 31 |
| Low Profile | 52 | 139 | 0 of 28 |
| Healer Hub | 52 | 150 | 0 of 27 |
| Forever Classic | 53 | 161 | 0 of 30 |
| Classic Center | 53 | 172 | 0 of 29 |
| Classic Center after restoring and maximizing | 53 | 179 | 0 of 29 |

The native ID remained 7 on the five spanned passes, and Modern was active on the restored window. The same session included Blizzard Edit Mode. Samples are from the provider's Forever look. Use my Blizzard Edit Mode layout was covered by the vendor replay, without a live selection of that card. The wizard had changed the native copy's chat offsets between samples 71 and 72. The saved string differed at those two numbers only. This is distinct from the runtime projection of the visible chat panel.

## Follow-up on candidate 53

DaylightUI's existing DPS/Tank Offhand 2 gave 53 visible Unlock handles in sample 6. The new Healer layout, its spanned copy and the restored original had 55 each in samples 14, 23 and 31. No measured handle was outside the intended screen. The single-screen Healer comparison before and after the span found no difference above two physical pixels in position or size. The spanned copy occupied the fifth account slot. Apply and reload on the maximized single window returned to the existing Healer layout, without adding a row or hitting the old capacity error. The same profile survived another reload. The three pre-existing DaylightUI layouts and the two original Mainhand copies matched their starting serialized data by name.

For DPP on candidate 53, a new temporary profile with Modern on the maximized single window recorded all nine choices in Move Frames samples 8–32. The same choices on native ID 8 occupied samples 46–71 after Companion span and reload. Every measured handle was inside its display. Classic's wide bottom bar deliberately contains the menu and bag subframes. The stock single-window Bottom Dispel header intersects the player rectangle and Compact's bar containers intersect by 12 pixels. These are provider measurements on a new single-window profile. They do not establish overlap between visible buttons. Offhand leaves the ordinary provider-owned single layout intact. On the span the test found neither intersection.

Each of the nine saves had a separate reload in addition to the two switch passes. The table pairs each QA save with its first settled sample after reload. The selected preset, temporary profile and native ID were unchanged. DPP reported no trial or unsaved changes.

| Preset | Save | First post-reload sample |
| --- | ---: | ---: |
| Classic | 78 | 80 |
| Centered | 81 | 84 |
| Bottom | 85 | 88 |
| Side | 91 | 93 |
| Focused | 94 | 97 |
| Compact | 98 | 101 |
| Tank | 105 | 107 |
| Healer | 108 | 111 |
| Damage | 112 | 115 |

The attempted width retry in 53 increased DPP layout notifications to about five per switch. A pre-editor sample fell to 23 FPS and an editor sample to 31 FPS. The provider's chat module invokes Frame.Apply following a layout solve and reapplies its own size. Candidate 54 removes that retry. A reviewed Fit copy can carry Mainhand width for a stock profile through the provider's own import. It preserves hand-sized and adopted chat windows.

## Candidate 54

With the width retry removed, switching the nine raw DPP choices on the spanned client once more (samples 125–151) produced one additional layout notification per switch and 59–60 FPS in Move Frames. There were no visible handles outside Mainhand. The simple projection still measured 749 pixels of chat on this display. That can overlap the player, for example on Centered. On the Damage choice the reviewed Fit copy proposed 413 UI units and applied to a free profile in sample 161. Chat measured 496 physical pixels before reloading. Ordinary switching does not authorize a write to the original profile. The test used the provider's own import and a temporary new profile.

## Candidate 55

[Frame measurements for the DPP switch tests](CUSTOM-HUD-DPP.csv) contains 180 observations from the single (53), spanned (54) and fitted spanned (55) passes. Positions are physical pixels from Mainhand's lower left. Counts of visible handles come from Move Frames. A handle inside the full desktop can still be on the wrong display.

On 54 the Damage copy imported a width of 413 UI units. Later observations during samples 170–195 showed chat at desktop x = 42 instead of x = 2602. Its width was already correct at 496 pixels. Offhand had treated the chat dimensions as a property of Centered. DPP stores them across presets in the profile. On 55 the bridge checks fit information for the profile, including records from earlier imports. It respects manually resized chat.

The same existing fitted copy was reused on 55. Chat was 42 pixels from the left edge of Mainhand and 496 pixels wide in all nine cases.

| DPP choice | Sample | Visible movers | Outside Mainhand | FPS sample |
| --- | ---: | ---: | ---: | ---: |
| Classic | 219 | 55 | 0 | 59 |
| Centered | 223 | 54 | 0 | 60 |
| Bottom | 226 | 55 | 0 | 60 |
| Side | 229 | 55 | 0 | 60 |
| Focused | 232 | 55 | 0 | 60 |
| Compact | 235 | 53 | 0 | 60 |
| Tank | 238 | 53 | 0 | 60 |
| Healer | 241 | 52 | 0 | 60 |
| Damage | 244 | 53 | 0 | 60 |

The dispel control and meter stayed on Mainhand where shown. Compact does not show the meter. Candidate 55 also reloaded Damage on the span, selected the original Centered profile, restored the maximized window, selected Modern and reloaded Centered twice. The nine individual reloads in the earlier table were on 53.

**Startup caveat.** Both restored-window reloads briefly reported seven frames beyond the window. Samples 255–257 and 270–272 placed the player at x = 3077. The main, lower-left and two right bars, raid group and meter were also outside. At the four-second checks (258 and 273), the player was at x = 706 and the offscreen count was zero. It stayed zero through ten seconds. Early timer callbacks can land on the same rendered frame, so the intervals are approximate. The measurements do not tell us how long this was visible through the loading screen. The intervening Blizzard Edit Mode and Move Frames checks (265 and 267) were clean, including all 54 DPP handles. The stable switch FPS samples do not measure the worst frame during reload or a Companion resize.

To apply a fitted DPP copy while spanned, open `/offhand dpp preview`, choose **Fit HUD to Mainhand**, review the profile import and choose **Create and activate**. A fresh, unfitted DPP profile can still use the entire span to size chat. This can cover part of the player frame. The original profile remains available.

## Cleanup and checks

All five original native layouts matched their initial names and serialized contents on exit. The temporary QA addon and test profiles were removed from the live installation. The 82 backed-up files matched after cleanup, including the starting addon selection and Companion settings. The client was closed. The installed Offhand files passed the package comparison for `Offhand-v2.1.5-beta.53-hud-recovery-55.zip` (SHA-256 `86B2C38DA70D1485C907998503528CB0963F58DC20F7876BA0493E35569C35FF`).

The compatibility checker passed 288 Lua suites, six manifests and 284 runtime files. The 18 checker tests and four bridge audits passed. Existing release records for `forever-backpack-release` and `forever-workspace-restart` still need fresh live runs on the combined candidate. Combat, controller and physical portrait, left-side and stacked configurations were outside this live pass.

## Candidate 56 and the extended display checks

The initial matrix covered 21 ordered display pairs and 576 scenarios. Adding 16 pairs brought the total to 37 pairs and 1,128 scenarios. It exposed a failure with 2256×1504 Mainhand above 1920×1080 at 100% scale. In Bottom and Tank, DPP 0.8.5 can put Focus, Focus Target and Focus Cast at the top left while Target remains beside the player. The bridge did not recognize the two distinct anchors and skipped the cast bars. This is a simulated result from the provider's real solver. See `Layout/Presets/Base.lua` in DPP, particularly `Preset.FocusTopLeftY` and the builders for the Focus block.

Candidate 56 handles that fallback for Bottom and Tank and checks the top offsets of the three frames in addition to the Mainhand bounds. The expanded replays passed for all three providers. The DPP pass included 128 narrow scenarios and both stock and saved positions. The EllesmereUI tests now explicitly check the two measured pet overflows and the 3:2 padded Focus case. Neither EllesmereUI nor DaylightUI required a runtime change for those extra cases.

The only runtime change from 55 to 56 was `Bridges/DefaultUIPlusPlus/Layout.lua`. The six manifest titles and candidate tags changed. The previous seven files were backed up before installation. Compatibility tests passed again, and the installed addon passed comparison with `Offhand-v2.1.5-beta.53-hud-recovery-56.zip` (SHA-256 `42C1C971866571B83CF3BA6281587AB6AC9D973881DFD85EEE5ECCA943D1FBF0`). This build is installed for the next launch. No in-game results are attributed to 56. The two release scopes above remain open. The installed OpenMap is 0.8.19.1 and the earlier workspace receipt used 0.8.19.2.
