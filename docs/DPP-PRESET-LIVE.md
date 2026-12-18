# DefaultUI++ placement on Forever, 18 December 2026

All nine presets fit on activation. All 140 saved anchors survived a UI reload.
The [measurements](DPP-PRESET-POSITIONS.csv) use physical pixels from the bottom left.
Mainhand covered x 1440–4000 and y 6–1446 on a 4000 × 2560 canvas with a portrait workspace on the left.

| Preset | Saved and verified | Visible frames outside at any sample |
| --- | ---: | ---: |
| Centered | 16 | 0 |
| Classic | 17 | 0 |
| Bottom | 17 | 0 |
| Side | 17 | 0 |
| Focused | 16 | 0 |
| Compact | 15 | 0 |
| Tank | 14 | 0 |
| Healer | 14 | 0 |
| Damage | 14 | 0 |

## Candidate and reproduction

Forever 1.60.1.71542 on Windows, stock DefaultUI++ 0.8.5 and Companion 2.1.9-beta.9.
The candidate used Offhand base `88535c6ba9ac268347b7b81f83d4fa99637e290c`
with [Layout.lua](../Bridges/DefaultUIPlusPlus/Layout.lua) SHA-256
`0e510802ed1653083ad13d87cb1c8b7e69e58d724ad7dca4c12c08eadd452691`. The installed comparison passed.
Published Beta 52 lacks these changes.

1. Span after login. Use a new DPP profile for each choice with no saved positions for that choice. DPP requested a source reload when switching to Focused. Complete that switch before opening the wizard.
2. In the HUD step, open **Fit HUD to Mainhand**, keep the default selections, choose **Review profile import**, then **Create and activate**. Check the new active profile and the return to step 6. A temporary addon invoked the live wizard and preview button handlers and recorded the frames.
3. Measure on return from activation (`immediate`), after 0.55 seconds (`initial`) and after 3 seconds (`active`). Trigger a UI reload by keyboard and measure 4 seconds after world entry (`settled`). Compare active profile, preset, decoded position table, frame bounds and saved anchor point. The Info Bar and Compact status holder were identified by anonymous frame structure and anchors.

Profile, preset and exported positions matched across all four samples for every preset. The largest absolute difference from a saved offset was 0.50004 pixel per axis, within the 0.501 pixel tolerance. The largest pre-reload to post-reload anchor difference was 0.00021 pixel or less. The Blizzard layout export and active ID remained unchanged at settled checks.

## What changed

- Stock 0.8.5 role templates now use the fit calculations for units, groups, bars and the top Info Bar. All three Info Bars landed at y 1422. The raid containers for Tank, Healer and Damage all fit on Mainhand.
- The preview now gives up ownership of imported frame anchors after successful DPP readback. This prevents a later preview cleanup from undoing the saved group grid in Bottom, Side and Compact.
- A first pass verified 131 saved positions and exposed hidden pet headers on the short bottom band. The final pass also included all nine pet headers. Compact left two hidden right bars outside before reload. DPP disables those bars in Compact and neither was selected or saved. Unsaved rows in the CSV document these inactive frames.

## Scope and cleanup

The test used a solo character. It measured the raid container, hidden party and pet frames, without a populated group or active pet. Combat and controller were deferred. No new BugGrabber entries or counter increases were observed. This does not establish taint safety. No other DPP version was tested live.

After each pass the original profile was reselected and 18 temporary profiles removed. After exit, the original installed bridge, Offhand settings, DPP settings and Companion recovery files were restored and hash checked. The character Edit Mode cache and addon list were unchanged. The temporary helper and its saved variables were removed from the client.
