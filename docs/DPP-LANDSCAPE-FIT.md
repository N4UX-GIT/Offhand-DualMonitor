# Dual landscape retest · December 18, 2026

**Passed for the tested DPP workflow.** The private QA build
`Offhand-v2.1.5-beta.53-landscape-fit.zip` had SHA-256
`9E3806A9F4618B62B157BABFA0F8C3AD7C8E85A494205E0945FCAEE9DC972C10`.
The installed compatibility check matched the checkout and ZIP before
verification and after cleanup. The revised Lua loaded by UI reload.

Forever 1.60.1.71542, stock DefaultUI++ 0.8.5 and Companion 2.1.9-beta.8
ran on two 2560 × 1440 displays, with Mainhand on the right. The solo
druid was out of combat. Three of five character layout slots were in use.
The [previous pass](DPP-DUAL-LANDSCAPE-LIVE.md) describes the failures
and measurement method. WoWKB's search index was stale. The Forever bridge
index at 03bcdc68 and installed DPP sources informed the changes.

The temporary QA helper invoked the wizard controls in game. Two early
attempts hit the display transition guard. After geometry settled, detection,
placement, seam, scale and HUD advanced to step 6. The existing Offhand HUD 5
profile went through Fit, Review, Create and activate and Finish Setup.
Each fresh DPP source then went through the HUD wizard and the same import
controls. Fresh Centered required a retry and reload for pending chat changes.
Focused requested a source reload. Every destination returned to step 6
and stayed active through a separately triggered UI reload.

| Source | Imported profile number | Verified anchors |
| --- | ---: | ---: |
| Existing Centered | 6 | 17 |
| Fresh Centered | 7 | 14 |
| Classic | 8 | 15 |
| Bottom | 9 | 15 |
| Side | 10 | 15 |
| Focused | 11 | 13 |
| Compact | 12 | 14 |
| Tank | 13 | 14 |
| Healer | 14 | 14 |
| Damage | 15 | 14 |

The [measurements](DPP-LANDSCAPE-FIT.csv) cover 145 saved anchors.
The greatest observed error was 0.469 physical pixels with zero drift
to four decimals between activation and settled reload. Two existing
chat and dispel entries persisted in the export but were outside the
measured frames. No tracked frame fell outside Mainhand.

The migrated stance bar, raid holder and Info Bar centered at x = 3840.
The raid holder cleared the stance row. Classic, Bottom, Side and the
three role presets moved the meter clear of the bars. Classic and Compact
kept both corner rows clear. Rectangle checks used a two-pixel tolerance
at 0.55 s, 3 s and after reload. Temporary offsets can settle after activation.

Compact's transparent parent includes the XP strip area by design.
The probe initially recorded the main button header, then measured the
first button directly on a separate Compact selection and reload.
Its bottom was 41.44 px, above the strip top at 26.94 px. The upper row
started at 106 px. The probe recorded mouseover header geometry without
testing clicks. Anonymous meter identity remains inferred from frame geometry.

BugGrabber remained at 112 entries and 2166 occurrences. The original
profile was reselected before normal exit. The helper and temporary
profiles were removed. Original DPP settings, local layout caches and
Offhand settings were restored with the updated persistence revision.
To keep a migrated copy, run `/oh dpp`
and review Fit from the original profile.

Combat and controller were deferred. This run excludes a mirrored setup,
populated raid, five occupied slots and a post-cleanup cold start.
Historical backpack and workspace restart receipts do not cover this ZIP.

## Follow-up candidate · landscape-windows

**Installed, awaiting in-game verification.** The earlier table covers
`landscape-fit` only. The follow-up ZIP has SHA-256
`D4C48F3065CF308A6AEBB170FECEB5F9F3D4835C86E3D5B53ABF5A7A5102AC5E`.
The installed baseline matched `landscape-labels` except for generated
Companion files. Only three Lua files and six manifests changed. The
checkout, package and installed comparison passed. OpenMap is 0.8.19.1,
while the historical workspace restart receipt used 0.8.19.2.

The report shows DPP's own Setup hovering Bottom. That path shows the
live preset before any Offhand profile import. DPP 0.8.5 registers
`meter.window` and `tooltip` but exposes only their labels through
OptionsAPI. Temporary placement uses unique matching zone holders, keeps
the existing one-point anchor and yields to Move Frames. The tooltip
holder belongs to DPP. Offhand does not reanchor GameTooltip directly.
Bottom, Tank and Healer place the meter above the bags with space for
the vertical bars. The other layouts keep the meter beside the corner
block. Settings and Setup use the shared options fitter.

All 281 Lua suites, the stock 0.8.5 solver replay, 18 compatibility
checker tests and four bridge audit tests passed. The nine hover cases
are simulations. The client was left running without input.

For the next live check, reload and open `/dpp` and Setup. Check initial
placement, dragging and seam recovery. Hover each preset, then select it
and compare the visible meter and an NPC tooltip against the corner bars.
Check the activated profile again after reload. Exit Edit Mode with all
previews on and check that a reachable RaidWarningFrame produces no
repair prompt. Combat and controller remain deferred.
