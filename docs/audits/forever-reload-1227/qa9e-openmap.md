# Forever QA9e · OpenMap reset after removing aim padding

29 December 2026 · Forever 1.60.1.71619 on Windows · OpenMap v0.8.19.2 · Companion 2.1.9-beta.10 · Offhand 2.1.5-beta.55

**Result.** QA9d lost the saved map geometry on both ordinary spans. QA9e preserved it in all eight combinations, including the four Offhand-disabled controls. [Measurements](qa9e-openmap.csv) · [Changes from combined QA9d](qa9e.patch) · [Original observation](qa9d-providers.md)

## What happened

The saved map belonged to the right workspace on a 7680 × 1440 aligned span with left Mainhand. Its TOPLEFT point relative to BOTTOMLEFT was (2706.57527, 742.00020), at a scale of 1.44769144 and a size of 1024 × 729. Its left edge in UIParent coordinates was 3918.29. The two displays each covered 2560 × 1440 pixels.

Removing Align Gamepad Aim narrowed the window to 5120 × 1440. With Offhand enabled, UIParent measured 3900.95 units wide. OpenMap first placed its left edge at x = 5142.75 pixels. In the installed OpenMap Map/Window.lua, OffScreen checks whether fewer than 40 UI units of title remain at the right edge. Apply queues ResetWindow for the next frame. A subsequent workspace move cannot cancel that callback. The observer recorded 12 invocations during each affected opening. These are repeated callbacks for a single visible loss of position, scale and size. OpenMap set window and windowSize to false and windowScale to 1.

With Offhand disabled, UIParent measured 4266.67 units across the same 5120 pixels. The saved left edge landed at x = 4701.94 and passed that check. The map extended to x = 6480.86. Some of it was outside the normal window or in invisible padding on right aligned Mainhand. Offhand cannot dock the map while disabled. The controls establish the effect of the effective scale on this installation. They do not establish that OpenMap can never reset on its own.

## Matched openings

Each number identifies a session in the CSV. Each disabled run used the character addon switch followed by a UI reload. OpenMap remained enabled throughout. Mainhand and alignment were selected in Companion and checked against its generated geometry. With Offhand disabled the observer marked its metrics as disabled.

| Mainhand | Align Gamepad Aim | Offhand | QA9d | QA9e |
|---|---|---|---|---|
| Right | Off | On | 4 · reset | 18 · preserved |
| Left | Off | On | 5 · reset | 11 · preserved |
| Right | On | On | 1 · preserved | 22 · preserved |
| Left | On | On | 8 · preserved | 15 · preserved |
| Right | Off | Off | 3 · preserved | 20 · preserved |
| Left | Off | Off | 6 · preserved | 13 · preserved |
| Right | On | Off | 2 · preserved | 21 · preserved |
| Left | On | Off | 7 · preserved | 14 · preserved |

A temporary observer invoked the world map toggle and sampled immediately, on the next UI update, after 0.45 s and after 1.55 s. It counted ResetWindow calls using a post-hook. For matched openings it restored the original OpenMap values between runs and, when loaded, Offhand’s matching snapshot. Session 1 used the original profile. The first opening on the new package was a fresh client launch. All enabled QA9e maps settled entirely within the designated workspace at 1945.70 × 1385.17 pixels. The QA9d reset reduced the displayed height to 1002.49 pixels.

**Automatic reopening.** Session 8 → 9 and session 15 → 16 each left the map open on left aligned Mainhand, removed alignment, applied the new span and reloaded without reseeding. QA9d reset and QA9e retained the dimensions and scale. Session 17 repeated the reload and kept the same point. Session 19 tested automatic reopen on right Mainhand with the original out-of-range point supplied before reload.

**Changed placement.** Session 12 deliberately changed only the saved x coordinate to 125 with the old snapshot still present. OpenMap retained it after opening and closing. Offhand’s existing workspace docking still determines the visible rectangle during the span. Session 10 prepared the restart and did not open the map.

The CSV contains all 268 samples. The first six columns describe the session’s starting configuration and test. Client geometry can change at handoff. Rectangle values are left, bottom, width and height in client pixels. Snapshot positions use left and top in UIParent units. The three counters cover current-session BugGrabber errors, blocked or forbidden actions and observer failures. All three stayed at zero.

## Fix and limits

The previous check handled a title above the screen. The OpenMap bridge now also checks the right edge using the saved point, scale and the provider’s 40-unit threshold. The check runs while the map is closed, before either manual opening or automatic restoration can queue a reset. Only a matching workspace snapshot with compatible version, width mode, point, scale, size and room for the whole map qualifies. The bridge translates the position relative to the new workspace. It leaves the provider’s size and scale alone. No OpenMap files were modified.

The combined QA9e package passed 309 Lua suites, 18 compatibility checker tests and 10 reviewed OpenMap replays. The replays cover seven releases from v0.8.15 through v0.8.19.2, with both quest-log width modes where available. The new horizontal boundary cases run on v0.8.19.2. The development tree passed 303 Lua suites and 18 checker tests. The older main checkout received the corresponding guarded preparation step and passed 271 suites, 17 checker tests and its three older replays. The combined package is the one tested live.

This was attended, out-of-combat keyboard UI testing with Align Gamepad Aim changing the window geometry. Physical controller mode, other monitor arrangements and unrelated providers were outside this pass. The check leaves unmatched saves and other placement owners alone. It cannot reconstruct a lost custom position from missing data. The backpack and workspace restart release records need a fresh pass on the combined package before release.

**Installed** `zones-border-layout-qa9e` with ZIP SHA-256 `59070f707868212a40ff6d5152ea55b40f10ef7fc73bb4520099d719e0925081`. All 298 package files checked outside Companion-generated state matched. Forever was closed and the temporary observer removed. Both original OpenMap profiles and backups were restored. The original 22 addon selections, Edit Mode layouts, tracker, Chattynator dimensions and Companion preferences were verified. Right Mainhand and Align Gamepad Aim are selected. Profile comparisons for Offhand, OpenMap, Baganator and Chattynator found only Offhand’s normal persistence revision increment.
