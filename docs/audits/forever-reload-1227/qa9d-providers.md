# Forever QA9d · four addon updates and loading art

29 December 2026 · Windows · Forever 1.60.1.71619 · Companion 2.1.9-beta.10 · Offhand 2.1.5-beta.55 `zones-border-layout-qa9d`

The installed package SHA-256 is `a59f97f49a20f985cf812c1550a87869eafb4e04ee3f9f37698640873e682f43`. [Live measurements](qa9d-live.csv) · [Changes relative to the combined QA9b source](qa9d.patch) · [Earlier review of the four archives](qa9b-release.md)

## Why the loading screen changed

Forever centers its loading art and progress bar on the client surface. The visible desktop has two 2560 × 1440 displays. With an ordinary 5120 × 1440 span, the middle of the illustration is at the seam. With **Align Gamepad Aim**, Companion builds a wider window with equal space on either side of Mainhand. It clips the additional 2560 pixels on the side opposite the workspace. The 7680 × 1440 window now has its midpoint at the center of Mainhand. The illustration fits there and the outer border occupies the visible workspace. This also worked with keyboard input.

The relevant implementation is `ForeverControllerAim.TryBounds` in `Companion/Source/Program.cs`. It adds twice the larger horizontal overhang to the game width. This feature was already present in Companion. No QA9d Lua change controls loading art. On the left display I observed the full illustration and centered progress bar when it was aligned Mainhand, border when it was the aligned workspace, and a cut illustration with alignment off. The padded surface has 50% more pixels. GPU cost was not measured. The same outcome depends on the actual monitor sizes, clipping and artwork.

## Test design and observations

The four requested updates ran together with the normal addon selection, subject to the deliberate backpack switches below. Books ran first. A temporary local observer invoked the providers' own UI entry points and sampled visible frame rectangles out of combat. The backpack checks used the bound B key and actual close button. This was an attended keyboard test. Align Gamepad Aim changes display geometry independently of input mode.

| Sessions | What ran |
| --- | --- |
| 1–4 | QA9b, Books on Map Forever 3.0.0, Manners 1.17.3, DungeonsForever core 2.3.1, Baganator 879 and Syndicator 296. Right aligned, right ordinary, left ordinary, left aligned. |
| 5–7 | QA9b, left aligned. Native backpack to Baganator, keep-open, explicit close, reload, reopen. |
| 8–11 | QA9c with both Manners fixes and the already installed DungeonsForever 2.3.3 core restored. All four display configurations. |
| 12–16 | QA9c. Native bag returning after a close, then a controlled native close. Separate Books intro completion on aligned and ordinary right Mainhand. |
| 17–23 | QA9c with the two additional Lua files staged for QA9d. Both unpadded intro transitions, aligned left, and open and closed provider switches. |
| 24–27 | Packaged QA9d after restarting Forever. All four display configurations with Books 3.0.0, Manners 1.17.3, DungeonsForever 2.3.3 and Baganator 879. Each included intro completion, replay, Skip, library, update panel, Manners options, ledger and editor, DungeonsForever UI, map and backpack. |
| 28–31 | Packaged QA9d, right aligned. Native handoff, keep-open, explicit close, disable and re-enable. |

Coordinates below are physical pixels from the bottom left of the **whole game window**, including invisible padding. The editor follows the player's saved placement, including when that placement is on the workspace. Its coordinates were checked against the two actual displays.

| QA9d session | Mainhand | Align | Mainhand x | Workspace x | Intro and library center x | Ledger left | Editor left | Backpack left |
| --- | --- | --- | --- | --- | ---: | ---: | ---: | ---: |
| 24 | Left | Off | 0–2560 | 2560–5120 | 1280 | 52.50 | 4589 | 4523.71 |
| 25 | Left | On | 2560–5120 | 5120–7680 | 3840 | 2612.50 | 5869 | 7083.71 |
| 26 | Right | Off | 2560–5120 | 0–2560 | 3840 | 2612.50 | 4589 | 1963.71 |
| 27 | Right | On | 2560–5120 | 0–2560 | 3840 | 2612.50 | 4589 | 1963.71 |

### Books on Map Forever 3.0.0

Checking a settled intro missed the problem. Session 16 on right Mainhand showed an opening center of 2560, a later center of 3840, then 2560 in all ten closing samples. The library itself was at 3840. The new frame was outside Offhand's five existing anchors. In `modules/Intro.lua`, replay resets CENTER and Shrink resets it on every animation step. With both endpoints centered, the provider writes a zero offset from the full window.

The new bridge watches this frame separately, detects command replay, and briefly watches for a pending automatic launch. It refits the default each time the provider resets it. Custom offsets and animation timing stay under Books' control. The 12 available automatic-launch samples in session 24 centered at 1280. I used Books' temporary character intro-pending flag with the existing account. The QA9d replay samples on all four spans stayed centered through the fade. The capture sampled the animation at intervals.

### Manners 1.17.3

The default ledger uses 40 divided by local scale on both axes. At 1.25 the actual offsets are 32. The old literal check missed the ledger on three of four configurations. Offhand now recognizes the scaled default and yields to a character's saved ledger window.

The saved prompt offset was CENTER (1422, −416). With aligned right Mainhand, its left edge at 5562 and the editor's at 5869 were outside the visible x range of 0–5120. A reversible screen clamp projects an entirely hidden prompt back onto the visible span when the original position fits there. The new left edges are 4282 and 4589. The original anchor and saved offsets matched before and after opening the editor. No correction applied to the visible custom offsets on the other configurations. This protection requires adjacent full-height displays and a recognized, unmodified anchor without a competing clamp.

Manners populates the editor from the displayed center. Explicitly using Set, Enter or a nudge can save both displayed coordinates, even after changing a single axis. Tests opened and closed the editor without applying changes. Physical resize and combat prompts remain untested.

### DungeonsForever 2.3.1 and 2.3.3

The handbook, orb, zone list, filter and settings fit Mainhand. The map opened through `DF_NS.OpenWorldMapSafe` on the workspace with OpenMap 0.8.19.2. No DungeonsForever bridge change was justified. The original flagged 2.3.1 core was checked on QA9b. The local 2.3.3 core was restored and used for QA9c and QA9d. The separately installed modules had their own versions. The client also enabled additional DungeonsForever modules during testing. Optional modules, setting a waypoint and deferred combat opens were not individually tested.

The map height changed from about 1385 px in session 1 to 1002–1004 px after narrowing the window. OpenMap's saved window and size were reset to false and scale to 1. Its own `Map/Window.lua` lines 152–158, 202 and 259–262 implement this reset when the saved title is off-screen. The starting saved x and scale project to about 5143 px, past the new 5120 px width. No live call stack isolated the trigger. The original saved map file was restored. A switch to a narrower span with a saved position outside the new surface warrants a separate OpenMap control.

### Baganator 879

Closing Baganator cleared its replacement snapshot but left the native open flag. Disabling Baganator then reopened the combined bag in sessions 12 and 14. The change clears native visibility only on retirement of a previously recorded, closed replacement with a single recognized owner. It preserves positions and the ability to switch back while open. Sessions 18–21 verified both reverse-switch outcomes with the staged code.

On QA9d, B opened the native bag at (1963.71, 857.25). Baganator opened before bag input at (1963.71, 687.94). With keep-open temporarily enabled, B left those bounds unchanged. After X, the native bag stayed closed on disabling Baganator and the replacement stayed closed on re-enabling it. The original keep-open preference was restored.

## Verification and limits

All 479 samples across 31 UI sessions, including 170 from packaged QA9d, recorded zero current-session BugGrabber errors, forbidden or blocked addon actions, observer failures and Offhand resilience issues. In the CSV these are the four values in `signals`. Rectangles are left, bottom, width and height. The anchor fields are the saved and live x and y, the two horizontal clamp insets and the local scale. Empty cells mean the observer did not record a visible frame. Two server disconnects occurred after sampled work. Testing resumed on the same character, using the saved session log to exclude stale clipboard readings.

The combined package passed 309 Lua suites, 18 checker tests and comparison against the installed files. The separate development and main worktrees passed their own suites. The main tree lacks the Manners bridge, so the complete change set is in the combined QA source, the development tree and the linked patch. Fresh strict release receipts for the backpack and workspace restart are still required for this package. Previous QA9b receipts remain historical. Provider-change notices remain enabled.

Forever was closed. The temporary observer was removed. The original 22 addon selections, layout files, tracker setting, chat placement and Companion settings were verified, including right Mainhand and Align Gamepad Aim enabled. The four primary addon profiles and saved OpenMap geometry were restored. DungeonsForever's auxiliary modules retained their normal automatic cache updates. No third-party addon code was patched.
