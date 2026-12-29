# Forever QA9t reload redraw

29 December 2026 · Forever 1.60.1.71619 · Companion 2.1.9-beta.10 · EllesmereUI 10.2.7 · OpenMap 0.8.19.2

QA9t shortened the interval with a blank player portrait and health fill on this machine. Both still draw in a later image. The first visible player frame and chat backdrop were already on Mainhand. Forever cleared the selected target. Map art loaded progressively even in a stock control.

## What changed

During startup the UI root went through two scales. The pixel grid changed again while Offhand was waiting to remeasure the quest tracker. QA9r also deferred the unit refresh to that timer. In the installed EllesmereUIUnitFrames module, `EUI_UnitFrames_OptionsSetup.lua` lines 210–221 expose `ns.ReloadFrames` as `_EUF_ReloadFrames`. Calling it only schedules a single pending OnUpdate. The resulting pass includes portrait work in `EUI_UnitFrames_Reload.lua`.

QA9t asks that queue directly on each actual grid change. This lets the provider combine requests before its own update. The tracker still uses its timer. The change requires an active span, native Forever Gamepad mode, both modules at 10.2.7 and an identical module and global callback. Other implementations keep the existing deferred path. A failed request or a replacement callback gets another opportunity on the timer. No provider files, saved anchors, visibility or user preferences change.

I isolated the requests by temporarily suppressing each in the test copy, then tried the provider queue with the tracker still deferred. QA9s let the pending tracker timer absorb the final grid change and showed little improvement. Two alternating diagnostic runs passing both changes to the queue measured 35.9 and 38.1 ms compared with 52.6 and 53.1 ms for the timer control. I removed the diagnostic edits before the package comparison.

## What reached the screen

I started with the normal 22 selections, right Mainhand, the map open and keyboard input. I used `/reload` and a temporary test binding for the same client reload API. For the unit comparison I enabled the EllesmereUI suite and a timing observer, disabled OpenMap and the unrelated addons, and used native Gamepad preset 3. Both monitors were 2560 × 1440, with a 5120 × 1440 span and Align Gamepad Aim off. I switched Mainhand in Companion and repeated the comparison on each side. I alternated the packaged QA9t and QA9r files within one client, checked the loaded candidate on every run and kept the same character, view and profile.

| Mainhand | QA9r median blank | QA9t median blank | Reloads QA9r / QA9t |
|---|---:|---:|---:|
| Left | 51.2 ms | 43.9 ms | 2 / 3 |
| Right | 51.3 ms | 35.3 ms | 3 / 4 |
| Combined | 51.3 ms | 35.6 ms | 5 / 7 |

[All 12 alternating captures](qa9t-reload.csv) include the first visible empty portrait and bars until the first filled image. Desktop capture sampled the player or both frame regions at median intervals of 7.3–8.5 ms. I checked the portrait and health pixels in each pair. The observer independently measured a median 59.9 ms between UI updates 2 and 3 on QA9r and 44.7 ms on QA9t. Those update times include work outside the displayed interval. The captures cover a small sample and the ranges overlap. Earlier QA9r captures varied from 41.5 to 49.6 ms on right and left. With Offhand disabled the suite still showed the blank portrait for 16.5 and 27.1 ms at its own scale and anchor.

- **Player.** Its left edge was about 710 px into Mainhand in the first world image. The earlier seam coordinates appeared in the observer before that image. On left Mainhand the two alternating QA9r runs also reported a 0.25 px transient offset. All seven QA9t runs held the final coordinates from update 2.
- **Target.** I selected the player as the target before two QA9r reloads and one QA9t reload on right Mainhand. The target was visible on departure. In sessions 3, 5 and 63 it was hidden throughout entry and the captured world images. No visible seam flash was observed. A target that persists across reload remains unverified.
- **Chat.** I sampled the former backdrop location and its destination on both sides. At loading dismissal the observer reported the old point near x 1262, y 1099 in the full span. In the first captured world image the backdrop was already about 52 px from the left and 397 px from the top of Mainhand. Message history sometimes filled afterward. No visible background jump was found at the sampled cadence.

## Map controls

In Gamepad mode I opened the map with M on right Mainhand before each build's reload. The observer recorded the visible map on departure. The map stayed closed on return in both builds. Offhand leaves native panels to Blizzard in this mode (`Core/Canvas.lua`, `CanManagePanelsFromAddon`).

In keyboard mode, with the map restored to the workspace, I compared the first title pixels with the settled position. The title stayed in place. The map buttons and border could fill after the labels, and the terrain after that.

| Keyboard configuration | Time from first labels to map controls |
|---|---:|
| Original 22 selections, right Mainhand, QA9r | 50 and 71 ms |
| Offhand QA9r and OpenMap, left Mainhand | 24 ms |
| EllesmereUI and OpenMap, right Mainhand, QA9r | 113 ms |
| Same, QA9t | 111 and 115 ms |
| OpenMap without Offhand, delayed open | 22 ms |
| Stock map without either addon, delayed open | 19 ms |

In the last two controls the observer requested `C_Map.OpenWorldMap()` 0.5 s after world entry. With OpenMap alone and an immediate entry request the first image already had the border. Timing therefore matters. In one normal-set capture a terrain region approached its final brightness about 415 ms after the labels. The same region took about 310 ms with delayed OpenMap alone and 120 ms on the smaller stock map. These samples are indicative of progressive drawing and use different scale and window sizes. I found no evidence of a visible Offhand anchor jump and kept the workspace restore and combat safeguards intact.

## Validation and cleanup

The local knowledge check used `wowkb.ps1 status` and the Forever 1.60.1.71619 query on loading dismissal, Gamepad frames, backdrop and OpenMap. The installed source, observer and displayed pixels provided the timing evidence. The observer recorded no blocked or forbidden addon actions or captured errors. There was no physical controller or combat pass.

The installed package passed the compatibility checker with 310 Lua suites and six manifests. All 110 Python tests passed, including the checker tests. The bridge audit and installed EllesmereUI replay passed, including 11,280 layout cases. The latest private QA ZIP is `Offhand-v2.1.5-beta.56-forever-qa9t.zip`, SHA-256 `D2A912B6AE92064784C409FBFAA391F3A81E7ABAA3C6BD717605CB4D47279F5E`. The strict backpack and workspace restart receipts still cover QA9r. Both require new live runs before promoting QA9t. The provider inventory still lists 40 source changes for review.

I closed Forever, removed the observer, restored the 104 original settings files, all 22 selections, generated state and Companion preferences, and verified the installed QA9t files against the ZIP. The only differences from the starting addon are six candidate labels and `Bridges/EllesmereUI/Scale.lua`. Right Mainhand, keyboard mode and the original profiles are restored.
