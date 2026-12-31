# Review 7 follow-up · Forever backpack and workspace restart

31 December 2026 · Private Windows QA · Forever 1.60.1.71619

**Both live checks passed.** The six window rectangles matched after a
normal reload, an interrupted restore and a full process restart. Explicitly
closing two windows left the other four in place through another reload.

## Setup

The addon was `desk-review7-fix1` from the [Review 7 follow-up](website-desk-release-readiness.md#follow-up-on-the-guide-and-map)
at `88903c82`. The installed QA10i baseline differed in the setup, map,
panel, locale and integration files. Backed it up before temporarily staging
all 305 ZIP entries. Used the same portable Beta 11 executable as in the
[R6 pass](first-map-qa10i-r6-b11.md).

| File | SHA-256 |
| --- | --- |
| Offhand 2.1.5 Beta 56 ZIP | `682f276c169c8b64a20d8f89b4383fdfa469fc204ce6a95871f090609d66e332` |
| Companion 2.1.9 Beta 11 EXE | `0603d9d58b0e31a698e47c1b85f450a025824c6c038fd087039ff793df5f28aa` |

Two of three connected monitors, 5120 × 1440, right Mainhand and left
workspace, both at 100% display scaling. Keyboard, Align Gamepad Aim off.
OpenMap v0.8.19.2, Syndicator 296 and Prat 3.9.117. Chattynator was
temporarily disabled. Baganator 879 started disabled. Two unused native
chat slots had no messages or channels. The temporary observer used the
native drag-stop callback to save each test position. This run exercised
persistence. Physical chat dragging and a real Guild tab remain open.

## Results

Times are local. The [123 panel samples](review7-forever/panels.csv) and
[85 chat samples](review7-forever/chat.csv) contain geometry and state only.
Each rectangle uses physical pixels from the bottom left of the full
window, in left, bottom, width, height order. Compare the session 3
`leave` rows against the corresponding `t5` and `t16` rows. The maximum
difference was 0.00 pixels at the recorded two-decimal precision.

| Window | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| OpenMap | 15.75 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 1328.72 | 43.74 | 627.03 | 1331.97 |
| Baganator | 1963.71 | 687.94 | 572.25 | 735.00 |
| Character | 118.13 | 651.00 | 828.19 | 635.25 |
| Western chat | 537.60 | 748.80 | 564.37 | 157.50 |
| Eastern chat | 3507.20 | 864.00 | 465.94 | 157.50 |

- **Sessions 1–3.** With the native backpack closed the enable guard declined.
  Pressed B and enabled Baganator with the native backpack visible at
  18:34:57. Baganator opened automatically on the workspace by 18:35:07.
  With keep-open enabled, B retained the rectangle at 18:35:33. Triggered
  the bag's close button. The bag remained closed at 18:35:55 after reload.
  B reopened it at the same position and size. Restored normal toggling.
- **Sessions 3–4.** Placed both test panes, used the placement plan for
  Character and opened it above the map. The six reference rectangles at
  18:36:38 matched at 18:36:48 and 18:36:59.
- **Sessions 5–6.** The one-shot test key triggered a second reload at
  18:37:10. The observer recorded pending restoration with the bag, map
  and Character still closed. All six matched at 18:37:20 and 18:37:31.
- **Session 7.** Exited Forever fully, verified process exit and relaunched
  through Battle.net. Companion automatically spanned the replacement
  process. All six matched at 18:39:07 and 18:39:18 before any panel input.
- **Session 8.** Closed the eastern test pane and Character, then reloaded.
  Both remained closed at 18:39:56 and 18:40:07. The western pane and
  the three other rectangles matched through exit.

The earliest samples included temporary chat coordinates. On the normal
reload the east pane matched by `t1` and the west by `t3`. On restart both
matched by `t0.2`. The [earlier run](first-map-qa10i-r6-b11/release-chat.csv)
also shows intermediate positions. A frame's coordinates alone cannot
establish a visible flash.

The observer reported no Lua errors, blocked or forbidden actions,
resilience issues or sampled bridge errors. No gameplay or transactions
were performed. The knowledge query returned guidance only. The installed
sources and live observations supply the evidence for these checks.

## Verification and cleanup

Before restoring the original installation, ran the compatibility checker
with the installed Forever path, candidate ID, ZIP, `--require-fresh-live`
and `--require-unchanged-providers`. Both records matched, with zero installed
differences and zero of 145 provider sources requiring review. All 315 Lua
suites and 18 checker tests passed. The separate OpenMap release comparison
and 10 reviewed provider replays passed through v0.8.19.2.

Closed both QA processes, removed the observer and its saved state from
the installation and restored QA10i, the original 22 addon selections,
both chat slots, layouts, media, profiles and Companion settings. Two
inventory checks matched all 720 protected files. The desktop reservation
was released. No runtime changes were needed in this pass.

The archived [backpack](review7-forever/forever-backpack-release-fix1.json) and
[workspace](review7-forever/forever-workspace-restart-fix1.json) records
cover this ZIP. The [chat follow-up](review7-chat-draw.md) repeated both checks on fix3.
[Remaining checks](../BETA56-READINESS.md)
include other display arrangements, physical devices and gameplay.
