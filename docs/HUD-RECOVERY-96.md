# Forever candidate 96, 20 December 2026

[Candidate 97](HUD-RECOVERY-97.md) follows up on the two additional stock anchors found here. The [bag handoff](../tests/compatibility/forever-backpack-release-hud96.json) and [restart](../tests/compatibility/forever-workspace-restart-hud96.json) records for 96 are historical.

The private artifact is Offhand 2.1.5-beta.53 hud-recovery-96, SHA-256 `85d2b3c538a3bccb42010743ba654b300d16891526ddb937ac05a1e87a9af5b9`. The previous [candidate 88](HUD-RECOVERY-88.md) was retained. Three 2560 × 1440 landscape displays were connected. These live runs used the 5120 × 1440 pair with the right screen as Mainhand and a maximized single window. The client was Forever 1.60.1.71542 with Companion 2.1.9-beta.9. Coordinates below are physical pixels from the lower left.

## Blizzard handoff

The 14:32 screenshot shows the refresh prompt after disabling DPP on a span. At 14:32:26 the active row was still the DPP-generated Modern copy. The player was at x=1922 and the primary chat at x=42, entirely left of Mainhand's x=2560 boundary. The serialized player, target, focus and chat rows were all flagged default and still held native single-window anchors. The equipment, action and minimap frames were already on Mainhand. The earlier panel persistence checks on 92 did not establish correct HUD placement.

Temporary insets in 93 left the rendered player and chat on the wrong screen. Version 94 moved those frames but a frame observer caught a reset on the first update after Edit Mode exit. Version 95 handled exit but switching directly to Modern reset the player and the lower action bar until the next layout pass. Version 96 also handles a native layout selection without a resize. It compares the saved entry and the frame's live point against Modern, applies only the monitor displacement and respects current ownership, scale and custom points. The editor can reset the defaults while showing or hiding. Those transitions get a synchronous check. No protected layout save or automatic click is required.

On 96 the first DPP Centered action button at 14:57:33 was x=3543. Player was at x=3236 and DPP chat at x=2602. After disabling DPP the following native frame positions were recorded in physical pixels. The point origin is the outer frame, including any transparent margins.

| Time | Layout and state | Player | Chat | Action button 1 |
| --- | --- | --- | --- | --- |
| 14:57:48 | DPP copy, refresh prompt open | 3202,300 | 2602,174 | 3119,2 |
| 14:57:49 | Blizzard Edit Mode | 3202,300 | 2602,174 | 3119,2 |
| 14:57:51 | Edit Mode closed | 3202,300 | 2602,174 | 3119,2 |
| 14:57:52 | Direct selection of Modern | 3202,300 | 2602,174 | 3119,2 |
| 14:57:53 | First Modern preview | 3202,300 | 2602,174 | 3119,2 |
| 14:57:54 | Modern after exit | 3202,300 | 2602,174 | 3119,2 |

Target and Focus in both previews were at 4200,300 and 4464,318. The first sampled update already had the correct Player and chat. No change to either was recorded at either preview exit or when switching rows. [The simulation](../tests/forever-modern-preset.lua) also checks Mainhand on either side, the scaled Focus point, manually placed chat, combat guards, other characters and controller ownership.

## Other changes

- DPP 0.8.7 positions its cooldown stack independently of its later pet and stance bar measurements. The bridge uses a verified pair of anonymous holders and the DPP Screen zone. It follows the first attached viewer in order, preserves stored positions and skips controller ownership. An offset from Offhand cannot trigger the paired clear-and-set hook on its own.
- The Character panel now recommends a scale when the full visible footprint would not fit on the destination. It leaves the scale setting alone. The [simulation](../tests/workspace-scale.lua) reproduced the 800 px rejection and retried successfully at 90%. The advice is localized. The reporter's hardware and saved window remain unconfirmed.
- Keyboard keep-open now recognizes NUMPAD keys with or without modifiers. Controller PAD bindings stay excluded. See [keyboard](../tests/workspace-toggle-keys.lua) and [Back](../tests/gamepad-workspace-back.lua) simulations. No controller hardware was used.

## DPP investigation

With the Centered profile, 89 moved cooldowns into position earlier. One later update still put Essential and Utility at x=2472 and x=2520 across the seam. A temporary observer on 90 captured DPP Layout/Layout.lua line 310 reapplying a piece after a size change. A full layout earlier in the same frame as the size change had already consumed the first response. Candidate 91 covered that sequence in two live span runs and showed the rendered Valley of Heroes, map label and player marker after reload. In a separate spanned reload the stack attached later, so 92 also schedules one read in DPP's own queue after registration. No vendor files were changed.

### Candidate 92 observations

At 14:31:37 on DPP 0.8.7 the small map was (2594,660) 516 × 348 before Apply, after Apply and during the Blizzard Edit Mode entry and exit. The content was 1814 × 1210. After a spanned reload at 14:32:04 the same map frame was present and the content differed by a single pixel on x. M closed it. The actual rendered terrain check was on 91.

At the first 5120-wide sample on 92, the display transition was still pending. Cooldowns were at x=1230 and 1278, the personal display at 734, chat at 42 and the DPP player at 743. The first settled sample 656 ms later had Essential at x=3724, Utility at 3772, resources at 3228, chat at 2602, player at 3236 and the first action button at 3543. Both cooldown centers match Mainhand x=3840 to within rounding. No later sampled seam jump during that resize or Edit Mode. The next sample was 953 ms later. During the separate spanned reload, initial viewer positions still preceded registration. On update 3 the cooldowns were already aligned, and on update 4 chat reached Mainhand. A private addon sampled geometry on frame updates and separately recorded provider notifications. These samples cannot prove what appeared during the loading screen.

The resize still has long frames. An isolated replay using installed DPP source and synthetic measurements increased the solver count from 9 to 206 when the chat input moved from native to projected coordinates. DPP also ran multiple layout passes in one update during the live resize. This does not quantify attribution of the live stall. Keep the native chat read window and avoid restarting the small-bar solve. The DPP to Blizzard change was tested separately on 96.

## Standard panels on candidate 96

On Modern, 14:58:09 to 14:59:24, a private QA addon opened the real Blizzard panels, simulated each drop through Offhand's drag-stop handler, closed and reopened the panel and compared its position and size. These were live panel interactions with simulated drops. They do not cover mouse hit testing. Spellbook and Talents use the same parent. The observer differentiated the two pages by the visible Spellbook child. The spell and talent pages were reached in both runs. Each settled rectangle below matched the rectangle after reopening. Character was separately moved in both directions at 15:01:27 to 15:01:28.

| Window | Mainhand x,y width × height | Offhand x,y width × height |
| --- | --- | --- |
| Character | 2752,661 757 × 581 | 120,709 757 × 581 |
| Spellbook | 2752,378 692 × 864 | 120,426 692 × 864 |
| Talents | 2752,392 1462 × 850 | 120,440 1462 × 850 |
| Group Finder | 2752,600 550 × 642 | 120,648 550 × 642 |
| Map | 2579,730 1242 × 641 | 24,14 2521 × 1301 |
| Social | 2752,432 492 × 810 | 120,480 492 × 810 |
| Collections | 2752,515 844 × 727 | 120,563 844 × 727 |

OpenMap 0.8.19.2 with widenForLog enabled recovered on Mainhand at 2574,71 and on Offhand at 14,71 with the same 2531 × 1340 bounds. Collapsing the quest log produced 329,71 1902 × 1340. It matched after reload at 15:00:18. Reopening the log returned to 14,71 2531 × 1340. Separate provider replays covered both values of widenForLog.

## Backpack and restart checks

The handoff used Blizzard combined bags, Baganator 876 and Syndicator 296. A temporary addon activated the provider close button. The bag key was pressed through the client.

- 15:00:21 Blizzard combined bag at 2030,14 516x416. Enabled Baganator while the native bag was visible. At 15:00:32 and 15:00:40 before any bag input, Baganator was at 2022,14 523x574 and the native bag was absent.
- 15:00:40 to 15:00:42 the bag remained at 2022,14 523x574 across pressing B, bound to OffhandWorkspaceToggleKey with keep-open enabled.
- Provider X hid the panel at 15:00:43. Still closed after reloading at 15:01:06. B reopened it at 2037,26 523x574 at 15:01:07, flush with the seam. After the next reload the measured x was 2022.

The restart used Companion 2.1.9-beta.9, OpenMap 0.8.19.2, Baganator 876 with Syndicator 296, Chattynator 250 and native Blizzard panels. The game process changed from 37620 to 36924. Two 2560x1440 monitors with Mainhand on the right. Compared the Chattynator window referenced by its hyperlink handler. Physical pixels rounded to the nearest integer. Windows overlap intentionally in this test. No new recorded Lua errors.

- At 15:01:28 OpenMap expanded at 14,71 2531x1340, Baganator at 2022,26 523x574, Chattynator at 1979,36 521x1380 and Character at 120,709 757x581. Each matched after reload at 15:01:38.
- C closed Character without affecting the other panels. After reloading it remained closed at 15:02:03. The other three positions matched. Group Finder at 120,648 550x642 and Collections at 120,563 844x727 were open. Returned to a maximized window, logged out at 15:02:55 and relaunched through Battle.net.
- At 15:07:08 after login on the new client and re-spanning, before opening any panel, OpenMap with the log expanded was at 14,71 2531x1340, Baganator at 2022,26 523x574, Chattynator at 1979,36 521x1380, Group Finder at 120,648 550x642 and Collections at 120,563 844x727. Character stayed closed. C reopened it at 120,709 757x581 at 15:07:09 with the other five still in place.

## Limitations and cleanup

Directly selecting Modern on 96 reset PersonalResourceDisplayFrame to x=1948 and ExternalDefensivesFrame to x=2329 on update 490. The editor preview still had those positions. They returned to x=3228 and x=3609 on update 666. The proc overlay was at 3717,597 with a 246 × 246 frame centered at 3840,720. The status manager itself was on the seam while the visible secondary status container was at 3119,61. This candidate documents the Player and chat correction. The two resource and defensive anchors require follow-up.

The fresh span after restart had early display and scale notifications with Player still at x=708. Later notifications in the same second had x=3202. It remained there from 15:06:57 through 15:07:09. With DPP enabled, a spanned reload initially reported chat at x=42 during registration. At update 4 it was at x=2602. These are internal measurements. They do not establish whether users could see the intermediate positions.

Isolated replays covered 20,304 DPP stock and saved cases, 2,256 Daylight role copies and 11,280 EllesmereUI selections on 1,128 simulated spans. EllesmereUI used its own fallback 280 times and the bridge kept 140 Healer Hub pet bars on Mainhand. Portrait hardware, other clients, live combat, controller input and the exact configurations of community reporters remain unverified on this build. The shared knowledge project had declaration gaps. These measurements are from the installed client, out of combat.

The game exited at 15:08:36 with DPP active and Modern selected. The private observer recorded 368 samples, no Lua errors and no changes to the five original layout exports. The observer was removed and all 135 protected files matched their pre-test hashes. No external posts or publication.
