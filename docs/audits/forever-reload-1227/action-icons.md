# Forever action icons and Mainhand alignment

On 27 December 2026, stock Forever 1.60.1.71619 returned from `/reload` with unfilled action slots. Restoring the workspace map and Baganator together prolonged that redraw. Separating bag restoration reduced the median time to filled icons from **71.2 ms to 34.0 ms** across three matched runs per build. The first frame still contained incomplete icons.

## Why the pair straddled the seam

The stock control disabled third-party addons but retained the character's active Blizzard layout 7. Its main action bar was attached to the micro menu. That menu already had the Mainhand offset. Both unit frames still had Modern's default anchors at −300 and +300 from the bottom center of the entire window. On this span, the window center is x=2560 and the right monitor center is x=3840. The screenshot showed the player on the left because its center was at x=2061.

Layout 7 had been generated with an external unit-frame owner recorded. The stored preference pointed to a different copy in slot 8. Installed QA5's `RefreshModernRoots` can compensate at runtime when native units return. That compensation disappears with the addon disabled. The stock chat frame had its own saved offset.

| Layout 7 measurement | Player x | Target x | Pair midpoint | Action buttons x | Chat x |
| --- | ---: | ---: | ---: | ---: | ---: |
| Before, Blizzard UI | 2061 | 3059 | 2560 | 3456 | 1544 |
| After, Blizzard UI | 3341 | 4339 | 3840 | 3456 | 1544 |
| Normal addons, before and after | 3294 | 4386 | 3840 | 3420 | 972 |

These are physical pixels from the left edge of the span. The action button row occupies the left part of the combined bar. The measured target was hidden. The normal set uses Chattynator and a different effective UI scale. A temporary measurement addon checked frame coordinates with the other listed addons enabled or disabled.

With permission, the test saved only the two anchors through Blizzard Edit Mode. Layout 7 now uses x offsets **766.7** and **1366.7** at the stock scale, keeping y=250, both original anchor points and the 600-unit gap. Both entries were marked as custom. The immediate layout readback matched every other field. After exit the character cache matched the original byte for byte except for these two offsets and their default-position flags. Layout 8 and chat were unchanged. With the measurement addon removed, a fresh client with only Blizzard modules enabled showed the player above the bar at login and after another reload.

In the development checkout, a separate simulated rebuild reproduced the player being fitted to the edge in isolation. An explicit refresh of a matching, owned Modern character copy now translates the unedited native pair together before fitting. A different recorded active character copy blocks a rebuild of the preferred copy. The live save was a targeted correction, independent of that development change.

## Matched action bar measurements

All six runs used plain `/reload`, the normal 22 enabled selections, the same saved preferences, and both panels open. There was no diagnostic addon. The candidate ran first, followed by restored QA5. Both sessions began on the world overview and returned to the Eastern Kingdoms view. Only the two bag scheduling changes were applied to installed QA5. The layout correction above came later.

| Run | Loading art | First world sample | Icons filled after return | Next distinct crop after return |
| --- | ---: | ---: | ---: | ---: |
| Original A | 2.512 s | 7.537 s | 58.7 ms | 103.3 ms |
| Original B | 2.485 s | 7.424 s | 83.9 ms | 101.2 ms |
| Original C | 2.571 s | 7.485 s | 71.2 ms | 88.6 ms |
| Changed A | 2.512 s | 7.476 s | 37.7 ms | 104.9 ms |
| Changed B | 2.460 s | 7.295 s | 34.0 ms | 106.2 ms |
| Changed C | 2.518 s | 7.470 s | 33.5 ms | 84.2 ms |

The first two times are relative to submitting the command. The last column is the first change in the crop after the icons filled. The change shifts work out of the first redraw. It does not establish a faster total reload. Map and bags reopened in all six runs. No UI controls or textures were hidden.

The game requested 2560 × 1440 at 100% render scale on Display 1 at 96 DPI. Its bordered drawable measured 2405 × 1353 before Companion 2.1.9-beta.9 applied the 5120 × 1440 span. Display 1 was the right Mainhand. A 960 × 210 physical-pixel region over the action bars was sampled at 480 × 105, with median intervals of 8.5 ms. The longest gap around a matched return was 12.0 ms. The first sample departing from loading art marked world return. A mean absolute RGB difference below 1.5 on a 0–255 scale relative to the settled crop marked filled icons. The samples were also inspected visually. A few milliseconds of variation are below the resolution of this method.

## Isolation

Two stock runs without the probe showed 16.6 and 33.7 ms of blank icons. The fresh stock verification after the anchor change showed 17.3 ms. The older [wide captures](controls.md) sampled every 36–39 ms and could miss this.

The following exploratory runs used a temporary local probe to change the test character's addon selections, verify loaded groups and read frame coordinates. The map and bags did not automatically reopen without Offhand. The probe and a run interrupted by lost focus are excluded from the matched comparison.

| Enabled group or intervention | Incomplete icons |
| --- | ---: |
| Formwise alone | 30.9 ms |
| Baganator 878 and Syndicator 296 | 16.8 ms |
| OpenMap 0.8.19.2 | 7.3 ms |
| Chattynator 250 and Undo/Redo | 16.7 ms |
| Remaining utility group including Formwise | 16.7 ms |
| All other addons without Offhand | 30.5 ms |
| Offhand alone | 16.5–16.8 ms |
| Offhand alone, subsequent full layout passes suppressed | 7.0 ms |
| Offhand alone, subsequent Modern root refresh suppressed | 33.9 ms |
| Offhand with OpenMap | 49.8 ms |
| Offhand with Baganator and Syndicator | 53.4 ms |
| Offhand with both of those groups | 53.9 ms |
| Normal set without OpenMap, native map reopened | 51.6 ms |
| Normal set without Baganator and Syndicator | 32.9 ms |
| Normal set without the chat group | 68.3 ms |
| Normal set, both closed | 16.9 ms |
| Normal set, bag only | 33.8 ms |
| Normal set, map only | 55.4 ms |
| Normal set, both open | 57.6–85.8 ms |

The utility group comprised the two bug reporters, Formwise, DoesItDie, ForeverDungeonJournal, QuestTrackerHider, Lueur, ForeverLedger, DeSync, GatherMate2, Moonweaver and Fireproof. Most rows are single observations. They do not show any one addon is necessary for the first blank frame. The strongest comparison keeps the same set enabled and changes only which panels reopen.

In both traced configurations, eight assigned main-bar buttons reported shown textures on the first two updates. [Blizzard's button update](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ActionBar/Shared/ActionButton.lua#L570-L640) assigns an action texture to a button. An assigned texture does not establish that its pixels are on screen. The native rendering mechanism remains unresolved.

Moving the map earlier sometimes produced filled icons immediately, but repeat runs still showed partial redraws around 53 ms. Deferring both panels reduced one blank interval to 24.9 ms and left the subsequent image unchanged for roughly 266 ms. Neither approach was retained. Separating just Baganator yielded 48.2 and 49.7 ms in diagnostic runs. The final implementation keeps map timing unchanged and lets the opted-in bag provider wait two timer updates on a Forever UI reload with a saved workspace map. It rechecks the open request, combat, input and span. A manual show cancels the pending toggle.

## Validation and cleanup

The checkout passed 267 Lua suites, 17 compatibility checker tests, six-manifest validation and the whitespace check. The installed comparison reported a different branch. The live test applied only the bag changes to Offhand 2.1.5 Beta 55 `zones-border-layout-qa5`. The combined development checkout, combat and controller input still need their own release passes.

The client was closed, the probe removed, and all 294 installed source and manifest files matched their pre-test hashes. The 22 addon selections, launch settings and other 21 backed-up preferences were restored. Only the approved layout 7 changes remained. BugGrabber recorded no new errors. The local comparison at `dist/action-icons-71619/comparison.html` includes the two stock captures and a slider for the six matched action bar samples.
