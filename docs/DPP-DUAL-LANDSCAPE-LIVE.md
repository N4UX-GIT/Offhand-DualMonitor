# Dual-landscape live verification · December 18, 2026

**Hold for placement fixes.** All nine fresh profiles activated and retained
their saved positions. Fit missed a real monitor change on the existing
Centered profile. Seven fresh presets also showed overlapping frame bounds.

## Candidate and setup

- Offhand commit `2634b80f`, private `dual-landscape` QA package
  `Offhand-v2.1.5-beta.53-dual-landscape.zip`, SHA-256
  `2ADF9FADE41F0784ECB980F7B134229D6275AAD5F90A7CEEEEAE5A2EC122EB63`.
- Forever 1.60.1.71542 with stock DefaultUI++ 0.8.5 and Companion topology.
  Two landscape displays spanned 5120 × 1440. The workspace was on the left
  and Mainhand occupied x = 2560–5120, centered at x = 3840. The character
  was a solo druid, out of combat, with keyboard and mouse.
- The installed candidate matched the ZIP and checkout under the installed
  compatibility check. All 94 live samples identified the candidate and span.
  WoWKB bridge lookup and offline checks informed the test. Measurements here
  come from the running client.

## Calibration and existing profile

A separate temporary QA addon advanced the wizard with its real button
handlers. Detection, placement, seam and scale reached HUD setup. Refreshing
Mainhand reused character layout 6 with three of five character slots occupied.
The native fit recorded a partial result with one move and ten skips.
Layout 6 was active at every settled sample. After the refresh and UI reload,
the wizard reached step 6. Finish Setup closed the wizard on the first fresh
activation. Subsequent tests reopened HUD setup directly.

On the pre-existing **Offhand HUD 5** Centered profile, the main bar was centered
at x = 3840. The stance bar was at 3208 and the raid holder at 3292. Fit kept
both positions and omitted the Info Bar, which straddled the seam at x = 2526.
The preview was closed without importing. On fresh Centered these three
centers were 3840.4, 3839.8 and 3840.0 respectively.

The recorded export explains a missed condition in
[`LegacyDisplay`](../Bridges/DefaultUIPlusPlus/Layout.lua). In UI units, the
main and upper bars both center at 3150.77. The right bar starts at 4160.026
and is 36 wide. Its inset from 4201.026 is 5. The legacy branch expects 8
with a tolerance strictly below 2, so the observed difference of 3 fails.
The saved stance start was 2580.324 with width 104 and the raid anchor was
2700.810. Retain this case when testing the guard against manual edits.

## Fresh profile results

The helper created a separate source for each preset through DPP's OptionsAPI,
selected the pack, opened Fit HUD to Mainhand and clicked Review profile import
and Create and activate. Each destination returned to step 6 with confirmation.
A hardware shortcut invoked the client's UI reload through Offhand's reload
function for each destination. The first Centered source needed retries when
the preview was unavailable and a changed layout invalidated review. Focused
requested a source reload. These occurred before successful activation.

| Preset | Offhand HUD number | Saved anchors | Max error (px) | Observed bounds after activation and reload |
| --- | ---: | ---: | ---: | --- |
| Centered | 6 | 14 | 0.375 | No measured visible overlap |
| Classic | 7 | 14 | 0.313 | Meter intersects main and upper bars. Bags intersect the main bar holder |
| Bottom | 8 | 14 | 0.313 | Meter intersects stance and both lower auxiliary bars |
| Side | 9 | 14 | 0.313 | Meter intersects main and upper bars |
| Focused | 10 | 13 | 0.375 | No measured visible overlap |
| Compact | 11 | 14 | 0.438 | Menu and bags overlap the central bar area. Menu intersects loose XP |
| Tank | 12 | 13 | 0.313 | Meter intersects stance and upper bars |
| Healer | 13 | 13 | 0.375 | Meter intersects upper bar and raid holder |
| Damage | 14 | 13 | 0.375 | Meter intersects main, upper and stance bars and raid holder |

All **122** exported positions matched across the four samples for each
destination. No saved anchor drifted between the active and settled samples
at four decimal places. All measured frames fit Mainhand. Temporary menu and
bag placement could still move during the first 0.55 seconds. Compact left
both near x = 3546–3547 and Classic left bags at x = 4183 through reload.
Three hidden, unsaved Compact bar holders were absent after reload.

## Reading the measurements

The [frame CSV](DPP-DUAL-LANDSCAPE-POSITIONS.csv) records physical pixels
from the bottom left of the full span. The samples are immediate, initial
(0.55 s), active (3 s) and settled (4 s after world entry following reload).
Saved points come from DPP's exported positions for the selected pack.
Error is the larger absolute difference along either axis between the live
anchor and the exported point. Blank error fields indicate unsaved holders.

The probe measured frame rectangles via GetRect and effective scale. It
matched anonymous saved holders by anchor, relative point and geometry.
The meter identification outside Centered is inferred from the unique
matching 289 px wide, one-child, MEDIUM, bottom-right holder in an anonymous
zone. Compact's meter was hidden. Overlap means visible rectangles intersect
by more than 2 px on both axes. A holder can include empty space. These
measurements do not establish button obstruction or populated raid behavior.

## Cleanup and limits

BugGrabber stayed at 112 entries and 2166 total occurrences. The two early
Centered stops were caught QA assertions. The original profile was reselected
in game before normal exit. The helper and temporary profiles were removed.
Original DPP files, character settings and local Edit Mode caches were restored.
Offhand account settings were restored with the latest persistence revision
to prevent a newer test snapshot from replacing them. The QA build remains
installed. No post-cleanup restart was performed.

All 281 Lua suites and 18 compatibility checker tests passed. Historical
backpack and workspace restart receipts cover other ZIPs. The installed
OpenMap was 0.8.19.1 versus 0.8.19.2 in the workspace receipt. This run
does not cover five occupied slots, mirrored Mainhand, a populated group,
combat or controller input.
