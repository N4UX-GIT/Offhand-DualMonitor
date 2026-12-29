# EllesmereUI bars and unit frames on Mainhand

On 28 December 2026, the private QA6d build kept the linked action bars and both visible unit frames on the right Mainhand in Forever 1.60.1.71619. Restoring the window returned the HUD to its single-display positions. The test used the same EllesmereUI profile throughout.

## Cause and change

The installed EllesmereUI core, Action Bars and Unit Frames all reported 10.2.5. The existing Offhand recovery path accepted 10.2 and 10.2.2. QA6c already handled action label sizes in Scale.lua, but Layout.lua and the startup check in Windows.lua still skipped the HUD. The stock Forever Classic link structure was present, including the offsets rounded to the pixel grid. The earlier suggestion to use different profiles is unnecessary for this tested setup.

In the installed provider, `EllesmereUI_LayoutSets.lua` defines the linked preset, `EUI_UnlockMode.lua` creates a shared bottom strip, and `EUI_UnlockMode_Positions.lua` propagates its links. Action Bar 1 and Player use that bottom strip. Bar 2 follows Bar 1, Bar 3 follows Bar 2, and Target follows Player. The unit pair and combined bar rows are centered as a group. The bottom row deliberately leaves room for the menu and bags.

The change enables the existing reversible HUD recovery and bounded startup checks for matching 10.2.5 modules. The bridge fits the shared screen edge to Mainhand and lets EllesmereUI position its own linked frames. The original strip returns on a single display. Existing checks for layout overrides, custom links, combat, controller ownership, geometry transitions and active edits remain. Other version checks, including profile imports and wizard hooks, remain independent.

## Matched live comparison

The authenticated Forever client used Moonweaver in Southshore with Offhand, EllesmereUI core, Action Bars, Unit Frames and a separate temporary read-only measurement addon. Other third-party addons were disabled for isolation. Both launches used Companion 2.1.9-beta.10, two 2560 × 1440 displays, 96 DPI and 100% render scale. The single-display drawable was 2405 × 1353 with a window border. The span was 5120 × 1440, with Mainhand from x=2560 to x=5120. The root scale changed from 0.64 to 0.70. We used F1 to show the character as the target and repeated it after each reload. No layout prompt was accepted or profile imported.

All values below are horizontal positions in physical pixels from the left of the WoW client. Player and Target are centers. Bar ranges are the two outer edges.

| Build and state | Player | Target | Pair midpoint | Main bar | Bars 2 and 3 together |
| --- | ---: | ---: | ---: | ---: | ---: |
| QA6c single | 843.5 | 1559.5 | 1201.5 | 525 to 1159 | 563 to 1843 |
| QA6c span | 2142.5 | 2975.5 | 2559 | 1771 to 2509 | 1817 to 3306 |
| QA6d single | 843.5 | 1559.5 | 1201.5 | 525 to 1159 | 563 to 1843 |
| QA6d span | 3422.5 | 4255.5 | 3839 | 3051 to 3789 | 3097 to 4586 |
| QA6d spanned reload | 3422.5 | 4255.5 | 3839 | 3048 to 3789 | 3094 to 4589 |
| QA6d Restore Window | 843.5 | 1559.5 | 1201.5 | 522 to 1158 | 561 to 1845 |
| QA6d single reload | 843.5 | 1559.5 | 1201.5 | 525 to 1159 | 563 to 1843 |
| QA6d second span | 3422.5 | 4255.5 | 3839 | 3051 to 3789 | 3097 to 4586 |
| QA6d final restore | 843.5 | 1559.5 | 1201.5 | 524 to 1158 | 564 to 1842 |

The shared bottom edge moved from x=2560 to x=3840. All three horizontal bars and both unit frames moved right by 1280 pixels between matched spans. The native menu and bags stayed in place. The fourth vertical bar remained at the right edge. The pair midpoint was one pixel left of center on both window sizes. The upper row stayed within two pixels of center. Individual bar edges varied by up to three pixels after resizing or reloading. The sampled hotkey height remained 12 throughout. These are settled measurements. Frame-by-frame flicker, gameplay actions and combat were outside this test.

## Verification and cleanup

The original bridge failed all 2,256 simulated Forever Classic placements with the installed 10.2.5 resolver. The updated replay uses the provider's own anchor availability check and simulates unplaced frames. The final bridge passed 11,280 cases across five presets, 30 custom placement and override checks, and 16 checks of layouts created while spanned. Only the user's linked Forever Classic configuration with Mainhand on the right was tested live.

The private QA6d source passed 302 Lua suites, 18 compatibility checker tests, four bridge audit tests, the bridge audit and manifest, syntax and XML validation. The local Beta 55 worktree on `codex/forever-ellesmere-1025` contains the same three runtime bridge files, including the previous label fix. It passed 298 Lua suites, 18 checker tests, four audit tests, the bridge audit and manifest validation. The older development checkout passed 268 Lua suites and 17 checker tests. Live results apply to the combined QA6d ZIP. The earlier backpack and workspace live receipts belong to QA6c.

The tested private package was `Offhand-v2.1.5-beta.55-zones-border-layout-qa6d.zip` with SHA-256 `93dec59c502c6da0fde40afa3de2b8d68f9e00d2f40eea53b9a4285f1dc4d269`. No release was published.

The character's 18 saved EllesmereUI links matched the pre-test values after both runs, before rollback. The last recorded BugGrabber timestamp did not advance. After closing the game we removed the observer, restored the original QA5 installation and verified all 294 runtime and manifest files, 77 saved files including layout caches and addon profiles, and the original 22 enabled selections. The launch setting was 2560 × 1440 windowed at 100% render scale. The shared desktop reservation was released.
