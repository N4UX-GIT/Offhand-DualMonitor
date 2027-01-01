# EllesmereUI action bars 6–8 on Forever

28 December 2026 · Forever 1.60.1.71619 · EllesmereUI 10.2.5 · Companion 2.1.9-beta.10 · Offhand Beta 55

**QA6p centered all three default rows on either Mainhand display and left the tested custom positions under EllesmereUI control.** The three rows contain 36 buttons. They remain together at the upper center on this layout because the lower area contains the unit frames, swing timer and cooldowns. The change is temporary while spanned. It does not save new coordinates to the provider's profile.

[Live measurements](ellesmere-bars678.csv) · [Incremental patch against QA6j](ellesmere-bars678.patch) · [Earlier test with these rows hidden](ellesmere-live.md)

## What changed on screen

Horizontal coordinates are physical pixels from the left of the WoW client. The monitors meet at x = 2560. Each spanned display is 2560 × 1440. The range covers the outside edges of buttons 1 and 12 on each enabled row.

| Configuration | Left Mainhand | Right Mainhand |
| --- | ---: | ---: |
| QA6j after reload, row center | 2560.5 | 2560.5 |
| QA6p after live resize, before reload | 1280.0 | 3840.0 |
| QA6p after reload, row center | 1280.5 | 3840.5 |
| QA6p after reload, button extent | 914.1–1646.9 | 3474.1–4206.9 |

The default rows in QA6j crossed the seam from 2194.1 to 2926.9. Disabling Offhand while spanned also showed the default rows across the seam at x = 2560.0. With QA6p active, removing the span returned all three to x = 1202.5 in the actual 2405 × 1353 window. The configured windowed resolution was 2560 × 1440. The restored client area retained the 16:9 aspect ratio. The observed UI scale was 0.64 there and 0.70 on the span.

**Reload timing remains a limitation.** The first update after entering the world still reported the original center during the geometry transition. For default rows in QA6p sessions 39, 42, 44, 46 and 49, updates 2, 3, 10, 25 and the settled sample were at the correct center. Addon update samples cannot determine whether the first position was displayed or for how long.

## Why the split happened

1. EllesmereUI captures Blizzard's MultiBar5–7 as CENTER offsets for Bars 6–8. Its wizard hides unlisted rows while keeping those positions. Enabling the rows exposed these offsets relative to the entire game window. Earlier placement logic left them alone because a saved position could also be a deliberate edit.
2. In QA6k, exact comparisons rejected the live −49.999996 and −99.999992 native offsets until reload. QA6m tolerated that native rounding. It cleared the player and hidden target bounds, but Bar 8 still overlapped Blizzard's Main Hand swing timer. In session 23 their vertical ranges were approximately 269–328 and 295–335 pixels above the bottom. The next gap contains the native buff viewer.
3. QA6n reserved the lower HUD and used the top center. A right-side visual check showed three unobstructed rows and an unobstructed timer. A subsequent test exposed an overly broad one-unit check for custom Y offsets. QA6p checks the native default and the provider's specific rounded coordinates, with a separate allowance for the first row's inward rounding. The profile scale can differ from the current frame scale.

The bridge checks the reviewed core and Action Bars versions, the registered holder, native and Edit Mode anchors, saved and live points, link state, visibility and single horizontal row of 12. It leaves user-placed, linked, reparented and nonmatching rows alone. It uses reversible runtime points outside combat and Unlock. A holder that another owner moves is no longer assumed to belong to Offhand.

## Custom placement controls

The temporary test used EllesmereUI's registered save and apply callbacks on a backed-up profile. These were live client interactions through the provider, without physical mouse drags. Two visibility fields per row were changed to expose the previously hidden bars. No abilities were placed or used.

- **Small offsets.** In QA6n, intentional saves at x = 0 and y = −72 and −122 were moved to Mainhand. QA6p left them on the seam and also respected Bar 6 at −23. On reload the provider snapped the three Y values to −23.3333, −71.6667 and −121.6667. Their displayed positions matched on right and left. Resetting them individually moved only the restored row.
- **Widely separated offsets.** Saving (−445, 157), (0, 245) and (475, 157) retained the intended row centers at x = 1975.5, 2560.5 and 3183.5 on either orientation. The outer rows settled one pixel lower after provider rounding. The deliberate middle position remained on the seam.
- **Visibility.** Hiding Bar 7 yielded zero visible buttons on it. Bars 6 and 8 retained their positions. Showing Bar 7 returned the full 36 buttons on both sides.
- **Ambiguity.** The provider stores the same four fields for a captured and a manually placed CENTER point. In the boundary test a −22 Bar 6 save became the same −21.6667 value as the capture after reload. An otherwise identical custom save that rounds exactly to a recognized default can still display as a default while spanned. The bridge leaves the saved data intact.

## How to read the evidence

The CSV contains 49 client sessions including successive reloads, with one row per bar per selected observation. Coordinates are bottom-origin. Blank fields were unmeasured. A dash in the side column means no active spanned Offhand rectangle. Use the width to distinguish a disabled control from a restored window. The CSV includes early updates where available, samples at 4.2 seconds and action checks. A session can include both a single window and a span. The visibility count and geometry come from live frames. The target was hidden, so only its reserved bounds were checked.

| Sessions | Purpose |
| --- | --- |
| 1–7 | QA6j baseline and disabled control |
| 8–13 | QA6k live resize discrepancy |
| 14–24 | QA6m resize recovery, visibility, custom saves, timer collision |
| 25–37 | QA6n timer clearance, custom saves and near-default failure |
| 38–41 | QA6p right resize, hide/show and near-default edits carried left |
| 42–46 | QA6p left reload, hide/show, disable/re-enable, window restore and resize |
| 47–49 | QA6p wider custom positions carried right, individual resets and window restore |

QA6p observations after the first update were checked against the measured button edges, both unit bounds, native bottom container, timer and buff viewer for default rows. Custom rows were compared to their own saved offsets. The live run isolated core, Action Bars, Unit Frames, Chat, Forever Essentials and QoL with Offhand and a temporary observer. Combat transitions, physical Unlock drags, additional display sizes and other provider versions remain untested.

## Source and verification

The installed 10.2.5 sources were authoritative. See `EllesmereUIActionBars.lua:376–378`, `EUI_ActionBars_Bars.lua:495–610`, `EUI_ActionBars_Init.lua:381–427`, `EllesmereUI_SetupWizard_Layout.lua:400–438`, `EUI_ActionBars_Unlock.lua:397–499`, `EllesmereUI_Migration.lua:348–402` and `EllesmereUI_PixelPerfect.lua:81–92`. The shared knowledge project was queried for this build and the measured findings were added to `docs/offhand-forever-alerts-71619.md`.

The implementation and regression test are in the Beta 55 worktree `Offhand-forever-ellesmere-1025`. This older checkout contains the report and patch. QA6j already differed from QA5 in 12 runtime files and six manifests. QA6p was built on that combined source, with changes to `Bridges/EllesmereUI/Layout.lua` and a new `tests/forever-ellesmere-numbered-bars.lua`. Installed comparisons were run before and after staging. The patch was checked forward against QA6j and in reverse against QA6p.

- Combined QA6p passed 305 Lua suites, 18 compatibility checker tests, five EllesmereUI anchor tests, four bridge audit tests and the installed 22-module source inventory. The offline provider replay passed 11,280 comparisons, 30 custom or override checks and 16 setup and recovery checks.
- The Beta 55 worktree passed 301 Lua suites and 18 compatibility checker tests. The older checkout passed 268 Lua suites and 17 checker tests.
- Private QA6p ZIP SHA-256 was `307E8F501CEEDC186ECBAB21823573EFA113F18CC80ADC1C5DA119D33B2B88E3`. This focused test did not produce a release or a release receipt.

Forever was closed. All 294 QA5 Lua, XML and manifest files and all 94 backed-up settings matched the originals. The 22 enabled selections, Edit Mode layouts, profiles, config and Companion preferences were restored. Display 1 was again the right Mainhand and Display 2 the workspace. Windows monitor settings were unchanged. The observer and its saved variables were removed.
