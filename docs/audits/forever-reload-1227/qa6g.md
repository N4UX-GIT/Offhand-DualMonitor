# Reversed Mainhand and EllesmereUI alerts

On 28 December 2026 I tested Forever 1.60.1.71619 with Companion 2.1.9-beta.10 and EllesmereUI 10.2.5. The two landscape monitors are 2560 × 1440 each. I chose Display 2 as Mainhand in Companion, leaving the Windows primary display and the portrait screen unchanged. The client used 100% render scale, 96 DPI and the 2560 × 1440 windowed setting. Its bordered content measured 2405 × 1353. The span measured 5120 × 1440.

The isolated set included the EllesmereUI core, Action Bars, Unit Frames, QoL, Forever Essentials and a temporary measurement addon. I enabled the optional Loot Feed temporarily. I used F1 to show the target and changed only Offhand during each spanned disable and re-enable cycle. Each change saved the character's addon selection and reloaded the UI. I accepted no profile import or layout prompt. These are settled frame measurements in physical pixels from the left of the game window.

## What went wrong

* QA6d already placed the linked bars and player and target correctly on the reversed monitor after the required reload. The pair midpoint was x=1279. When Offhand was disabled the viewport and linked edge used the entire window. The pair midpoint was x=2559. Re-enabling restored the linked frames, but Blizzard's Modern preset retained the full-window menu and bags at x=2515–3334.
* The native minimap and objective tracker also stayed on the far right, underneath workspace panels. The bridge now opts the reviewed Forever Classic configuration into Offhand's existing Modern preset handling. This leaves ownership checks for each system in place and changes no saved preset.
* The character's real 22% durability warning used x=2560 with and without Offhand. The default Loot Feed was at x=4306–4700 on QA6d, behind the map. The first trial missed fractional dimensions and pixel-snapped offsets. With those corrected, placing the feed at its equivalent Mainhand corner covered the target portrait. QA6f accounted for the visible tracker and reserved both target frames even when hidden.
* Restore Window then exposed a separate problem. The tracker stayed at x=894–1188. The client silently rescaled the parent column's right and top insets from 1955.476 and 260 to 1079.793 and 143.569. UIParent became narrower but taller as the scale fell from 0.70 to 0.64. QA6g recognizes a proportional contraction of both watched insets when leaving a left Mainhand. An explicit replacement from another addon still takes precedence.

## Scope of the support report

The reporter described scrolling loot text on the workspace and a durability warning at the seam. Their two 1920 × 1080 displays and manual 0.65 UI scale differ from this live setup. The reported warning matches the QoL overlay. The post does not identify the exact source of the loot text or the installed EllesmereUI version.

I used the real warning plus EllesmereUI's own previews. The six Loot Feed rows use its in-game row container. I did not loot an item, test a different loot addon, enter combat or reproduce the reporter's exact installation. The default Loot Feed and QoL adjustments are independent of the action bar modules and limited to matching 10.2.5 versions. Saved placements, linked elements and active layout overrides take precedence. The warning retains its configured vertical offset. No message was sent to Discord.

## Final live results

The paired frames remained one pixel left of the expected center in each configuration. Key labels measured 12 throughout. The fourth bar stayed on the inside edge of Mainhand with the bridge active.

| QA6g state | Player and target midpoint | Durability center | Loot Feed range | Menu and bags | Objective tracker |
| --- | ---: | ---: | ---: | ---: | ---: |
| Offhand disabled, full span | 2559 | 2560 | 4376–4736 | 2519–3267 | 4802–5114 |
| Re-enabled, left Mainhand | 1279 | 1280 | 1746–2140 | 1235–2054 | 2212–2553 |
| Restore Window from left | 1201.5 | 1202.5 | 1706–2044 | 1164–1867 | 2106–2399 |
| Original right Mainhand after reload | 3839 | 3840 | 4306–4700 | 3795–4614 | 4772–5113 |
| Restore Window from right | 1201.5 | 1202.5 | 1706–2044 | 1164–1867 | 2106–2399 |

Blizzard Modern remained active on the final pass. Bars 2 and 3 spanned x=542–2021 after re-enabling on the left. Both six-row previews cleared the target, its secondary frame and the tracker. Restore Window cleared the right column's two temporary insets. Switching Mainhand while logged in required a reload to read Companion's updated geometry. With Offhand disabled, the other addons use the whole spanned window.

## Build, verification and cleanup

The private package was `Offhand-v2.1.5-beta.55-zones-border-layout-qa6g.zip`. Its SHA-256 was `67ba571e077ec2b0cf90d9ffe8b5ba3deb60b03e6fa5c54dd1df6edca8da04e5`. The combined source carries the earlier QA6d fixes. The installed comparison against QA5 identified 12 runtime files and six candidate manifests. The installed QA6g check passed before launch. The measurement addon was separate from the ZIP.

The combined build passed 303 Lua suites, 18 checker tests, four bridge audit tests, the bridge audit and manifest, XML and syntax checks. The installed 10.2.5 layout resolver passed 11,280 simulated placements, 30 custom or override checks and 16 span-created layout checks. The Beta 55 development worktree passed 299 Lua suites and the same checker, audit and validation steps. Layout simulations do not establish live behavior for other providers.

All 18 saved links matched the originals after each client exit, before restoring files. I closed Forever, removed the test addon and verified 294 QA5 addon files, all 77 saved files including layouts and profiles, the 22 enabled selections and the original Companion configuration against the backup. The latest saved BugGrabber timestamp was unchanged. BugGrabber was disabled during the isolated runs. The final observation showed no EllesmereUI bridge error. The shared desktop reservation was released. No release was published.

The [incremental patch](qa6g-alerts.patch) applies to the combined QA6d source. The older development checkout predates that bridge. The Beta 55 worktree on `codex/forever-ellesmere-1025` contains the implementation and regression tests.
