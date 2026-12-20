# Blizzard Modern on two landscape displays

The acceptance reference is the supplied 2560 × 1392 screenshot of Blizzard Modern (Preset) with all addons disabled. The 23-pixel title bar leaves a 2560 × 1369 client. The comparison run on Forever 1.60.1.71542 used only a temporary measurement addon to read Blizzard's layout, positions, Edit Mode selection bounds and font metrics. The screenshot establishes the visible layout. The measurement addon supplies coordinates that a screenshot alone cannot provide.

## Live measurements on hud-recovery-24

The addon ZIP is Offhand 2.1.5-beta.53, candidate `hud-recovery-24`, SHA-256 `D6E7C7C32C3E43DEC397AC0620C740C4A7A85641D87CF69896CB4A2F5D0C9330`. The local evidence is in `%LOCALAPPDATA%/OffhandQA/modern-1219`. The reference is in `reference/data.lua` and the final captures are in `run24/data.lua`. The comparison tables are `modern-comparison.csv` and `modern-fonts.csv`.

| Edit Mode sample | State | UI scale | Player x | Main bar x | Bottom bars 2 and 3 y | Both side bars y |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 3 | Maximized Modern | 64% | 673 | 594 | 100.39 | 276.08 |
| 11 | Migrated on span after reload | 65% | 3192 | 3108 | 107.25 | 283.69 |
| 16 | First return to Modern | 64% | 673 | 594 | 100.39 | 276.08 |
| 22 | Fresh projection on span | 64% | 3202 | 3119 | 105.60 | 290.40 |
| 28 | Fresh projection after reload | 64% | 3202 | 3119 | 105.60 | 290.40 |
| 33 | Second return to Modern | 64% | 673 | 594 | 100.39 | 276.08 |

Each of the six Edit Mode samples matched all 48 rectangles and 43 selection bounds within tolerance. All nine text measurements retained Blizzard's font size and followed the effective scale. The two vertical bars and the two horizontal bars each shared their respective baseline. The 65% right column was 22.5 pixels shorter than uniform scaling alone predicts. It retained both native margins, as expected for a stretching region.

In normal play all 30 measurable rectangles matched on native Modern, including samples 15 and 32 before opening Edit Mode on the restored display and samples 38 and 39 after the final single-screen reload. The largest absolute difference in the 678 recorded geometry comparisons was 0.05 pixels after rounding. MirrorTimerContainer had no measurable rectangle outside Edit Mode. The migrated row retained its four cooldown visibility settings, so the play comparison for that row is deliberately separate. With the viewers hidden, the bottom container was shorter and the swing and encounter bars were 182.8 pixels lower. All four viewers reappeared in Edit Mode. The remaining play measurements agreed with the reference after scaling.

Before a user accepts the protected switch, Blizzard still renders its current layout across the client. Samples 5–6 and 19–20 capture that state. Choosing **Keep Modern** while spanned leaves the full-client preset active. Choosing **Keep Current Layout** when shrinking leaves the span selected. Neither choice is a successful Mainhand activation.

## Measurement method

The full span was 5120 × 1440. The game occupied the right 2560 × 1440, with the left half reserved for Offhand. A rectangle in the report is measured in client pixels from the bottom left. A frame anchored to the center follows the center of the game monitor. Edge anchors follow the corresponding edge. Distances in UI units scale by the effective root scale times the client pixel height divided by 768. The right column stretches between top and bottom margins. The anonymous end caps are identified by their parent and point because their registration numbers change. The collapsed raid drawer and the cropped edges of the decorative gryphons match Blizzard's own clipping.

The test compared 44 visible Edit Mode systems and four supporting containers, plus the 43 visible selection rectangles and nine font readings. The tolerance is two physical pixels per edge or dimension. Check the selection geometry relative to the matching system separately from the system's position. The movable Edit Mode settings dialog is outside that count. Its position in the reference screenshot leaves more of the center visible than the default dialog position. Blizzard's preview overlays can overlap one another when every checkbox is enabled. These native relationships remain intact.

## Implementation notes

- Offhand projects the keyboard preset's MicroMenuContainer into Mainhand. MainActionBar and BagsBar retain their links to it. It preserves the default flags that Blizzard uses to maintain the two columns, status rows and changing auxiliary rows. Fitting the entire decorative end cap used to raise the menu from y = 6 to y = 24 UI units.
- Offhand keeps Blizzard's dynamic bottom column intact and constrains its horizontal position only on a matching full-height right Mainhand. Forever contracts the clamp on restore. Offhand recognizes that resize and yields to outside changes. The existing party dock clips the folded raid drawer.
- The refresh button validates the remembered character row and saves the updated copy before activating it. It preserves manually moved anchors and pre-existing visibility settings. Restore Saved Layout selects the old row unchanged. Keep Modern leaves the native preset on the entire client, which can straddle the seam.
- On Forever, the WoW size control in Settings and Reset in the wizard follow the native UI scale. Explicit percentages remain available. Older profiles have no flag to distinguish a chosen 70% from the former default. Select 70% again to make it explicit. Other existing percentages are preserved.
- DPP 0.8.5 has no Modern preset. Its Forever settings can hand individual areas back to Blizzard after saving and reloading. Other areas remain controlled by DPP while its modules are enabled. A full native comparison requires DPP disabled. Offhand does not silently select another DPP preset or disable a module.

## Regressions found during this pass

- The bottom container stayed near the right side on return to one monitor. Forever had contracted the clamp inset during resize, causing the old ownership check to skip the reset. The corrected single-window bottom container returned to x = 953.
- The original migration activated the stale layout first. The player remained at x = 1912 in the workspace until reload. The new ordering moved it to x = 3192 before the reload prompt was accepted.
- Build 23 restored the right gryphon's anchor on both trips back to one display, but the decoration stayed hidden until Edit Mode opened. The native fit check had run while the bags were still offscreen. Build 24 asks Blizzard to re-evaluate the right end cap once after **Use Modern** settles. It does not force the decoration visible.

## Test setup and scope

The test used a maximized window, Companion 2.1.9-beta.9 and only the Offhand candidate and temporary probe enabled alongside Blizzard. The player started in Modern with three existing character layouts. The spanned desktop control could not reliably click WoW at the offset screen coordinates. A guarded test key invoked the visible **Restore and refresh** button after verifying the character, source and stored exports. **Use Modern** was clicked directly.

For the fresh projection the probe reset the scale choice to automatic, reused the existing test slot after matching its geometry to the new scale and called the addon's layout creation method with Modern active. This exercises generation and activation without using another permanent layout slot. It does not exercise a first-run wizard or a new account. The probe only restored the saved Blizzard row when the other two still matched the originals and the changed export matched the exact result of this test.

The single and dual tests cover keyboard Modern with the full-height game display on the right. The off-center position of the movable Edit Mode dialog in the supplied screenshot was not saved as a HUD anchor. This run excludes the opposite orientation, combat, controller, third-party HUDs and the separate release checks for backpack and workspace restart. [Earlier suite results](EDITOR-PLACEMENT-LIVE.md) refer to other candidates.

The test ended with Modern active and all three Blizzard character exports identical to the starting copies. WoW was closed, the probe removed, and the original window configuration and addon selections restored. The previous explicit 65% choice remains saved. The Offhand persistence counter advanced to prevent older test state from replaying. The QA addon remains installed and disabled on this character.
