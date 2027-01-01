# Temporary HUD recovery on Forever

27 December 2026 · Forever 1.60.1.71619 · Offhand 2.1.5-beta.55 zones-border-layout-qa3 · Companion 2.1.9-beta.9

The saved Offhand layout placed the game HUD on the right half of a 5120 × 1440 desktop. After a resize, the protected Edit Mode layout could stay active while the viewport had already changed. A hardware confirmation applies the original HUD outside combat. The return prompt requires the saved span and an unchanged layout selection.

## Live checks

- During development, the 2544 × 716 window offered Modern while Offhand layout 7 was active. A real click selected preset 1, centered the bars and moved overlapping chat left. The temporary selection survived a reload. See [offer](offer.jpg), [fallback](fallback.jpg) and [reload](reload.jpg).
- The first return at UI scale 0.700 exposed a false mismatch against 0.640. Comparing uniform changes in UI units fixed the return offer. See [return prompt](restore-card.jpg).
- Final repeat with the dual configuration loaded, before reloading the new single-display configuration at 2560 × 1440 and 0.640. [Before](split-before.jpg) and [after](split-result.jpg) a mouse click on Apply Layout show layout 7 changing to Modern 1. [Action bars](split-centered.jpg) centered on the screen. DeSync, map and Moonweaver reported 10, 10 and 12 throughout the settled readings.
- Returning to 5120 × 1440 at 0.700 offered the saved HUD. A temporary QA key binding clicked the visible confirmation button because the window was clipped. [Readback](dual-return.jpg) showed layout 7, cleared recovery state and the same font sizes. Chattynator still reported the lower-left anchor. Exact chat offset restoration remains unverified.

The test helper was removed and pre-test Offhand data and chat anchor restored. No full release pass, combat check or fresh installation on this revision. Local checks passed 301 Lua suites, 18 checker tests, 4 bridge tests, the bridge audit and installed comparison.
