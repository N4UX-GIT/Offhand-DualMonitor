# Forever QA5 targeted regression

27 December 2026 · Forever 1.60.1.71619 · Moonweaver · 2.1.5-beta.55 zones-border-layout-qa5 · Companion 2.1.9-beta.9. OpenMap 0.8.19.2, Baganator 878, Chattynator 250. Right-side Mainhand. The [QA4 results](../forever-regression-qa4/README.md) are the baseline.

## HUD and chat

- [Initial](initial.jpg) 2405 × 1353, generated layout 7. Kept the current HUD, then disabled the addon for this character using C_AddOns and SaveAddOns. The [confirmed switch](disable.jpg) selected Modern and queued a return. [Unloaded](disabled.jpg) after reload, with chat at the lower left.
- Enabled the addon, spanned and reloaded. [The saved HUD was offered](reenabled.jpg) at 5120 × 1440 and 0.700. [Confirmation](returned.jpg) selected layout 7 and returned chat to BOTTOM (-270.7, 16.8). A temporary test key triggered the displayed return button on the clipped desktop.
- Repeated using the in-game [toggle off](toggle-off.jpg), [toggle on](toggle-on.jpg) and [confirmation](toggle-confirm.jpg) without reload. Both paths retained the original HUD until confirmation.

## Narrow workspace

The fixed-width bag needs more room than its 23% column. QA5 adjusts the shared map and bag divider at runtime while retaining the saved percentage. The adjustment applies to adjacent columns with no further horizontal subdivision and enough space for the map minimum.

- Changed to a [single 2560 × 1440 display](single-before.jpg) and accepted [Modern](fallback.jpg). At scale 0.434 the [first split reload](split-reload.jpg) showed the bag only. Opened the map with M. [Map and bag](split-open.jpg) were separated, with right edge 1120 and left edge 1122 in UIParent units. [Visible seam](split-separated.jpg).
- [Reload with both open](repeat.jpg) preserved the [gap](repeat-edge.jpg). B [closed](closed.jpg) and [reopened](reopened.jpg) the bag at the [same seam](reopened-edge.jpg).
- Returned to dual and reloaded. The [offer](dual-again.jpg) and [confirmed HUD](dual-confirmed.jpg) showed original bounds of 12–1494 and 1496–1932. Saved split remained 77%. DeSync, map and Moonweaver reported 10, 10 and 12. No new BugGrabber entry.

## Scope

301 Lua suites, 22 Python tests, bridge audit, installed provider replay and installed comparison passed. Manual selection, ignored layout writes, mirrored columns and insufficient width were covered in Lua. QA5 was tested out of combat with the existing profile. Fresh setup and full restart were last exercised on QA4. No release sign-off. The pre-test profiles and window settings were restored and temporary controls removed. QA5 remained installed. Archive SHA-256 D494ABAC191CA3848FA23EEEF7B734D8EF28A0DFD758F74227914EFD40FAC0C0. Only generated CompanionTopology and ForeverState differed from packaged files.
