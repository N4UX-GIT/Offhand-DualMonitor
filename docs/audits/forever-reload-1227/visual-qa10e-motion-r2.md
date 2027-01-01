# Workspace motion on visual QA10e R2

Private test build `58fd6101` from 30 December 2026. The add-on is 2.1.5-beta.56 and the local Companion is 2.1.9-beta.10. The packages are in `dist/visual-qa10e-motion-r2`. This pass covers six changes and retains the previous onboarding controls.

| Change | Behavior | Verification |
| --- | --- | --- |
| Window placement | Apply outlines the planned location for one second. Unconfirmed fallback positions get no outline. | Clipping, hidden panels, repeated use, failure paths, Character plan in Forever |
| Recover Missing UI | One click-through outline per visible, safe, recovered root. No effect during inspection or on deferred moves. | Recovery selection and reporting tests, scaled and protected roots, live drawing on map and backpack |
| Workspace zones | Dragging in either editor shows eligible targets. During a live panel drag only an existing assignment can light up. Snap leaves a brief highlight. | Target boundaries, draft swaps, fitted backpack column, cancellation, rollback, provider and combat simulations, live highlight rendering |
| Workspace profiles | Side-by-side diagrams show saved geometry, assignments and route examples. Switching profiles briefly shows the comparison on Mainhand. | Read-only previews, incomplete state, no login playback, switching, zone projection, rendered sample on Forever |
| Companion | Swapping roles moves markers on opposite edges of the diagram. Span hover and keyboard focus trace the proposed bounds. | 198 preview assertions, display selection, mixed topology, rollback and physical display checks |
| Settings | Paired drawings show seam alignment, UI size and B returning controller focus to the game. | Playback, replay, interruption, static endpoints, card sizing and live review |

The add-on reads **Appearance → Reduce motion**. Each example retains both endpoints without playback, and outlines time out without fading. Companion uses Windows animation preferences, high contrast and visibility. It does not read WoW settings or write a bridge for this preference. No background animation runs at idle.

The first private package exposed an opacity issue on Forever. Texture alpha was replacing the intended monitor fill and hiding the panel shapes. The revision preserves the fill throughout playback. A screenshot callback error in the separate test observer was corrected before repeating the entire live run. Evidence below belongs to the revision alone.

## Test scope

- The six manifests load 292 runtime Lua files. All 315 Lua suites and 112 Python tests passed, including a separate run of the 18 compatibility checker tests. The bridge audit, reviewed OpenMap replays, website integrity check and 12 website examples passed.
- Twenty-two Companion suites passed, including the 32-bit and 64-bit rollback tests and a synthetic Forever aim fixture. Three connected displays were available, with two selected for the game. The existing Swap command requires exactly two connected displays, so live role changes used the Mainhand selector. The normal span confirmation pointed at the selected client both times.
- The Forever 1.60.1.71619 offline compatibility selection included incomplete source reviews for EllesmereUI, Spoken and Questie. Those providers did not change in this patch. The installed add-on had a different ExpandedMap, locale files, earlier onboarding and workspace code. It was backed up before replacement. All 306 files matched the staged ZIP. After launch only the three runtime-generated Companion files were allowed to differ.

## Live release checks

[Measured panel rectangles and state](visual-qa10e-motion-r2.csv) on Forever 1.60.1.71619, Modern keyboard, right Mainhand, two 2560 × 1440 displays. Coordinates are physical pixels from the lower left. The observer records geometry, state and counts only. No chat contents, character or account fields are included.

1. B opened the native combined bag. Enabling Baganator 879 and reloading restored its single view without another bag input. Keep-open worked. Explicit close survived a reload. B reopened the same bounds.
2. The map, quest pane, Character, Baganator and Chattynator rectangles matched before and after reload. The test key interrupted pending restoration in session 5 before the map, Character or backpack were shown. All five returned in session 6.
3. Forever exited completely (PID 15760) and was launched again (PID 35396). After spanning at character selection the same five rectangles and stacking order returned before any panel key input. C closed Character and it stayed closed on reload.
4. The observer exercised the packaged outline, profile and zone drawing functions on visible panels or sample bounds. The three settings examples played, settled, disabled replay under Reduce Motion, resumed on demand and stopped. The real UI scale card was inspected and replayed at 70%. The guide opened with its separated step heading.

All 135 samples across eight sessions had zero current-session BugGrabber errors, blocked or forbidden actions, resilience issues and bag or chat bridge errors. Both release checks use the exact revised ZIP. Cropped illustrations are in the private build's `qa` folder.

The fresh-live checker passed against the installed add-on, the revised package and OpenMap v0.8.19.2. After testing, all 713 original files and the original screenshot inventory matched. The Store Companion was restarted and the shared desktop released.

## Remaining coverage

The observer exercised the drawing code without moving missing windows or overwriting saved profiles. End-to-end missing-panel recovery, physical drag travel, switching real layouts and physical controller input were not performed in the live session. The corresponding simulation tests remain separate. Combat, merchant, bank, item operations, other display pairs, additional providers and detached chat are outside this live pass. The previous detached chat evidence belongs to the earlier ZIP.

## Package hashes

```text
4AA1302E40BB830E0DFD7F1B68E48B532578B72C48A1CCC84C33EDD42EAACD60  Offhand-v2.1.5-beta.56-visual-qa10e-motion-r2.zip
F73E945973A715158C8018942F73AEB8DC9D9A23A684C0E0592156C676697A1E  Offhand.exe
AF11C43864AEBAEFDF6DF98F11A8CB501A74B15AB188A34B134EB7F4DCA92744  Offhand-Companion-v2.1.9-beta.10-visual-qa10e-motion-r2.zip
4F65AF0484753F94C4699BBB40F65FDA3E6C5421D106548492ECFDD8E5D6D20F  Offhand-Complete-v2.1.5-beta.56-visual-qa10e-motion-r2.zip
```
