# Maintaining DefaultUI++ support across releases

The Offhand addon handles in-game fitting. Developers check releases in CI.
Companion has no DPP permissions or responsibilities. It does no discovery,
file inspection, notifications, downloads, backups, patching or restoration
for DPP.

## Using the Forever candidate

With stock 0.8.5, Offhand follows the six standard layouts and the Tank,
Healer and Damage previews on a calibrated span. The bridge adjusts verified
frame anchors temporarily, including the raid container, and checks again
after DPP finishes placing the grid and bar art. Returning to one screen
releases those adjustments. DPP retains ownership of manual positions.
The separate profile review below is still available for saved changes
and estimates such as the anonymous info strip.

For this post-Beta 52 candidate on Forever, finish or close DPP setup
with your preferred layout active. Open `/oh dpp preview` or use Step 6
in `/oh wizard`. Choose **Fit HUD to Mainhand**. Compare the numbered
frames, uncheck anything you want to leave alone and review the proposed
import. Only **Create and activate** creates a profile. Select the original
profile in DPP to go back. Revisit Fit after changing presets or displays.
A version update never triggers an import.

On a 32:9 span, DPP can size General chat for the entire window after
each layout change. For an untouched preset, the Fit review can offer
the chat dimensions for Mainhand as part of the new profile. Check the
width and height in the review before activating it. Chat windows that
you resized or adopted from Edit Mode keep their own settings. The
[custom HUD test report](CUSTOM-HUD-LIVE.md) records which paths were
checked on the live client.

### Changing monitors with an existing profile

The dual-landscape QA build remembers the Mainhand rectangle for each
position saved by a verified Fit import. Changing sides or scale can
then preserve each frame's distance from its original edge or center.
Moving a frame in DPP takes that position out of automatic adjustment.
Older Centered copies have no rectangle. Offhand checks the saved band,
upper bar, right bar and Info Bar together before inferring one. If the
preview still looks wrong, select the original DPP profile from before
the first import and run **Fit HUD to Mainhand** from there.

At 32:9, DPP 0.8.5 uses a center column for some anchors. The menu and
bags follow their verified anchors temporarily. Saving both would change
the band arrangement. Review the estimated Info Bar and damage meter
before activating a new profile. Focused keeps its separate meter dock.
Compact keeps its combat-only meter and moves its mouseover menu and bags.

The offline stock replay covers both sides of 5120 × 1440 and 4000 × 2560
at two scales across all nine 0.8.5 presets. Synthetic cases cover switching
from a portrait workspace, an already compressed Centered copy, displaced
raid and stance rows, repeat Fit and manual edits. The [dual-landscape live
pass](DPP-DUAL-LANDSCAPE-LIVE.md) confirmed activation and reload persistence
on all nine fresh profiles. It also reproduced a missed legacy Centered
repair and frame overlaps in seven presets. The [landscape-fit retest](DPP-LANDSCAPE-FIT.md)
verified the corrections on the same setup. The [window recovery follow-up](DPP-WINDOWS-RECOVERY.md)
covers fresh and existing profiles, the Tank tooltip and a switch back to
Blizzard chat. The portrait pass below covers the earlier build only.

With a supported provider, **Align DefaultUI++** and `/oh dpp` open the
same Fit preview. Step 5 offers this shortcut once the character's
keyboard and mouse layout is active. **Next** still leads to Step 6.
**Current HUD** includes temporary adjustments. The two diagrams can
match when an import would save positions that Offhand already displays.
**Review profile import** lists the selected positions across all pages.
Use **Back** to revise them or **Close** to leave the profile untouched.

Stock 0.8.5 computes drag targets from its own placement data in
`Layout/Mover.lua` (`rectOf`, `sync`, `mountCanvas`). Its independent
`/dpp move` editor still uses the full window. Offhand releases temporary
offsets there to keep frames under their drag handles. For a repeat Fit,
allow DPP's pixel snapping tolerance on existing bounds only. A saved
bottom edge of 4.571428 against 4.571429 UI units on Forever 1.60.1.71542
previously produced an unnecessary 2.430961-unit move.

On December 18, 2026, a live Forever 1.60.1.71542 check with stock DPP
0.8.5 used a 4000 × 2560 span and a right-hand 2560 × 1440 Mainhand.
After reload, `/oh dpp` showed the fitted HUD on Mainhand. All 14 previously
imported elements fit, including Action Bar 1. Only the estimated Info Bar
was selected for placement. Review and Create both showed the gold outline
and arrow during this session. The client disconnected during the final
repeat of Review. Companion restored the single-display window. No new
profile was activated. The Step 5 shortcut and activation were exercised
in Lua tests. A [second live session](DPP-WIZARD-LIVE-20261218.md)
verified the Step 5 shortcut, profile activation and all 15 frame positions
across two UI reloads.

The [nine-preset live pass](DPP-PRESET-LIVE.md) checked this candidate
from activation through reload. All 140 saved positions fit immediately,
including the role presets and the Bottom, Side and Compact group grids.

For a raised **Centered** bar from an earlier Offhand copy, review
Action Bars 1 and 2 together in **Fit HUD to Mainhand**. In forever-17
Fit recognizes profiles named `Offhand HUD` or `Offhand HUD <number>`
when both saved vertical offsets still match the standard menu-relative
band and default second row. It centers and lowers the pair together,
keeping their spacing. A manually raised second row skips this correction.
**Copy from Mainhand** remains available for a compatible Blizzard layout.
Check the preview before creating the new profile.

The [adapter](../Bridges/DefaultUIPlusPlus/Layout.lua) checks the DPP
version, enabled module versions, profile export and required methods.
The candidate recognizes stock 0.8.2, 0.8.4 and 0.8.5. Each module and
the exported profile must match the running core. Other versions need review.
On a shorter Mainhand below the top of the canvas, Fit offers to center
the default top info bar at the top of Mainhand. Its preview size is an
estimate because the bar grows with its feeds. A custom placement or a
right-side bar is left alone. Review the minimap separately. The older
0.8.2 file patch trial is unnecessary and does not support newer releases.

With these versions, Fit projects the active preset from the full canvas
onto Mainhand. Other saved positions that fit stay put. The six regular layouts
use the measured offsets from their respective screen edges or center.
Focused uses the preset's 40 percent character height. Role presets use
the same zone checks on 0.8.5 and retain the general containment check
on earlier supported builds. Once DPP confirms the saved offsets, closing
the preview releases only the remaining temporary placements. A DPP screen matching Mainhand
already gets the containment check, avoiding a second translation.

The [preview](../Bridges/Shared/HUDPreview.lua) and
[import review](../Bridges/Shared/HUDProfiles.lua) share the same proposed
coordinates and revalidate before activation. Unknown versions or missing
capabilities block the affected transfer. Use `/dpp move` for manual edits.

## Switching back to one screen

Before activating a fitted copy, note the original profile name shown in
**Review profile import**. After **Restore Window**, type `/dpp` and choose
**Profiles → Current profile**. Select the original one-screen profile.
Use the same menu to select the fitted copy after spanning again.

With DPP 0.8.5, Offhand temporarily translates recognized Fit positions
into the restored window. This keeps the fitted copy selected. For older
Centered copies with incomplete records, Offhand also checks the bar
geometry before recovering missing positions outside the window. A
manual change to a recorded position takes precedence. Use the original
profile for a permanent one-screen layout or to edit with `/dpp move`.

On restore, a tall Chattynator 250 workspace window can cover both the
minimap and bags. Offhand can move that window to the left when the
space is clear. It preserves the size and returns the window to the
workspace on the next span unless you move it yourself.

Applying a linked Blizzard HUD leaves the DefaultUI++ profile in place.
**Copy From** copies settings and is unnecessary for switching.
See the [live findings](BETA52-LAYOUTS.md#combined-forever-run-on-17-december-2026).

## Limits

- Fit also checks Target, Focus, Pet, Target of Target
  and Target of Focus when no unit is present. A **hidden** row uses the
  named frame's measured bounds checked against its screen or center
  column anchor. Missing or inconsistent bounds stay unavailable. Check
  these frames again when visible. If a unit appears during review, check
  the refreshed preview before activating. Copy still uses visible units.
- Custom bars, the raid grid, chat, cast bars, side bar reflow and collision
  decisions outside these roots still need visual review. Bottom may retain
  different spacing around chat than a fresh single-display solve.
- Compact's stock loose XP holder has no public name. The preview labels
  its default strip as estimated, centers it and reserves clearance for the
  stance and pet row. The stock strip keeps its full width. Offhand skips
  a user-positioned strip. Review the result if selecting only some rows.
- The reporter confirmed positioning after [trial 3](COMPATIBILITY.md#december-14-defaultui-mainhand-trial-3).
  That trial changes six DPP files and can disappear on reinstall with the
  same TOC version. Stock DPP has no reviewed API for replacing its solver
  viewport or miniature. Offhand leaves native `/dpp setup` unchanged.
  The [patch tools](../scripts/dpp-mainhand-qa/README.md) remain developer QA only.
  [CurseForge skips automatic updates](https://support.curseforge.com/support/solutions/articles/9000198422-addons-faq)
  for Modified and Working Copy installations. Offhand requires no changes
  to installed DPP files.

## Reviewing an update

1. [CI](../.github/workflows/ci.yml) checks the [publisher](https://www.defaultui.dev/)
   version on ordinary CI runs and warns on a mismatch or unavailable metadata.
   Run `python scripts/check-dpp-release.py` for a strict comparison. This
   checks metadata only. Confirm the [release files](https://www.curseforge.com/wow/addons/defaultui/files/all)
   and inspect source changes, including same-version repacks.
2. Compare the stock solver, presets, frame registration, module versions,
   status kits, profile schema, codec and import methods in isolation.
   Update the adapter and reviewed test inputs together. Keep unreviewed
   provider code out of the test runner and addon package.
3. With a reviewed stock folder, run
   `python scripts/dpp-mainhand-qa/stock.py <DefaultUIPlusPlus-folder>`.
   For the QA installation, append `--originals <trial-3-backup>` to substitute
   the six original files in temporary staging. The
   [stock replay](../scripts/dpp-mainhand-qa/stock.lua) uses hash-checked
   solver inputs, nominal kits, mock frames and synthetic profiles.
   Run `python scripts/test-hud-profile-providers.py <Forever-AddOns-folder>`
   for the separate pinned transfer replay. Run the project compatibility
   and bridge checks. The patched replay cannot qualify stock DPP.
4. On stock DPP compare all nine presets on clean and customized profiles.
   Check hidden units, Player and Target, stance and XP clearance, left
   and right displays, UI scales, cancellation, application, reload, combat
   and unspan. Verify the original profile remains usable. Record simulation,
   reporter and client evidence separately. Ship reviewed compatibility
   changes with ordinary Offhand releases.
