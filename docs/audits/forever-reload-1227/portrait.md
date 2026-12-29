# Forever player portrait and health bar after reload

On 27 December 2026, the first world image on stock Forever 1.60.1.71619 showed the player frame border, name and full health number with an empty portrait and bar. Both filled in the next distinct image. Restoring a workspace map and Baganator together extended the time that first image stayed visible. The [existing action icon fix](action-icons.md) also shortened the portrait redraw.

## Same character, full health, Southshore

Both sets used the same view, native layout, normal addon selections and saved-open panels. The patch ran first in this comparison. After rollback, a fresh client repeated the three reloads with original QA5. Both panels reopened each time.

| Build | First world sample to visible portrait and health fill, ms | Median |
| --- | --- | ---: |
| Original 2.1.5 Beta 55 QA5 | 75.5, 68.4, 70.3 | 70.3 ms |
| QA5 with the two-file bag fix | 49.5, 49.7, 68.5 | 49.7 ms |

The median dropped by **20.6 ms (29%)**. The ranges overlap. Three runs per build show the improvement observed on this setup, with no guarantee for any single reload. There was no second movement of the player frame in the inspected images. These measurements cover the player's portrait and green health fill. They do not time the loading screen or a visible target.

## Isolation

| Configuration | Measured intervals, ms | Conditions |
| --- | --- | --- |
| Blizzard only | 26.1, 26.7 | Silverpine, no third-party addons |
| Other addons without Offhand or its media addon | 19.6, 15.8 | Silverpine, 17 other addons |
| Offhand alone | 17.1, 18.5 | Southshore, both panels closed, Baganator absent |
| Normal QA5, both closed | 17.4 | Silverpine |
| Normal QA5, Baganator only | 34.6 | Silverpine |
| Normal QA5, map only | 50.0 | Silverpine |
| Normal QA5, both open | 86.3, 68.6, 66.6 | Silverpine |
| Normal QA5, both open | 71.3, 60.6, 63.8 | Southshore, reduced maximum health |
| Normal QA5, Baganator only | 17.3, 15.7 | Southshore, reduced maximum health |
| Final patch, Baganator only | 33.7 | Southshore, full maximum health |

The location and character form changed between the Silverpine and Southshore groups. The controls establish that the first empty sample can occur independently of Offhand and the other addons. Small differences between groups do not rank their performance. The Southshore full-health comparison above isolates the patch.

An exploratory patch delayed Baganator even with the map closed. It measured 31.6, 33.0 and 33.1 ms with both panels, 33.9 and 36.2 ms with just the bag, and 19.6 ms with neither. Maximum health changed during this group. Bag-only runs showed no reliable benefit, so the broader change was discarded. The Offhand-only runs used this test build with no bag provider to trigger the change.

## What changed

The development checkout already contained the narrower fix. On a Forever UI reload, `Core/BagPersistence.lua` checks for a saved-open workspace map, no Mainhand override and a registered provider that opts in. `Bridges/Baganator/Bags.lua` opts in. Only that automatic bag restore waits for two zero-delay timer callbacks. The map can start drawing first. A manual show cancels the pending toggle, and the callback rechecks the session, settings and combat state. Fresh login and bag-only timing stay unchanged.

The QA5 port uses the same policy. Tests now also cover disabling restore during the wait and a Mainhand map overriding the workspace record. No player-frame hooks, forced texture updates, Edit Mode saves or changes to other addons were needed. The stock renderer's internal cause remains unknown.

## What happens with Offhand disabled

The Companion sizes the window. The addon supplies the in-game viewport and workspace. Keeping the span with the addon disabled gives WoW one 5120 × 1440 surface. On these equal displays the window center is x=2560, while the right Mainhand center is x=3840. The world extends across both monitors. Center-relative elements can straddle the seam, and edge-relative ones can move to the outside edges.

* **Blizzard UI.** Saving a disable from the in-game AddOns list can let QA5 restore the original layout before reload. This needs a recognized active copy, no external HUD controller and a safe opportunity to switch outside combat and Edit Mode. Disabling before the addon loads bypasses that handler. A saved Mainhand copy can therefore remain active. The corrected player and target pair in layout 7 can stay on the right even though the world spans both screens. Chat has separate positioning. See the [stock anchor measurements](action-icons.md).
* **EllesmereUI.** The installed Unit Frames 10.2.3 defaults anchor player and target at horizontal offsets −317 and +317 from the center of `UIParent`, in UI units. A default pair therefore straddles the seam on this span. With a single-monitor window, the same offsets surround that window's center. Custom profiles, scale and enabled modules decide the actual positions. Blizzard controls the remaining native frames. This is a source-based expectation from `EllesmereUIUnitFrames.lua` lines 1452–1453 and `EUI_UnitFrames_Layout.lua` lines 507–533. EllesmereUI was not active in the normal set.
* **Returning to one screen.** Use **Restore Window** in Companion. If the HUD still looks offset, select the usual single-screen Blizzard layout and the corresponding replacement UI profile. Large saved span offsets can leave elements near or beyond a window edge. There is no need to delete the Mainhand copy.

## Method and cleanup

The selected right display was 2560 × 1440 at 96 DPI. The windowed setting was 2560 × 1440 at 100% render scale. The decorated client measured 2405 × 1353 before Companion 2.1.9 Beta 9 applied the 5120 × 1440 span. Relevant addons included Baganator 878, Syndicator 296, OpenMap 0.8.19.2 and Chattynator 250.

A foreground-only capture sampled a 688 × 200 player-frame region. It retained timestamped samples across the loading screen and compared portrait and health pixels separately against the settled image at the corresponding UI scale. A match required a mean absolute RGB difference below 4 out of 255. Across 30 measured reloads and 44,076 samples, the median sampling interval per run was 8.3–8.5 ms. The largest gap around the redraw was 11.9 ms. Both regions reached the reference in the same next distinct capture on every run. Decimal values identify observations, with precision limited by sampling and display cadence. Addon transitions and an interrupted run were excluded.

The checkout passed 268 Lua suites and 17 checker tests. The isolated QA5 port passed 301 Lua suites and 18 checker tests. Both passed manifest, XML and syntax validation. The installed comparison identified only the two intended runtime changes against QA5. No new BugGrabber timestamp appeared in the final checks. A dedicated taint pass, combat, a visible target, replacement HUDs and other display orders remain unverified.

After closing the client, both Blizzard layout caches matched their originals. All 294 installed QA5 files, 39 backed-up preferences and the original 22 enabled selections were verified after restoration. No release package was built or installed.
