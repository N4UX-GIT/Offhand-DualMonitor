# DefaultUI++ wizard verification on December 18, 2026

**Passed on Forever 1.60.1.71542.** The private Offhand Beta 52 build
with the preview changes from `070a9573`, Companion 2.1.9-beta.9 and stock
DefaultUI++ 0.8.5 retained all 15 Centered positions across two `/reload`s.
The character kept **Offhand HUD 2** selected after logout. The original
**Offhand HUD** profile matched its pre-session copy in full.

## Live workflow

1. Spanned WoW with Companion and reloaded. In `/oh wizard`, chose the
   detected Companion layout with the portrait workspace on the left and
   Mainhand on the right. Confirmed placement, zero extra seam offset and
   Standard 70% scale.
2. Used **Create Mainhand HUD Layout** in Step 5. Offhand selected the
   existing character layout. **Reload UI** resumed the wizard at Step 6.
3. Went back to Step 5. **Align DefaultUI++** opened **Fit HUD to Mainhand**.
   Closing it returned to Step 6. **HUD preview** reopened the same view.
4. Checked both pages. The previous profile already had 14 fitted positions.
   Only **Info Bar (estimated)** was checked. **Review profile import** listed
   that one change. **Create and activate** selected **Offhand HUD 2** and
   the Info Bar appeared at the top center of Mainhand.
5. Clicked **Finish Setup** and acknowledged **Offhand workspace ready**.
   Reloaded, checked both pages of `/oh dpp` and reloaded again. Fit reported
   14/14 already fitting and offered no repeat import. The Info Bar now had
   a saved anchor, so it no longer appeared as an estimate.
6. Logged out while spanned. Offhand saved `setupComplete = true`. DPP's
   saved Centered layout matched the in-game export with all 14 inherited
   anchors and the new `info.top` anchor.

## Frame measurements

A temporary read-only probe recorded live frame rectangles and anchor
points, scaled to physical pixels from the bottom left of the 4000 × 2560
canvas. Mainhand covered x = 1440–4000 and y = 6–1446. Each row gives the
measured anchor at activation and after both reloads, rounded to the nearest
pixel. All 15 rectangles fit inside Mainhand at each check.

| Frame | Anchor | X | Y | Visible during check |
| --- | --- | ---: | ---: | --- |
| Player | Bottom left | 2030 | 334 | Yes |
| Target | Bottom left | 3174 | 334 | No |
| Focus | Bottom left | 3174 | 584 | No |
| Action Bar 1 | Bottom left | 2384 | 6 | Yes |
| Action Bar 2 | Bottom left | 2395 | 102 | Yes |
| Action Bar 4 | Bottom left | 3943 | 252 | Yes |
| Action Bar 5 | Bottom left | 3887 | 252 | Yes |
| Stance Bar | Bottom left | 2652 | 160 | Yes |
| Minimap | Bottom left | 3700 | 1190 | Yes |
| Pet | Bottom left | 2122 | 279 | No |
| Target of Target | Bottom left | 3296 | 270 | No |
| Target of Focus | Bottom left | 3296 | 519 | No |
| Raid-style container | Bottom | 2720 | 209 | Yes |
| Party | Top left | 1461 | 1198 | No |
| Info Bar | Top | 2720 | 1446 | Yes |

The 14 inherited frame measurements were identical throughout. The unique
anonymous Info Bar moved from (2000, 2560) to (2720, 1446) on activation.
Its width varied from 776 to 768 and back to 776 pixels. Its top center
shifted by less than 0.001 pixel, including a check 362 seconds after
activation. All measured anchors were within 0.38 pixel of the exported
positions. BugSack showed zero errors.

This was a solo, out-of-combat check. The six hidden frames were measured
through their live frame objects. Group play, combat and other presets
remain separate checks. The original spanned profile placed several bars
and the minimap outside the initial 2114 × 1353 single window. Use a
separate DPP layout for single-display play.
