# Forever rendering performance investigation, 11 December 2026

[Evidence](#evidence-and-baseline) · [Architecture](#how-the-span-reaches-the-screen) · [First capture](#first-capture) · [Benchmark matrix](#benchmark-matrix) · [Geometry tests](#geometry-controls-available-today) · [Decisions](#optimization-decisions-and-feasibility) · [Backlog](#prioritized-backlog-and-acceptance)

## Executive summary

**The larger client is real. The expensive stage is still unknown.** The player confirmed the samples came from Forever 1.60.1.71346, interface 16001. With the full portrait workspace, Windows and WoW both reported 4000×2560. Offhand placed WorldFrame at exactly 2560×1440 and the workspace at 1440×2560. Windows already clips the two unused strips. This rules out a missing viewport adjustment in the measured state. It leaves open how much of the rectangle WoW shades, filters, composites or presents.

**Most of the gap persists with the map closed.** In the [Redridge comparison](#redridge-four-test-follow-up) the full span showed 64 FPS with either requested VSync setting. The maximized window showed 152 and 150 FPS. In the [panel comparison](#redridge-map-and-bag-comparison), closing the map and quest log raised the spanned reading to 70 FPS. Bags made no visible difference to sampled FPS. A simple 60 Hz cap has lower priority.

**The [scale test](#redridge-render-scale-comparison) showed 70 → 90 → 70 FPS.** The middle image lost some terrain detail while sampled HUD pixels stayed identical. The reversible gain supports a scale-sensitive graphics workload.

**Moving the same square workspace changed FPS from [55 → 88 → 55](#redridge-workspace-position-comparison) at 100% scale.** Aligning it with the game cut the enclosing client area by 43.6% and the implied frame interval by 37.5%. Restoring the full portrait gave 56 FPS. Client geometry is now a strong lead. The short layout also displaced HUD elements into the lower-right controls, so keep the standard layout for normal use until the HUD fits.

**Keep the current architecture pending measurements.** There is no measured minimum time penalty, evidence for a specific GPU upgrade, or reason to expect a same-resolution 280 Hz panel to recover the loss. At 280 Hz the interval is 3.57 ms. Even the fastest player-supplied Redridge FPS reading corresponds to 6.58 ms. Decide on the display for its image and refresh characteristics separately from the GPU decision. A faster GPU helps only the GPU-limited portion of the workload.

**The [two-minute runs](#timed-full-and-intermediate-spans) measured 55.3 → 67.7 → 54.1 UI updates per second.** Reducing the workspace height to 2000 pixels improved the median interval from 18 to 15 ms with the same measured 2560×1440 WorldFrame. The minimap overlapped the right action buttons in this intermediate layout too.

**The [timed square comparison](#timed-square-workspaces) confirmed the direction of the earlier FPS readings.** With the same 1440×1440 workspace, the UI update rate was 54.23 → 87.05 → 59.73 per second. The aligned run had a better median and p99 but also the longest single update at 91 ms. The scene darkened before the last run.

**Changing the [Windows clipping region](#one-pixel-offset-control) from one rectangle to three had a small measured effect.** Adding one client row gave 93.53 UI updates per second between aligned runs of 94.27 and 94.53. All three had an 11 ms median and 14 ms p99. Prioritize work that scales with client area over a fixed cost for crossing the region boundary.

**The [post-restart comparison](#clear-full-span-in-reverse-order) favors trying 85% or 75% while keeping full portrait.** In clear weather the span measured 57.37–69.41 UI updates per second at 100%, 78.19 at 85% and 88.79 at 75%. The 75% gain held across both weather blocks, with a visible detail trade-off. [Hiding the UI](#ui-visibility-controls) changed update rate by only 0.8–1.7%. The bottleneck is sensitive to scale and client size. Visible HUD drawing alone looks unlikely to explain most of it.

The player supplied eleven Redridge screenshot checks. Tests 12–23 used the earlier live session. Tests 24–37 and repeats used the restarted client. Temporary render scale and UI changes were [restored](#post-restart-evidence-and-restoration). No addon, Companion or Windows display configuration changes were made. Presentation timing remains open.

At the nighttime lake the full span halved UI update rate between two repeatable maximized controls. Offhand's reported CPU time rose by 0.19 ms and the full update interval rose by about 9.1 ms. The Windows counters show a larger increase for the game's 3D engine usage than for the desktop compositor. [Nighttime GPU and CPU comparison](#nighttime-gpu-and-cpu-comparison)

## Evidence and baseline

### Player comparison

The player used **Restore Window**, then double-clicked to maximize WoW for the faster sample. Reproduce both steps. Windows maximization, Blizzard's Fullscreen (Windowed) setting and an exact native-size client are distinct states. The comparison did not establish that Offhand was unloaded.

| Elwynn Forest, other addons enabled | Restored then maximized | Full span |
| --- | ---: | ---: |
| Sample FPS | 141 | 64 |
| Reciprocal interval, 1000 / FPS | 7.09 ms | 15.63 ms |
| Reported 1% low | 119 FPS | 37 FPS |
| Reported latency, definition unknown | 14.3 ms | 37.3 ms |
| GPU utilization, power, temperature | 99%, 244 W, 62 °C | 99%, 246 W, 63 °C |
| GPU clock, voltage, fan | 1830 MHz, 0.993 V, 1770 RPM | 1785 MHz, 0.956 V, 1768 RPM |
| CPU utilization, clock | 48%, 4410 MHz | 51%, 4436 MHz |
| CPU power, temperature | 75.9 W, 66 °C | 71.1 W, 66 °C |

These are approximate same-scene screenshots. The implied interval difference is **8.53 ms** (+120.3%), FPS fell 54.6%, reported lows fell 68.9% and reported latency rose 160.8%. Reciprocals are estimates, with no frame distribution or common low-FPS sampling window. Keep the latency label until the tool and endpoints are known. The player also reported 60–64 FPS in Elwynn, about 39 in central Stormwind and visible stutter. There is no paired city baseline.

The RTX 2080 Ti 11 GB was busy in both samples. Equal utilization can accompany different amounts of work per frame. A roughly 2.5% clock difference alone poorly explains the interval change. Temperatures show no clear thermal event, but limit flags and per-core behavior are missing. Keep the Ryzen 5 5600X, X570 Tomahawk, 32 GB (4 × 8 GB) DDR4-3600 CL18 and recently enabled A-XMP fixed. No paired memory-speed evidence connects that change to spanning.

### Redridge four-test follow-up

The four desktop PNGs supplied in test order show Redridge Mountains near Lakeridge Highway, approximately (35.6, 73.8). Keep these separate from Elwynn. VSync labels and intended 100% scale follow the player's test sequence. Neither setting has a per-shot readback. A later read of `Logs/gx.log` showed transitions through 2560×1369 and 4000×2560 around 12:47–12:48, interspersed with other sizes. They cannot be assigned to individual shots. LAT preserves the overlay's two values in display order because the endpoints are unspecified.

| Test | Window | VSync | FPS | 1% low | 1000 / FPS | GPU utilization, clock, power | CPU utilization | LAT (ms) |
| --- | --- | --- | ---: | ---: | ---: | --- | ---: | --- |
| 1 | Maximized | On | 152 | 96 | 6.58 ms | 98%, 1830 MHz, 250 W | 41% | 13.4 / 23.8 |
| 2 | Full span | On | 64 | 34 | 15.63 ms | 99%, 1785 MHz, 246 W | 40% | 39.1 / 57.8 |
| 3 | Maximized | Off | 150 | 121 | 6.67 ms | 98%, 1815 MHz, 250 W | 38% | 13.4 / 20.8 |
| 4 | Full span | Off | 64 | 34 | 15.63 ms | 99%, 1800 MHz, 246 W | 26% | 36.9 / 58.9 |

With VSync on, spanning coincided with 57.9% lower FPS and an additional 9.05 ms per frame by reciprocal calculation. With VSync off, the corresponding changes were **57.3% and 8.96 ms**. The overlay lows fell 64.6% and 71.9% respectively. One screenshot per condition cannot establish steady averages, independent low-FPS windows, latency changes or delivered frame pacing. In particular the first LAT value fell 2.2 ms on the span while the second rose 1.1 ms.

**Image checks.** All four desktop captures are 4000×2560, including the unused desktop space. At x = 1440 through 3999, the maximized game image spans rows 1137–2505 inclusive, between the title bar and taskbar. The spanned game image occupies rows 1114–2553. This gives visible areas of 2560×1369 and 2560×1440. The visible game area increased only 5.2%, while the full spanned client covers 2.92 times the maximized game area. These are screenshot measurements, independent of the size of the original 141 FPS sample. The black desktop area above the game appears even when restored and supplies no evidence of hidden shading.

Tests 3 and 4 give the closest cross-layout comparison. Sampling the green channel every 14 pixels in desktop x [1680, 3450), y [1220, 1740) and mapping around the two game-image centers by 1440/1369 gives Pearson correlation 0.918. The same patch in tests 2 and 4 correlates at 0.973 without remapping. Tests 1 and 3 at identical coordinates correlate at just 0.220, so treat the first view as less well matched. This is a framing check only. Original PNG SHA-256 prefixes in order are `30b71fcad10f`, `6e052e9cc91e`, `3e63b709637f` and `9d6cbfd7290e`. Raw desktops and chat are excluded from the repository.

**Interpretation.** The gap survives the requested VSync change. GPU utilization at 98–99% and similar power are consistent with greater GPU work per frame, but they cannot identify a pass, verify the driver sync state or exclude compositor and CPU effects. The map and quest log occupy most of the portrait workspace in both slow shots and are absent from both fast shots. Bags are visible in all four. HUD layout, chat and the desktop exposed on the secondary also change. These comparisons cannot assign the penalty to window area alone.

### Redridge map and bag comparison

Tests 5–8 show the same full span near (35.6, 73.8). The requested settings were VSync off and 100% render scale. These screenshots do not confirm the settings or duration of each run. Map includes the quest log. Chat controls and the workspace border remain visible even in test 7.

| Test | Map | Bags | FPS | 1% low | 1000 / FPS | GPU utilization, clock, power | CPU utilization | LAT (ms) |
| --- | --- | --- | ---: | ---: | ---: | --- | ---: | --- |
| 5 | Open | Open | 64 | 34 | 15.63 ms | 99%, 1785 MHz, 191 W | 31% | 38.8 / 59.0 |
| 6 | Closed | Open | 70 | 40 | 14.29 ms | 99%, 1785 MHz, 245 W | 48% | 35.9 / 55.0 |
| 7 | Closed | Closed | 70 | 40 | 14.29 ms | 99%, 1770 MHz, 248 W | 55% | 36.8 / 56.6 |
| 8 | Open | Closed | 64 | 48 | 15.63 ms | 100%, 1785 MHz, 247 W | 34% | 35.7 / 59.9 |

**Map and bags.** Closing the map with bags open gained 6 FPS (+9.4%). Reopening it with bags closed reversed the gain. The implied interval difference is 1.34 ms in both comparisons. Toggling bags produced no change at the displayed FPS precision. The map is a secondary contributor in these samples. They cannot separate map drawing from provider updates or establish a zero cost for bags.

**Remaining gap.** Tests 3 and 6 both show bags open and the map closed. Spanning still coincides with a drop from 150 to 70 FPS (53.3%) and a reciprocal interval increase from 6.67 to 14.29 ms (+7.62 ms). That leaves **85% of the 8.96 ms gap** between tests 3 and 4. This ratio describes the observed interval difference only. It cannot allocate GPU time to individual passes. The 99% GPU reading in test 7 supports testing graphics workload even with both panels closed.

**Limits.** The in-game clock reads 12:52–12:53. Moving characters and nameplates differ, and test 5 shows lower power than the other three. The two map-open lows (34 and 48) bracket the map-closed lows (40). The overlay windows may overlap. Use a timed trace to judge stutter. All four PNGs measure 4000×2560 and the right game image spans rows 1114–2553. Using the sampling grid above, tests 6–8 correlate with test 5 at 0.829, 0.804 and 0.852. The remapped tests 3 and 6 correlate at 0.876. PNG SHA-256 prefixes in order are `357aa2914190`, `ff6ce35990e8`, `9169f457513f` and `fef148e65c77`.

### Redridge render scale comparison

Tests 9–11 use the supplied order and requested settings of 100% → 75% → 100%, VSync and dynamic scaling off. All show the full span at Lakeridge Highway near (35.6, 73.8), map and bags closed. The screenshots do not show accepted settings. The available graphics log ended at 12:54:35, before this series. The 12:31 diagnostic belongs to an earlier run.

| Test | Requested scale | FPS | 1% low | 1000 / FPS | GPU utilization, clock, power | CPU utilization | LAT (ms) |
| --- | ---: | ---: | ---: | ---: | --- | ---: | --- |
| 9 | 100% | 70 | 53 | 14.29 ms | 99%, 1770 MHz, 248 W | 29% | 35.6 / 55.1 |
| 10 | 75% | 90 | 40 | 11.11 ms | 99%, 1785 MHz, 245 W | 30% | 25.2 / 45.0 |
| 11 | 100% | 70 | 34 | 14.29 ms | 99%, 1755 MHz, 247 W | 33% | 36.2 / 54.2 |

**Throughput.** The middle reading gained 20 FPS (+28.6%). The implied interval fell by 3.17 ms (22.2%) and returned to baseline. Both LAT values also fell and rebounded. The two 100% shots differ by 19 FPS in their 1% lows. Run durations and low-FPS windows are unknown, so reserve judgment on stutter. The result supports scale-sensitive graphics work, but cannot show whether WoW shades unused pixels or how much of the span penalty depends on scale. A maximized scale sweep with the same panels closed would measure the response common to both layouts.

**Image evidence.** All three PNGs measure 4000×2560 with the game on the right in rows 1114–2553. Two nameplates appear in test 10. Using the grid above, test 9 correlates at 0.760 with test 10 and 0.915 with test 11. PNG SHA-256 prefixes in order are `879100863d4e`, `ea029b043fdb` and `20ac9005b0e8`.

For a check of fine detail, average the absolute horizontal second difference of the green channel, `abs(left + right - 2 × center)`, within each rectangle, excluding its first and last columns. Desktop coordinates below use an exclusive upper bound.

| Sample | Test 9 | Test 10 | Test 11 |
| --- | ---: | ---: | ---: |
| Terrain x [1700,2300), y [1550,1900) | 5.98 | 4.62 | 5.87 |
| Ground x [2850,3200), y [1660,2050) | 5.64 | 4.53 | 5.56 |

Both patches show less fine contrast in the middle shot. Every RGB pixel matched across all three in the XP strip at [2665,2773) × [2451,2463) and action button at [2025,2060) × [2364,2401). These samples support a visible trade in world detail with preserved HUD detail at those locations. Scene motion and filtering affect this metric. It cannot identify the exact render resolution or establish clarity for the entire UI.

### Redridge workspace position comparison

On 11 December the live Forever client was facing the lake on Lakeridge Highway near (48.0, 71.8). The camera stayed fixed throughout this sequence. Tests 9–11 faced a different scene, so the 90 FPS scale sample and the 88 FPS geometry sample cannot establish equivalent performance or quality.

In Companion, the [P1 → P2 → P1](#geometry-controls-available-today) sequence kept the workspace at 1440×1440 with left offset 0. Each change used Restore Window, Save plan, Span WoW Now and `/reload`. The map and bags were closed. Local CVar reads showed RenderScale 1 and VSync 0 for all three tests. Each row is one foreground overlay reading after at least 30 seconds of settling. Times are local (CET). The final row checks restoration separately.

| Test | Portrait top | WoW capture | Time | FPS | 1% low | 1000 / FPS | GPU load, clock, power | CPU load | LAT (ms) |
| --- | ---: | --- | --- | ---: | ---: | ---: | --- | ---: | --- |
| 12 · P1 | 0 | 4000×2554 | 13:26:07 | 55 | 45 | 18.18 ms | 99%, 1845 MHz, 247 W | 28% | 43.9 / 71.3 |
| 13 · P2 | 1114 | 4000×1440 | 13:31:46 | 88 | 49 | 11.36 ms | 99%, 1845 MHz, 247 W | 58% | 27.0 / 40.3 |
| 14 · P1 | 0 | 4000×2554 | 13:37:24 | 55 | 47 | 18.18 ms | 99%, 1830 MHz, 248 W | 39% | 44.7 / 75.7 |
| Restored · full portrait | 0 | 4000×2560 | 13:40:38 | 56 | 48 | 17.86 ms | 100%, 1830 MHz, 246 W | 30% | 46.8 / 71.9 |

**Result.** P2 reduced the client from 10,216,000 to 5,760,000 pixels while preserving the square workspace. The reading rose 33 FPS (+60%) and the reciprocal interval fell 6.82 ms (−37.5%). The gain reversed on returning to P1. The full portrait and P1 were within 1 FPS despite different workspace heights. This supports sensitivity to the size or shape of the enclosing client. The readings cannot distinguish hidden shading, post-processing, UI work, copies or presentation. GPU utilization remained near saturation. No timed frame series, GPU busy trace or independent low-FPS windows were captured.

**Framing check.** Native WoW JPEGs recorded the canvas before the separate overlay readings. The right-hand 2560-pixel game image occupied rows 1114–2553 inclusive in both tall cases and the restored span, and 0–1439 in P2. Sampling green every eight pixels in client x [1490,3670) and game-relative y [75,780) gave correlations of 0.869, 0.878 and 0.860 against test 12 for test 13, test 14 and restoration. These checks support comparable framing. Exact WorldFrame dimensions, effective UI scale and dynamic scaling were not independently read back on every run.

Local files follow `WoWScrnShot_121126_HHMMSS.jpg`. The time suffixes and SHA-256 prefixes in table order are `132455 / f59dac265be4`, `133105 / 7e32b8529395`, `133645 / 7f96f9705a5b` and `133958 / 2205f42e71b3`. They contain chat and stay outside the repository. A dimmed capture with the Windows snipping overlay was discarded and the foreground wait restarted.

**HUD and cleanup.** In test 12 a local out-of-combat command to close a persistent Baganator window temporarily hid matching child controls too. The next reload rebuilt the UI. Test 14 reproduced 55 FPS without that command. In P1 the chat area appeared below the selected square in the native capture. P2 prompted for character HUD setup and moved the minimap and buffs down into the lower-right controls. The prompt was hidden locally without selecting a replacement HUD. This changes the UI workload and makes P2 unsuitable as a drop-in recommendation for this saved HUD. The previous custom rectangle (0, 998, 1440×1562) was saved again before switching to standard full monitors. After re-spanning and reloading, the portrait border filled the left monitor and the minimap returned to the upper right. Map and bags were left closed.

### Timed full and intermediate spans

Tests 15–17 used the same lakeside viewpoint and live Forever installation as tests 12–14. The middle run used [P3](#geometry-controls-available-today), a 1440×2000 workspace starting 560 pixels down the portrait monitor. This kept 560 more workspace rows than P2 and reduced the full client area by 21.875%. The map and bags stayed closed. The previous custom rectangle was saved again before reapplying standard mode and reloading for test 17.

| Test | Client | Start (CET) | UI updates | Updates/s | Mean interval | Median | p99 | Max | GPU load | GPU clock | Power |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 15 · Full | 4000×2560 | 13:47:34 | 6,632 | 55.3 | 18.09 ms | 18 ms | 21 ms | 27 ms | 99.3% | 1822 MHz | 248.6 W |
| 16 · P3 | 4000×2000 | 13:53:37 | 8,124 | 67.7 | 14.77 ms | 15 ms | 18 ms | 33 ms | 99.5% | 1823 MHz | 247.9 W |
| 17 · Full restored | 4000×2560 | 14:00:09 | 6,492 | 54.1 | 18.48 ms | 18 ms | 22 ms | 28 ms | 99.0% | 1817 MHz | 248.4 W |

**Result.** P3 delivered 22.5% to 25.1% more UI updates per second than the two full runs. The mean interval fell by 3.32–3.71 ms. Both median and p99 improved, although the slowest individual update took 33 ms versus 27–28 ms. The gain reversed on restoration. One sequence supports a client-size effect at a fixed physical viewport. It leaves rare stutter and the source of the additional graphics work unresolved.

**Measurement.** For each run a temporary local frame discarded a 32-second warm-up and sampled WoW's OnUpdate elapsed values for about 120 seconds. It removed its callback and printed the count, elapsed time and sorted nearest-rank statistics locally. Rates use count / 120, with about one update of boundary uncertainty. The raw interval arrays were transient. The [window observer](../tools/display-capture/Watch-WowDisplay.ps1) recorded 120 samples in each analysis window, all foreground at the intended size with a stable region count. The GPU columns are adapter-wide means from 119 NVIDIA samples per run taken approximately once per second. The time alignment is approximate to a second. Windows denied the PresentMon 2.6.0 trace session. No elevation, account or driver changes were made. These are game-side UI intervals. Displayed FPS, dropped presents and per-frame GPU busy time remain unknown.

**Geometry.** Local reads before each timer showed RenderScale 1, VSync 0, DynamicRenderScale 0 and WorldFrame effective scale 1. WorldFrame measured 768×432 UI units on the full span and 983.04×552.96 on P3. Multiplying by effective scale and physical height / 768 per [Viewport.lua](../Core/Viewport.lua#L1227-L1256) gives **2560×1440 physical pixels in every run**. UIParent effective scale changed from 0.365625 to 0.468 and back. The corresponding physical scale per UI unit stayed at 1.21875. In both configurations Windows reported a three-rectangle region. The game image started at row 1114 for full and 554 for P3, leaving its desktop position unchanged.

**HUD fit.** The character setup prompt reported no compatible HUD on P3. It was dismissed locally without replacing the saved HUD. The minimap overlapped the right action buttons. In game-relative coordinates the best vertical match for the minimap header was **560 pixels lower** in P3 and back at zero after restoration. The bottom action buttons matched at zero shift (correlation 0.9999) throughout. This is consistent with the header retaining its old client-relative position. [Geometry matching](../Core/MainhandGeometry.lua#L70-L98) checks UIParent dimensions and [character layout selection](../Core/MainhandEditMode.lua#L2470-L2478) filters incompatible records. The images alone cannot identify which code owns the misplaced anchor. Retest with a separate, explicitly fitted HUD before recommending this layout.

**Evidence.** In table order the native JPEG readback suffixes and SHA-256 prefixes were `134616 / 4ede06d5d037`, `135230 / e793f56522a0` and `135859 / 02a74e44ec21`. The world sampling grid from tests 12–14 gave correlations of 0.868 and 0.883 against test 15. The minimap header check sampled green every four pixels across client x [3730,3960), game y [0,58) and searched downward at fixed x. The peak correlation in P3 was 0.805 versus 0.160 with no shift. The separate timer result JPEG suffixes were `134942`, `135545` and `140216`. The local observer logs, sensor CSVs, timer and analysis scripts are under `dist/forever-geometry-20261211/` outside the package.

### Timed square workspaces

Tests 18–20 repeated the [workspace position comparison](#redridge-workspace-position-comparison) using the [two-minute UI timing method](#timed-full-and-intermediate-spans). The view of the lake had shifted slightly since test 17. The camera stayed fixed during this block. Each run used the same 1440×1440 square, left offset 0, a fresh span and UI reload, closed bags and map, and a 32-second warm-up.

| Test | Top | Client | Start (CET) | UI updates | Updates/s | Mean interval | Median | p99 | Max | GPU load | GPU clock | Power |
| --- | ---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 18 · P1 | 0 | 4000×2554 | 14:23:19 | 6,508 | 54.23 | 18.44 ms | 18 ms | 22 ms | 25 ms | 99.0% | 1819 MHz | 248.2 W |
| 19 · P2 | 1114 | 4000×1440 | 14:30:11 | 10,446 | 87.05 | 11.49 ms | 11 ms | 15 ms | 91 ms | 98.9% | 1840 MHz | 248.1 W |
| 20 · P1 | 0 | 4000×2554 | 14:36:28 | 7,168 | 59.73 | 16.74 ms | 17 ms | 20 ms | 28 ms | 99.0% | 1809 MHz | 248.2 W |

**Throughput and stutter.** The best-matched pair was 18 and 19. Aligning the square with the game reduced the client area by 43.6%, increased UI update rate by 60.5% and reduced the mean interval by 6.95 ms (37.7%). The rate fell again on return to P1. P2 was 45.7% faster than this repeat. Its 91 ms maximum warrants investigation even though p99 improved. These aggregates cannot identify the cause or frequency of long pauses, or establish delivered frame pacing.

**Controls.** Each run had 119 observer records and 119 GPU samples in the analysis window. WoW remained foreground at the planned size in every record. RenderScale was 1, VSync and dynamic scaling were 0, and WorldFrame effective scale was 1. The frame measured approximately 769.804×433.015 UI units in P1 and 1365.333×768 in P2. Both convert to 2560×1440 physical pixels. UIParent effective scale was 0.366484 and 0.650000 respectively, giving 1.21875 physical pixels per UI unit in both. Windows reported three rectangles in P1's clipping region and one in P2's. This sequence cannot separate client area, region shape, HUD placement and presentation costs.

**Lighting and layout.** Mean 8-bit grayscale in the lake patch (client x [2180,2780), game y [90,350)) before and after each timer was 111.38/110.90, 110.67/109.93 and 82.06/82.08. The final control was visibly hazier and ran 10.1% faster than the first. The change in lighting limits the reversal comparison. World correlations against test 18 were 0.913 and 0.832. In test 19 the minimap header matched 1095 pixels lower, crowding the lower-right controls. The bottom action buttons stayed aligned. The HUD setup prompt was dismissed locally without applying a replacement. The minimap returned to its original height in test 20.

**Evidence and restoration.** Under the same JPEG naming scheme, geometry suffixes and SHA-256 prefixes were `142211 / 693f8f665083`, `142902 / afc4c625934a`, `143517 / f1f7c3ec01c1`. Timer suffixes were `142526`, `143219`, `143836`. The local evidence folder contains `square-top-before`, `square-aligned`, `square-top-after` and replay instructions. Companion's inactive custom area was returned to (0, 998, 1440×1562) before switching back to standard. After re-spanning and reloading, capture `144133` confirmed the 4000×2560 canvas, full portrait border and upper-right minimap.

### One-pixel offset control

Tests 21–23 moved the same 1440×1440 workspace up one pixel and back. This added 4,000 pixels (0.0694%) to the enclosing client while keeping both selected areas the same size. The [Windows observer](../tools/display-capture/Watch-WowDisplay.ps1) confirmed a simple region, then a complex region, then a simple region again. Each run used the [same two-minute timer](#timed-full-and-intermediate-spans) after a fresh span, UI reload and 32-second warm-up.

| Test | Top | Client | Region rectangles | Start (CET) | UI updates | Updates/s | Mean interval | Median | p99 | Max | GPU load | GPU clock | Power |
| --- | ---: | --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 21 · Aligned | 1114 | 4000×1440 | 1 | 15:01:43 | 11,312 | 94.27 | 10.61 ms | 11 ms | 14 ms | 92 ms | 98.9% | 1831 MHz | 248.4 W |
| 22 · Offset | 1113 | 4000×1441 | 3 | 15:07:26 | 11,224 | 93.53 | 10.69 ms | 11 ms | 14 ms | 24 ms | 99.0% | 1829 MHz | 247.7 W |
| 23 · Aligned | 1114 | 4000×1440 | 1 | 15:13:16 | 11,344 | 94.53 | 10.58 ms | 11 ms | 14 ms | 27 ms | 99.0% | 1832 MHz | 248.6 W |

**Result.** The middle run was 0.92% below the aligned average of 94.40 updates/s, a difference of about 0.10 ms per update. The aligned repeats differed by 0.28%. A large fixed penalty for switching to a three-rectangle region looks unlikely here. A single offset run cannot establish a small causal effect or exclude costs that grow with the size of the clipped area. The 92 ms maximum in test 21, like the 91 ms in test 19, merits a longer trace. It did not recur in test 23. These UI intervals leave displayed FPS, GPU busy time and the source of the long updates unresolved.

**Controls.** Each analysis window contained 119 foreground observer records and 119 adapter-wide NVIDIA samples. The window origin went from (−1440, 0) to (−1440, −1) and back. RenderScale was 1, VSync and dynamic scaling were 0, and WorldFrame effective scale was 1 throughout the three readbacks. WorldFrame measured 1365.333×768 UI units when aligned and 1364.386×767.467 when offset. Both convert to 2560×1440 physical pixels. UIParent effective scales of 0.650000 and 0.649549 both gave 1.21875 physical pixels per UI unit. The offset JPEG contained scene pixels in all 1441 rows on the game side. The measured frame dimensions alone cannot establish which boundary pixels the engine drew or Windows displayed.

**Scene and HUD.** The mean lake brightness before/after each timer was 101.62/101.74, 101.82/102.24 and 102.73/102.84 on the 8-bit scale, sampling the same desktop coordinates. Compare within this block because the weather changed between blocks. Bags and map stayed closed. Setup was dismissed without replacing the HUD. Against the pre-test full span, the minimap header matched 1095, 1096 and 1095 pixels lower relative to the first detected scene row. The bottom and right action buttons matched at −6, −5 and −6 pixels. Accounting for the one-pixel shift in window origin, these elements stayed in the same desktop positions across the three runs. The minimap still crowded the controls.

**Evidence and restoration.** Geometry JPEG suffixes and SHA-256 prefixes were `150033 / 054f26bd6a2b`, `150621 / f7699a6d2de4` and `151210 / ee42bc5949ec`. Timer results were `150351`, `150935` and `151523`. The local evidence folder contains `row-aligned-before`, `row-offset`, `row-aligned-after` and replay instructions. Companion's custom rectangle was restored to (0, 998, 1440×1562), then standard mode was restored and reloaded. Before/after captures `145748` and `151753` both measured 4000×2560 with the game starting at row 1114. The minimap header and both action bar samples matched at zero shift.

### Post-restart render scale sweep

The PC restarted at 16:35 CET. The new Forever 1.60.1.71346 process began at 16:49 and Companion 2.1.9-beta.6 opened for the test. The installed comparison again found only the previously documented DungeonsForever bridge difference. This block starts fresh at the lakeside viewpoint in Redridge. Earlier timings are separate. The first post-restart pilot lost foreground focus to the Windows screenshot overlay and stopped after its first timer. All pilot timings were excluded.

Each scale was requested through the game's RenderScale CVar. A temporary in-game timer allowed 32 seconds to settle, sampled OnUpdate for 120 seconds, printed the diagnostics locally and saved a native screenshot after sampling. The next scale started four seconds after the timer finished. The Windows observer and NVIDIA samples cover approximately the 120 seconds preceding each result JPEG, with about one second of time-alignment uncertainty. All rates below are UI updates per second. Each interval statistic is in milliseconds.

#### Full portrait workspace

| Test | Scale | Result JPEG | Updates | Rate | Mean | Median | p99 | Max | GPU load | Clock (MHz) | Used MiB | Ground detail |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 25 | 100% | 170633 | 7,435 | 61.96 | 16.14 | 16 | 18 | 22 | 98.6% | 1803 | 6758 | 4.981 |
| 27 | 85% | 170909 | 8,644 | 72.03 | 13.88 | 14 | 15 | 24 | 98.6% | 1811 | 6550 | 4.116 |
| 29 | 75% | 171145 | 9,907 | 82.56 | 12.11 | 12 | 14 | 21 | 98.5% | 1819 | 6328 | 3.821 |
| 31 | 60% | 171421 | 12,556 | 104.63 | 9.56 | 10 | 11 | 21 | 98.3% | 1827 | 6017 | 3.194 |
| 33 | 50% | 171657 | 16,670 | 138.92 | 7.20 | 7 | 9 | 21 | 98.2% | 1821 | 5816 | 2.736 |
| 25 repeat | 100% | 171933 | 8,505 | 70.88 | 14.11 | 14 | 15 | 24 | 98.6% | 1757 | 6728 | 4.803 |

**What changed.** The two 100% runs differed by 14.4%. At 85% the rate was 16.3% above the opening control and just 1.6% above the closing one. The 75% result exceeded both controls by at least 16.5%. At 50% the rate nearly doubled even against the faster control, while the ground patch lost about 43% of its fine contrast. The 60% area heuristic also lost visible detail. A scale-sensitive workload is a strong lead. The results give no basis for treating a particular scale as equivalent to native rendering.

**Checks.** The six local readbacks matched the requested scales with VSync and dynamic scaling off. WorldFrame stayed at 768×432 UI units with effective scale 1, or 2560×1440 physical pixels. Every timed Windows sample showed a foreground 4000×2560 client and three clipping rectangles. Ground detail uses the [green-channel second difference](#redridge-render-scale-comparison) over game-relative x [1510,1900), y [455,720). The same lake brightness check rose from 111.74 to 114.29. Movement, rain, changing light and JPEG compression limit image comparisons. Used memory and GPU load are adapter-wide means. The roughly 0.9 GiB memory swing cannot establish VRAM pressure or assign allocations to WoW.

#### Maximized single monitor

The maximized window had a 2560×1369 client and WorldFrame measured 1436.14×768 at effective scale 1. The extra 71 rows on the spanned primary remain a confound. The single-monitor ground patch covers a different slice of the scene. Compare detail only within one layout.

**Excluded transition.** The first 50% attempt (`173028` to `173251`, 25,881 updates) crossed from gray rain to sun. The mean luminance of the lake patch fell from 114.11 to 107.80 as the far bank and reflections appeared. Keep the initial rainy 100% result separate and use clear weather for the other cross-layout comparisons.

| Test | Scale | Result JPEG | Updates | Rate | Mean | Median | p99 | Max | GPU load | Clock (MHz) | Used MiB | Ground detail |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 24 | 100% | 173015 | 14,773 | 123.11 | 8.12 | 8 | 9 | 57 | 98.2% | 1842 | 5962 | 3.363 |
| 30 | 60% | 173527 | 22,548 | 187.90 | 5.32 | 5 | 7 | 19 | 98.2% | 1871 | 5658 | 2.815 |
| 28 | 75% | 173803 | 19,420 | 161.83 | 6.18 | 6 | 8 | 14 | 98.5% | 1855 | 5787 | 3.289 |
| 26 | 85% | 174039 | 20,155 | 167.96 | 5.95 | 6 | 8 | 15 | 98.4% | 1808 | 5837 | 3.768 |
| 24 clear | 100% | 174315 | 17,146 | 142.88 | 7.00 | 7 | 8 | 14 | 98.6% | 1797 | 5922 | 5.053 |
| 36 | 100% | 174935 | 14,001 | 116.68 | 8.57 | 9 | 10 | 28 | 98.6% | 1846 | 6045 | 5.032 |
| 26 repeat | 85% | 175211 | 16,372 | 136.43 | 7.33 | 7 | 9 | 15 | 98.5% | 1856 | 5956 | 3.595 |
| 28 repeat | 75% | 175447 | 19,025 | 158.54 | 6.31 | 6 | 8 | 18 | 98.5% | 1859 | 5878 | 3.105 |
| 32 clear | 50% | 175723 | 30,697 | 255.81 | 3.91 | 4 | 7 | 17 | 95.0% | 1857 | 5658 | 2.241 |
| 24 end | 100% | 175959 | 17,236 | 143.63 | 6.96 | 7 | 8 | 15 | 98.5% | 1797 | 6018 | 4.795 |

**Run order and variability.** Read the table chronologically. Test 24 began in rain. After the transition, tests 30 through 24 clear ran in increasing scale order. The hidden control (37) preceded test 36. Then 85% and 75% ran in reverse order, followed by the replacement 50% and a return to 100%. The first pair went from 161.83 at 75% to 167.96 at 85%. On repeat, 85% gave 136.43 and 75% gave 158.54. Even with clear weather, visible 100% varied from 116.68 to 143.63. The 85% result overlaps that range. Small differences between individual runs are unreliable.

**Geometry and settings.** The observer saw the foreground maximized window throughout each retained interval with no custom clipping region. The reported scale matched the request, VSync and dynamic scaling read 0 and the game dimensions remained fixed. The 50% clear run averaged 95.0% adapter utilization, so the limit may be shifting there. Detail dropped substantially, from 4.795 on the last 100% control to 2.241 at 50%.

#### Clear full span in reverse order

With Companion back on the standard portrait plan, the game remained at 4000×2560 with three Windows clipping rectangles. WorldFrame stayed at 2560×1440 physical pixels. Scale, VSync and dynamic scaling read back as requested. The [UI controls](#ui-visibility-controls) include the same opening visible result (34 clear). Each result counts once.

| Test | Scale | Result JPEG | Updates | Rate | Mean | Median | p99 | Max | GPU load | Clock (MHz) | Used MiB | Ground detail |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 34 clear | 100% | 180641 | 6,884 | 57.37 | 17.43 | 17 | 19 | 26 | 98.6% | 1817 | 7303 | 6.940 |
| 33 clear | 50% | 180917 | 13,911 | 115.93 | 8.63 | 9 | 10 | 26 | 98.2% | 1850 | 6394 | 3.760 |
| 31 clear | 60% | 181153 | 11,816 | 98.47 | 10.16 | 10 | 12 | 25 | 98.4% | 1836 | 6550 | 4.293 |
| 29 clear | 75% | 181429 | 10,655 | 88.79 | 11.26 | 11 | 12 | 24 | 98.4% | 1796 | 6823 | 5.171 |
| 27 clear | 85% | 181705 | 9,383 | 78.19 | 12.79 | 13 | 14 | 29 | 98.4% | 1786 | 7044 | 5.415 |
| 25 clear | 100% | 181941 | 8,329 | 69.41 | 14.41 | 14 | 16 | 20 | 98.4% | 1780 | 7269 | 6.000 |

**Comparison with one monitor.** These are ranges over the clear, visible runs, including all combinations of the observed endpoints. Extra time is the difference of 120,000 / count between layouts, in milliseconds per update. The intervals are descriptive. There was no simultaneous comparison or randomization. At 50% the comparison has just one usable result on each layout.

| Render scale | Maximized updates/s | Spanned updates/s | Extra ms/update on span |
| ---: | ---: | ---: | ---: |
| 100% | 116.68–143.63 | 57.37–69.41 | 5.84–10.47 |
| 85% | 136.43–167.96 | 78.19 | 5.46–6.84 |
| 75% | 158.54–161.83 | 88.79 | 4.95–5.08 |
| 60% | 187.90 | 98.47 | 4.83 |
| 50% | 255.81 | 115.93 | 4.72 |

**Implications.** Clear-span 100% increased by 21.0% between controls as lake luminance fell from 109.52 to 102.20. Against the faster control, 85% gained 12.7% and 75% gained 27.9%. At 75% the median and p99 fell from 14 / 16 to 11 / 12 ms. The 75% advantage also survived the two rainy controls. Visually inspect 85% first if detail matters, then 75% for the more consistent improvement. On the clear span the 75% ground score was 14–25% below the two 100% results. This is a contrast measure, sensitive to illumination and texture. Only the player can decide whether the trade-off is acceptable.

The observed gap narrowed as scale fell but still exceeded 4.7 ms at 50%. The smaller changes below 75% merit a direct GPU and presentation trace. The residual includes scale-sensitive work still present at 50%, different viewport heights, compositing, CPU work and time drift. No positive lower bound or particular internal render target follows from these measurements.

### UI visibility controls

The [Forever binding](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_FrameXML/Bindings_Camelot.xml#L1310-L1318) uses SetUIVisibility. With panels closed and scale at 100%, a temporary timer hid the UI for warm-up and measurement, restored visibility after 154 seconds and repeated the measurement. The unparented timer kept running. The next visible warm-up screenshot records the hidden result. The full span retained its three clipping rectangles and the 2560×1440 scene at rows 1114–2553 even with the UI hidden. This control leaves addons loaded and cannot measure the cost of disabling them.

| Test | Layout | UI | Result JPEG | Updates | Rate | Median / p99 / max (ms) | GPU | MHz | W |
| --- | --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: |
| 35 | Full, rain | Hidden | 172320, read at 172333 | 7,566 | 63.05 | 16 / 17 / 23 | 98.9% | 1803 | 248.1 |
| 34 | Full, rain | Visible | 172556 | 7,470 | 62.25 | 16 / 18 / 22 | 98.7% | 1805 | 247.5 |
| 37 | Maximized, clear | Hidden | 174659, read at 174712 | 14,115 | 117.63 | 8 / 10 / 14 | 98.8% | 1848 | 248.0 |
| 36 | Maximized, clear | Visible | 174935 | 14,001 | 116.68 | 9 / 10 / 28 | 98.6% | 1846 | 248.2 |
| 35 clear | Full, clear | Hidden | 180405, read at 180418 | 7,002 | 58.35 | 17 / 19 / 54 | 98.8% | 1818 | 247.7 |
| 34 clear | Full, clear | Visible | 180641 | 6,884 | 57.37 | 17 / 19 / 26 | 98.6% | 1817 | 247.0 |

Hiding the UI increased the sampled rate by **1.29%** on the rainy span, **0.81%** on one monitor and **1.71%** on the clear span. The changes are smaller than repeat variation. The clear full span still took about 17.14 ms per update with the UI hidden, compared with 8.50 ms on the hidden single monitor. That leaves an 8.64 ms gap even when the HUD and workspace are invisible. These are sequential comparisons with the same hide-first order. Draw cost with more panels open and CPU work in background handlers remain separate questions.

### Post-restart evidence and restoration

The five local runs under `dist/forever-geometry-20261211` are `scale-full`, `ui-full`, `scale-single`, `ui-single` and `scale-clear`. The local README lists replay commands. Result times are the HHMMSS suffixes on 11 December, CET. The 26 retained two-minute samples cover about 52 minutes after warm-ups. The pilot and the weather transition are excluded. The observer sampled approximately once per second during stable conditions. No timed window sample showed a lost foreground, minimization or hang. These tests used the existing character and loaded addons at the Redridge lake. They do not complete the Elwynn or Stormwind matrix. No post-restart presentation trace, per-core CPU telemetry, delivered FPS, 1% or 0.1% lows were obtained.

After the final scale readback, Companion restored the original 2114×1353 client. A UI reload removed the timer. The one-screen HUD offer was dismissed without selecting a replacement layout. Screenshot `182140` confirms the test global was absent, UIParent visible, RenderScale 1, VSync 0, dynamic scaling 0 and physical dimensions 2114×1353. At 18:21:48 Windows confirmed foreground, no custom region and the same outer window at (215, 0). Companion remains open with the standard full-monitor plan. No functional changes were made.

### Late-session presentation preflight

At 23:40 CET the same Forever process was still at the lake. The six manifests and 265 Lua suites passed again. The installed Offhand comparison found only the known DungeonsForever bridge difference. The existing addon performance probe matched the checkout's `Probe.lua` byte-for-byte, but the on-disk addon lists found for it showed disabled. No live CPU-attribution result was obtained.

**NVIDIA.** A small external client used the installed, signed NVIDIA FrameView public SDK. Initialization and session creation succeeded. Starting the capture returned `FV_SDK_SESSION_IN_PROGRESS` (20) with overlay statistics visible and again with them hidden. The sample-data check yielded zero records. No service or competing session was stopped. No WoW present trace, GPU busy time or dropped-frame distribution was recovered. NVIDIA describes the distinction between the benchmark summary and individual presents in its [FrameView guide](https://images.nvidia.com/content/geforce/technologies/frameview/frameview-1-7-user-guide-web-version.pdf).

**Working fallback.** A three-snapshot Windows GPU Engine counter test returned valid, separately identified measurements for WoW and Desktop Window Manager in the same Windows session. The local sampler and replay instructions are in `dist/forever-geometry-20261211/frameview/`. For the next paired benchmark, compare the same physical 3D engine across windows and record DWM separately. These counters cannot identify a particular game render pass or measure displayed intervals. The character entered combat before a matched run could start. No performance conclusions use those snapshots.

**Geometry decision using earlier runs.** The [full/P3 pair](#timed-full-and-intermediate-spans) removed 2.240 million client pixels and saved 3.32–3.71 ms per update. The [square-position pair](#timed-square-workspaces) removed 4.456 million pixels and saved 5.25–6.95 ms. Dividing within each sequence gives 1.48–1.66 and 1.18–1.56 ms per million removed pixels respectively. The square retained the same usable workspace area on both runs. This makes positioning a credible option for someone already using a square workspace. It does not recover full portrait height. The observations include lighting, HUD and presentation differences and do not provide a universal per-pixel cost. Keep the standard layout while testing a separately fitted HUD.

### Nighttime GPU and CPU comparison

On 11–12 December the recovered character stayed at the nighttime Redridge lakeshore (15.4, 55.2). We ran maximized, full portrait, then maximized again with the HUD visible, map and bags closed, render scale 1, dynamic scale 0 and VSync 0. Each layout warmed for 32 seconds before a 120-second UI update count. The probe restarted a sample on combat, death or a size change. Every one of the 119 Windows observations in each accepted interval showed the expected foreground client and a responsive window.

| Client layout | Updates | Updates/s | Mean / median / p99 / max interval (ms) | WoW 3D | DWM 3D | Adapter load |
| --- | ---: | ---: | --- | ---: | ---: | ---: |
| Maximized 2560×1369 | 13,174 | 109.78 | 9.11 / 9 / 10 / 17 | 60.73% | 9.98% | 98.65% |
| Full portrait 4000×2560 | 6,559 | 54.66 | 18.30 / 18 / 20 / 22 | 67.04% | 10.54% | 98.66% |
| Maximized 2560×1369 | 13,053 | 108.78 | 9.19 / 9 / 11 / 17 | 60.44% | 9.96% | 98.29% |

Engine percentages average 120 Windows counter samples per process on the same physical 3D engine. DWM includes other desktop work. The adapter load column averages 114, 119 and 119 NVIDIA observations respectively. The native result images on 11 December end in `235104`, `235410` and `235952`. Counter windows use the 120 seconds preceding each image timestamp and can differ from the in-game timer by about a second. Full span used a three-rectangle window region. Both maximized controls had no custom region.

WoW's built-in addon profiler reported enabled. After each of the last two timed runs we sampled its recent average once a second for 20 seconds in the same layout. The table averages those overlapping readings. Native result images end in `235600` on 11 December and `000017` on 12 December. [Build 71346 profiler definitions](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/AddOnProfilerDocumentation.lua#L41-L85)

| Recent average (ms) | Full portrait | Closing maximized | Span increase |
| --- | ---: | ---: | ---: |
| Offhand | 0.330 | 0.143 | 0.187 |
| OpenMap | 0.275 | 0.172 | 0.104 |
| All addons | 0.882 | 0.530 | 0.352 |
| Overall application | 17.804 | 9.029 | 8.775 |

The closing control came within 1% of the opening rate. The span added 9.11–9.19 ms per UI update. The measured addon CPU increase explains little of that gap. The WoW engine counter increased by 6.31–6.60 percentage points and DWM by 0.56–0.58 points. These are utilization shares over wall-clock time. They cannot assign milliseconds to individual render passes, establish compositor wait time or count displayed frames. The earlier render-scale sweep provides a tested way to recover some of the lost rate.

At 00:00:50 Windows verified the original 2114×1353 foreground client at outer position (215, 0), without a custom region. The 00:01:14 native screenshot confirms the timer global was cleared, the UI was visible, render scale was 1 and both sync and dynamic scaling were 0. A desktop observation verified the NVIDIA overlay visible and the character at full health.

### Landscape desktop capture control

On 12 December we tested whether Windows Desktop Duplication could supply the missing presentation measurement. The probe selected the landscape monitor (`DISPLAY2`, 2560×1440 at 240 Hz), checked the foreground WoW process and expected client size during acquisition, and saved timing metadata only. Each layout warmed with the observer active for 15 seconds before 45 seconds of recording. Microsoft defines the timestamp as the last desktop-image update. An acquisition can include several accumulated updates. [DXGI frame metadata](https://learn.microsoft.com/en-us/windows/win32/api/dxgi1_2/ns-dxgi1_2-dxgi_outdupl_frame_info)

| Layout | Timestamped records | Accumulated desktop updates | Desktop updates/s |
| --- | ---: | ---: | ---: |
| Opening maximized | 13,222 | 14,817 | 329.27 |
| Full portrait | 10,772 | 10,796 | 239.91 |
| Closing maximized | 13,335 | 14,848 | 329.96 |

Even counting only distinct timestamps gave over 293 records/s in both maximized controls. That exceeds the verified 240 Hz output refresh. The spanned rate was near 240/s despite the much slower game timer. This rules out using this capture as a substitute for a per-game presentation trace on this system. The local sampler, CSVs and replay script are in `dist/forever-geometry-20261211/output-cadence/`.

**Observer effect.** A temporary WoW frame counted updates in eight consecutive intervals of at least 15 seconds, then removed its callback. In the spanned and closing maximized runs, intervals 4–6 were wholly within the observer's lifetime and interval 8 was wholly after it. The closing maximized layout settled during the opening intervals, which are excluded from this comparison. Rates divide counts by the nominal 15 seconds per interval and are approximate.

| Layout | Three intervals during capture, updates | During capture, updates/s | Final interval after capture, updates | After capture, updates/s |
| --- | --- | ---: | ---: | ---: |
| Full portrait | 794, 797, 794 | 53.0 | 833 | 55.5 |
| Closing maximized | 1,473, 1,481, 1,484 | 98.6 | 1,629 | 108.6 |

In this comparison, capture coincided with about 5% lower game cadence on the span and 9% lower cadence maximized. Only one clean post-capture interval per layout enters those estimates. The two span intervals before capture also averaged 54.9 updates/s. Use the earlier uninterrupted two-minute controls for ordinary play. The 12 December native screenshots ending in `001132` and `001508` show the eight counts for each layout. At 00:15:25 CET the original 2114×1353 foreground window was verified at (215, 0) with no custom region.

### Earlier session, separately observed

- The player supplied the Companion log and a fresh `/offhand diag full`. Standard dual-display mode, both Windows scales 100%, both outputs SDR. Companion restored at 12:16:24 and read back the new span at 12:21:33 local time. The earlier 2114×1353 entry in `Logs/gx.log` at 11:55:52 predates that restore. **The 141 FPS client size and its graphics readback remain unknown.** Even the [prior maximized Forever check](COMPATIBILITY.md#december-4-manual-placement-and-clarity-on-forever) measured 2560×1369 on another build. Do not assign either size to this sample.
- At 12:30:46–48 the [read-only Windows observer](../tools/display-capture/Watch-WowDisplay.ps1) saw the foreground, visible client and outer window both 4000×2560, outer origin (−1440, −1114), style 0x140B0000, complex region of three rectangles. Local observation file `dist/display-captures/window-20261211-123046-697.jsonl` (SHA-256 `c76e31ca986e05d359bb1be8c9819176f1a4d468e27b22068f372fb46408e74a`). A separate GetWindowRgn/GetRegionData read confirmed the bands below. No process memory was inspected.
- At 12:31:07 the player reported READY, schema 1, enabled and spanned, out of combat, viewport check PASS, delayed refresh applied, Edit Mode layout matched. UIParent measured 3282×2101 UI units, effective scale 0.366, game 2101×1182 UI units, manual panel sizing 100%. OpenMap 0.8.17 owned the map, Chattynator was present and custom user media was disabled. Loaded providers do not establish which panels were open.
- The same report showed **59.9 FPS, D3D12, VSync 1, RenderScale 1.000000, DynamicRenderScale 0**, foreground cap disabled (stored 120), background cap enabled at 30, gxMaximize 0 and gxWindow unavailable. Anti-shimmer on, resample quality 2, always sharpen 0, sharpness 0, ffxAntiAliasingMode 4, CMAA2Quality 3, MSAAQuality 0, MSAAAlphaTest 1. This verifies the earlier spanned settings at 12:31 only. The session graphics log identifies driver 617.42 and monitors at 240/60 Hz. Windows enumeration returned 240/59 integer Hz. Measure cadence rather than inferring an exact fractional rate.
- [Forever manifest](../Offhand_Forever.toc) and runtime report identify 2.1.5-beta.49, paired Store Companion 2.1.9-beta.6 (2.1.9.6). Source review used `codex/pr187-189-forever-qa` at `8c9ef7d7`. The installed comparison flagged only [DungeonsForever/Bridge.lua](../Bridges/DungeonsForever/Bridge.lua), matching the version before `f732cc6f` as expected from the Beta 50 preparation notes at source commit `8c9ef7d7`. The viewport and canvas sources match. Preserve this installation and record a new comparison for any candidate. No release or compatibility pass is implied.

## How the span reaches the screen

| Layer | Evidence and ownership |
| --- | --- |
| Monitor geometry | [CompanionForm.ReadDisplays and MonitorSelection](../Companion/Source/Program.cs) read Screen.AllScreens, full Bounds, work areas and display identities. CreatePlan takes the enclosing rectangle of the selected bounds. In the custom secondary path it takes the union of Mainhand and the chosen area. [WorkspaceLayoutPlanner.Resolve](../Companion/Source/LayoutDocument.cs) handles flexible regions. WindowPixelSummary and CompareWindowPixels already quantify area. |
| Native window | [Released span path](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/e0682fe2dd745a2bba96fa1c8fc49d0c3ee7134a/Companion/Source/Program.cs#L10523-L10593) saves pre-span state, strips frame styles, builds a region from VisibleRectangles via SpanClipRegion.Create, applies SetWindowRgn and sizes one HWND with SetWindowPos. InvokeRestoreWindow and WindowRestore.Apply restore saved bounds and style subject to work-area fit and fallback. Monitoring and recovery are separate from rendering. The window can stay spanned after Companion exits. |
| Handoff | CompanionTopologyBridge.RectLua converts desktop coordinates to window-local left and bottom offsets. The generated [topology placeholder](../Core/CompanionTopology.lua) is populated in the installation and loaded on startup or reload. [Viewport:GetCompanionTopology](../Core/Viewport.lua#L79-L152) checks bounds and canvas aspect. It can accept a single-display size report with corroborating aspect. Exact setup falls back safely on mismatch. [ManualCanvas](../Core/ManualCanvas.lua) handles calibrated manual placement. |
| UI and viewport | [BuildCompanionMetrics](../Core/Viewport.lua#L547-L585) maps pixels to UIParent units. For Forever the game uses the vertical conversion on both axes. Workspace uses separate X/Y ratios. [Apply](../Core/Viewport.lua#L1270-L1310) clears WorldFrame points and anchors bottom-left and top-right relative to UIParent, correcting for effective scale. Reset fills UIParent. Combat defers writes. [CaptureDiagnostics](../Core/Viewport.lua#L1224-L1268) maps GetRect through effective scale × canvas height / 768, checking each bound within one pixel. These are frame coordinates. |
| Scaling and compositing | [DesiredHUDScale](../Core/Viewport.lua#L350-L360) uses the smaller of game height / canvas height and game width × 768 / (1100 × canvas height), multiplied by the clamped HUD preference, with a 0.05 floor. Here the geometry factor is 0.5625. ApplyGlobalScale adjusts UIParent and compensates supported world text and nameplates separately. [WorkspaceScale](../Core/WorkspaceScale.lua) handles opted-in panel sizing. [Canvas:CreateFrames and UpdateLayout](../Core/Canvas.lua#L108-L182) build UIParent children on BACKGROUND strata with a workspace-sized fill, [theme](../UI/Themes.lua#L213-L313) and optional media. Panels can occupy space outside WorldFrame. No separate full-void Lua blackout layer was found in this path. |
| Graphics settings | [GetGraphicsDiagnostics](../Core/Viewport.lua#L1093-L1124) samples FPS and reads scale, caps, AA and resampling. The reviewed span path does not write RenderScale. [SetAntiShimmer](../Core/Config.lua#L842-L883) can write the three resampling/sharpening values, including [at login](../Core/Init.lua#L1577-L1579). Match actual values even across addon-off runs. Keep raw mouse state recorded too. |
| Renderer and presentation | WoW owns the swap chain, internal color/depth targets, projection, passes and presentation calls. The current physical API, WoW window query and Win32 client agree. No measured buffer dimensions, scissor, scene sample count, GPU pass times, presentation mode or sync output accompany them. |

### Pixel accounting

| Region | Coordinates and dimensions | Pixels |
| --- | --- | ---: |
| Samsung G7 | Desktop (0, 0), 2560×1440. Measured WorldFrame (1440, 6) from client bottom-left | 3,686,400 |
| HP Z27i portrait | Desktop (−1440, −1114), 1440×2560. Measured canvas (0, 0) from client bottom-left | 3,686,400 |
| Visible union | Both monitors | 7,372,800 |
| Bounding client | 4000×2560 | 10,240,000 |
| Excluded above and below Mainhand | 2560×1114 plus 2560×6 | 2,867,200 |

The window-local clipping bands, in top-down half-open coordinates, were (0,0)–(1440,1114), (0,1114)–(4000,2554) and (0,2554)–(1440,2560). The rectangle is 2.778× Mainhand and 1.235× 3840×2160. Exactly 28% lies outside both displays. The primary fits inside the portrait's vertical range. Moving it up or down within that range saves **zero** pixels. This is the smallest axis-aligned client enclosing both full displays at these desktop coordinates.

[SetWindowRgn](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowrgn) clips the window. [DXGI ResizeBuffers](https://learn.microsoft.com/en-us/windows/win32/api/dxgi/nf-dxgi-idxgiswapchain-resizebuffers) allows explicit dimensions or client-derived dimensions for an HWND. Neither tells us whether WoW allocates full-size intermediates, skips hidden fragments, or runs full-surface clears, AA, resampling and UI passes. A native screenshot measures captured output. It cannot expose earlier passes. Even a single full-size 4-byte plane would occupy 39.06 MiB versus 14.06 MiB at Mainhand size. This illustration excludes extra buffers, precision, compression and traffic. No VRAM exhaustion has been established.

## What the client exposes

The shared WoW knowledge project's status flagged older mirrors for review. After rebuilding its search index I checked WorldFrame, RenderScale and the screen/window declarations. The locked Forever 70938 and Era 70576 records left the exact builds unresolved. The following checks use the matching upstream UI source. The companion finding is indexed as `knowledge/offhand-forever-rendering-20261211.md` in the shared project.

- [Forever 71346](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/version.txt) declares [GetPhysicalScreenSize](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ScreenDocumentation.lua#L18-L52) and [C_VideoOptions window queries and size requests](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/VideoDocumentation.lua#L20-L123). A size request cannot specify a second game surface, desktop origin or complex clipping region. Manual Windowed placement is possible, with different borders and usable bounds.
- [Forever Graphics.lua](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_SettingsDefinitions_Shared/Graphics.lua#L875-L937) exposes separate RenderScale and UI size settings. The displayed render-resolution label multiplies selected or default window dimensions by the slider value. [Display changes refresh the setting](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_SettingsDefinitions_Shared/Graphics.lua#L1599-L1620). Reading that label does not measure a 3D target. Check UI sharpness separately at each setting.
- The originally requested [Classic Era 1.15.9.71313](https://github.com/Gethe/wow-ui-source/blob/7ad9be457306c17e91c6a4dac64a4c118342c41d/version.txt) has its own [window and scale settings](https://github.com/Gethe/wow-ui-source/blob/7ad9be457306c17e91c6a4dac64a4c118342c41d/Interface/AddOns/Blizzard_SettingsDefinitions_Shared/Graphics.lua#L602-L685) and [video declarations](https://github.com/Gethe/wow-ui-source/blob/7ad9be457306c17e91c6a4dac64a4c118342c41d/Interface/AddOns/Blizzard_APIDocumentationGenerated/VideoDocumentation.lua#L10-L78). [Offhand_Vanilla.toc](../Offhand_Vanilla.toc) loads the shared viewport and canvas code. Verify calls, slider limits, WorldFrame effect, UI sampling and timing independently there. No Era run is represented here.
- [Sunn Viewport Art](https://www.curseforge.com/wow/addons/sunn-viewport-art) and [Simple Viewport](https://www.curseforge.com/wow/addons/simple-viewport) are precedents for separating world framing from decorative panels. Their descriptions cannot establish pixel savings on this engine. Do not stack viewport owners. [Historical Offhand compatibility evidence](COMPATIBILITY.md#interpreting-windows-display-alignment) also documents why offsets matter.
- The supported controls reviewed can bound a visible world and position UI beyond it. No verified addon interface was found to inspect or choose scene/depth buffer dimensions, force per-pass scissoring, cull underneath an opaque texture, assign different per-display render scales, or choose the DXGI output. Treat these as engine-owned unless a supported control is demonstrated. A 16:9 frame preserves the intended shape geometrically. Confirm projection, field of view and pick coordinates with image and mouse checks.

The project already distinguishes [partial-area planning](CUSTOM-WORKSPACE-REGIONS-IMPLEMENTATION-PLAN.md#11-performance-behavior), [presentation experiments](COMPANION-GRAININESS-INVESTIGATION.md) and [older Lua CPU findings](ADDON-PERFORMANCE-20261025.md). The earlier Forever 71139 [display-mode comparison](ISSUES.md) captured a 2560×1440 screenshot stretched across a 4000×2560 client in Fullscreen (Windowed), including with Offhand unloaded. Its Windowed capture was 4000×2560. Keep standard Windowed for comparisons. A stretched single-monitor image would fail the quality requirement.

## Competing explanations and discriminating evidence

1. **Sync and desktop composition.** For straddling updates [DXGI Present](https://learn.microsoft.com/en-us/windows/win32/api/dxgi/nf-dxgi-idxgiswapchain-present) describes synchronization with the output containing the largest client intersection. Both intersections here are **3,686,400 pixels**. The documented rule leaves the tie unresolved. Neither the primary designation nor 59.9 FPS proves which output controls timing. A 16.67 ms step can also equal four 240 Hz periods. Check VSync, sync interval, waits, displayed cadence and dropped frames. [Independent flip eligibility](https://learn.microsoft.com/en-us/windows/win32/direct3ddxgi/for-best-performance--use-dxgi-flip-model) depends on window and buffer configuration. Measure mode changes before assigning cost to DWM.
2. **GPU work tied to the large client.** A higher uncapped GPU busy time at fixed WorldFrame that falls when only the enclosing area shrinks implicates size-sensitive work. Scene shading, full-client post-processing, UI blending, copies and memory bandwidth remain distinct possibilities. A gain with render scale alone cannot distinguish all of them. Capture pressure against the VRAM budget, clock/limit flags and long frames.
3. **WorldFrame and camera.** Hold the client fixed and reduce the frame at constant aspect. If GPU busy falls while framing stays equivalent, viewport-sensitive work exists. If only image size changes, substantial work may remain tied to the client. A flat result under sync, CPU limitation or an unchanged bottleneck is inconclusive. A wider unbounded world changes projection and scene contents, so it is a poor isolated Lua control.
4. **UI, Lua and other addons.** Panel-dependent tails, a large same-geometry UI-hidden delta or a recurring CPU spike would redirect the investigation. A saturated main thread can coexist with 48–51% total CPU. A utilization overlay alone cannot distinguish these cases. Stormwind population is a separate variable.

### Recurring work

[Init.lua](../Core/Init.lua#L1859-L1880) coalesces display/scale bursts over 0.75 s before ApplyFullLayout. [ScheduleSettledCompanionRefresh](../Core/Viewport.lua#L1311-L1342) schedules a guarded 1.5 s Forever reapply. The diagnostic flag records a completed refresh. It provides no rate. Count repeated display events if the window oscillates.

The [Forever bag controller](../Core/CanvasForeverBags.lua#L997-L1038) checks [IsSpannedLayoutActive](../Core/Canvas.lua#L607-L612) on OnUpdate when enabled, calling GetMetrics even before checking for a replacement bag addon. The exact path rebuilds tables, parses versions and computes panel scale keys. Check this with bags closed and open. Other candidates include [chat bubbles](../Core/ChatBubbles.lua#L760-L763) every 0.1 s, [bag state](../Core/BagPersistence.lua#L1249) every 0.2 s, [Edit Mode and popups](../Core/SeamRedirect.lua#L930-L950) every 0.25 and 2 s, [panel/bridge monitoring](../Core/Canvas.lua#L3033-L3050) and [workspace behavior](../Core/WorkspaceBehavior.lua#L230) every 0.5 s, and [chrome](../Core/WorkspaceChrome.lua#L226) every second. Feature and visibility gates apply. The [Retail controller fix](PERFORMANCE-RETAIL-CONTROLLER-FIX-20261025.md) concerned a different client and capability.

**Offline timing only.** The [replay below](#offline-replay) measured median batch means of 26.43 µs per spanned GetMetrics call (25.67–26.93) and 4.70 µs (4.53–5.37) for a synthetic single-window fallback. The latter uses an arbitrary smaller window. This makes a single such call a weak explanation for 8.53 ms. The total frequency, live API cost, observer work, garbage collection spikes and total addon contribution remain unmeasured.

## First capture

Run **A and B with current VSync on, then repeat A and B with VSync off**. Use the same character, stationary Elwynn viewpoint and usual addons throughout, including Offhand. Keep 100% scale, dynamic scale off, no foreground or driver limit, the same UI content and the same Companion monitoring state. Verify rather than assume the driver honors the choice.

1. Save the original graphics and profile choices. Photograph the camera alignment against two landmarks and record zone coordinates, facing, pitch, zoom, field of view and window mode. Warm the scene for two minutes. Stay out of combat. Keep weather, population, time, overlays, power settings and background applications as consistent as possible.
2. For A use **Restore Window**, then maximize by double-clicking the title bar. Record the Win32 client and WoW window before timing. For B use **Span WoW Now** with both full displays. Reload only when required for a changed plan. Verify the geometry, focus and settings after each transition. Close chat, menus and diagnostic dialogs before recording.
3. Change VSync or render scale through Graphics **while restored**, apply, then recreate the intended state. Graphics changes can reset the span. Discard transitions, lost focus, reloads, resets and scene interruptions with a recorded reason. If the window fails to settle, restore and stop that condition. Do not retry through instability.
4. After at least 30 stable seconds, collect 120 seconds per condition. Repeat at least three paired blocks, reversing A/B order and alternating the VSync block order. Recheck the original state at the end. Keep all slow frames within valid runs. For rare tails extend captures or add repeats. Restore VSync and all other preferences after the session.

A plateau that lifts with VSync off while GPU busy stays similar points toward pacing. A remaining gap with busy time tracking frame intervals merits the geometry and scale tests. Both effects can coexist. If the game still presents synchronized frames with VSync disabled, investigate driver overrides and mode before calling that run uncapped.

## Benchmark matrix

Use the first capture protocol throughout. For throughput comparisons use the verified unsynchronized block, then validate promising results with the player's preferred sync settings. Match each variant to its own reference within the block. Use a fixed empty workspace unless a panel set is specified. Preserve a separate pair reproducing the player's usual panel state.

| ID | Location | Window | Scale | Addons and condition |
| --- | --- | --- | ---: | --- |
| A | Elwynn | Restored, maximized | 100% | Usual set including Offhand, single-screen fallback |
| B | Elwynn | Full span | 100% | Same set, normal WorldFrame |
| C | Elwynn | Full span | 85% | As B |
| D | Elwynn | Full span | 75% | As B |
| E | Elwynn | Full span | 60% | As B |
| F | Elwynn | Full span | 50% | As B |
| G | Central Stormwind | Restored, maximized | 100% | As A, record crowd |
| H | Central Stormwind | Full span | 100% | As B, matched crowd and camera |
| I | Elwynn | Restored, maximized | 100% | All optional addons including Offhand unloaded |
| J | Elwynn | Full span | 100% | Offhand alone, required components only |
| K | Elwynn | Full span | 100% | Usual set, theme only, movable panels closed |
| L | Elwynn | Full span | 100% | As K plus same map zoom, bags and character panel each run |

Verify actual accepted scale values. If a value is unavailable, record the nearest supported value under its own label. Interleave B between scales and reverse order on alternate passes. Repeat at least 75% and 60% in A for a scale-response control. Split L into one-panel runs if it changes pacing. Reopen the same panels on Mainhand for a placement control where feasible.

### Additional controls

| Pair | What to hold or change | Interpretation and limits |
| --- | --- | --- |
| Restored size | Record Restore alone, Restore plus maximize, then the closest supported verified 2560×1440 single client. Record mode separately if changing it is necessary. | Quantifies the baseline resolution and aspect confound. If exact matching fails, report the mismatch. |
| Addon execution | Add I with only Offhand loaded in fallback. Add J with Offhand unloaded, leaving the window spanned. Repeat A/B unloading only Offhand among the usual set. | Completes the window × addon comparison. I vs J alone changes both factors. Offhand unloaded at full width expands the world, so time Lua independently. Verify it really unloaded after reload. |
| Spanning with no viewport | Compare the two all-addons-off windows. Separately compare B to dual mode toggled off at fixed HWND. | The first measures enlargement with a full world. The second changes viewport, scaling, routing and canvas together. The toggle leaves Lua loaded. |
| UI drawing | Compare K and L to the same scene with UI hidden using WoW's UI control. Recheck WorldFrame, camera and scale after restoring UI. | Hidden UI can leave handlers running or change the viewport. Reject a viewport change as a pure UI comparison. |
| Workspace fill | Compare a plain opaque theme with the usual theme, then a future diagnostic with only the background draw omitted and identical anchors. | Distinguishes UI blending from native clipping. Empty workspace still draws its background. |
| WorldFrame only | Future isolated QA fixture, same client, fixed UI, no other movers. Compare full world with centered 16:9 and two same-aspect sizes such as 2560×1440 and 1920×1080. Repeat inset vs full on one monitor. | Keep projection references and scene fixed. Compare GPU busy, visible landmarks and world detail. Restore original points on exit. No live anchor override in this investigation. |
| Native region and borders | In a separately reviewed build use the [existing presentation test paths](../Companion/Source/SpanPresentationTest.cs) to compare borderless clipped vs unclipped, then unclipped bordered vs borderless at identical client origin and size. | Shipping builds lack these switches. Avoid exposure over other displays or apps. Require safe rollback. A mode change is itself a result. Do not deploy historical test binaries. |
| Monitoring and composition | Compare stable span with Companion monitoring active vs paused, same HWND. Record DWM and game GPU activity separately where available. Compare supported single-display presentation modes separately. | Check foreground state and refresh, VRR, HDR, overrides and overlays. Avoid confusing Fullscreen (Windowed) stretch or a reset with better performance. |
| CPU vs GPU | Repeat identical instrumented pairs with the temporary probe. Separately use a common sustainable fixed cap below both measured rates to compare power, headroom and tail latency. | A fixed cap hides throughput. Watch per-core saturation, GPU idle gaps and callback spikes at the same timestamps. |

### Geometry controls available today

Use **Advanced > Workspace layout** and the two-monitor custom area editor. Save the original plan first. Left and top are pixels from the HP's **top-left**. Keep the Samsung at full size and the workspace empty. Restore before changing plans, review the new bounds, span and reload when the plan changes. Compare a full-size custom reference to standard first. Restore the standard plan and original HUD/profile afterward.

| Test | HP left, top | HP width × height | Predicted client | Question |
| --- | --- | --- | --- | --- |
| Full | 0, 0 | 1440×2560 | 4000×2560 | Does the custom reference reproduce B? |
| T1 | 0, 0 | 1424×2560 | 4000×2560 | A clipped 16 px inner strip leaves the outer rectangle tied. |
| T2 | 16, 0 | 1424×2560 | 3984×2560 | The same workspace touches Mainhand. The outer client intersects less of the HP. |
| P1 | 0, 0 | 1440×1440 | 4000×2554 | Same square UI area as P2, near-full bounding cost. |
| P2 | 0, 1114 | 1440×1440 | 4000×1440 | Same vertical extent as Mainhand, no void. |
| P3 | 0, 560 | 1440×2000 | 4000×2000 | Intermediate compromise, 21.875% fewer client pixels than full. |

**Offline planner result.** Compiled the four Companion C# source units from tag `v2.1.9-beta.6` in memory. Called [MonitorSelection.CreatePlan](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/e0682fe2dd745a2bba96fa1c8fc49d0c3ee7134a/Companion/Source/Program.cs#L1507-L1550) with the two observed display bounds, synthetic identities, SecondaryAreaEnabled and the six rectangles above. Every plan returned the listed bounds and unchanged Mainhand. These were calculations only.

- Repeat T1/T2 with VSync on and off. T2 removes only 40,960 client pixels (0.4%). A large on-only cadence change would favor presentation over simple pixel scaling. Region shape, window origin and output overlap also change, so this cannot prove output selection.
- Compare P1/P2 unsynchronized. P2 saves 43.75% of full-span area while giving up 1120 workspace rows. Both square cases have the same workspace area and WorldFrame size. Check effective scale, backdrop, region shape, actual client and projection. Compare a second time with UI hidden if geometry survives. A drop in GPU busy suggests avoidable rectangle-sensitive work at the price of workspace height. The percentage is **not an FPS prediction**.
- Top, center and bottom alignment of the full screens leave the same rectangle while the shorter screen stays contained. Test alignment with a planner first. Moving a display outside that interval can increase area. Changing desktop arrangement is unnecessary here.

### Capture and analysis contract

Keep one folder per run outside the addon package. Save raw time series, run ID, timestamp/time zone, order, duration, client/build, source comparison, OS/driver, addon versions and panel state, Companion plan, camera reference and all actual settings. Redact account, character, device identifiers and chat before sharing.

- Record Win32 client, outer bounds, origin, clipping, focus and transitions with [Watch-WowDisplay.ps1](../tools/display-capture/Watch-WowDisplay.ps1) using the Forever process ID and `-DurationSeconds 210`. Its Classic selector covers other clients, so leave Client at Any with the explicit PID. Pair with `/offhand diag full` before and after. Save native screenshots and `Logs/gx.log` before relaunch. With Offhand absent use separate instrumented repeats with the [display probe](../tools/display-capture/README.md), or mark unavailable fields. Do not install instrumentation in an all-addons-off baseline.
- Use a non-injecting Windows ETW capture such as [PresentMon console](https://github.com/GameTechDev/PresentMon/blob/main/README-ConsoleApplication.md). Example arguments for a compatible build are `--process_id <WoW-PID> --delay 45 --timed 120 --terminate_after_timed --date_time --output_file B-on-01.csv`. Return focus immediately and verify at least 30 stable seconds. Avoid duplicate capture sessions. Log tool version, chosen game swap chain, sync interval, PresentMode, present intervals, displayed durations, drops, present waits, GPU busy/time/wait and CPU busy/wait when available. Keep dropped presents in the application series. Report displayed intervals separately and count unavailable values. Capture timing cannot identify individual WoW render passes.
- Log synchronized sensor data at a fixed cadence, for example 1 s. Include GPU utilization, board power, clocks, temperature, limits, VRAM usage/budget, CPU total and per-core utilization, effective clocks, temperature and power. Separate device-wide readings from game counters. [The existing memory sampler](../tools/display-capture/README.md#nvidia-memory-capture-for-a-freeze) provides partial coverage. Record unavailable counters explicitly.
- For CPU attribution use [OffhandPerformanceProbe](ADDON-PERFORMANCE-20261025.md#live-measurement-package) in separate matched runs, `/ohperf start B01` through `/ohperf stop`. Save on normal exit before the six-result history rolls over. Record profiler availability, slow-tick deltas and maintenance timings. Its whole-client OnUpdate thresholds cannot supply a raw present distribution. Avoid resetting shared profiling or enabling extra overhead in the main comparisons.
- For each stable game chain use complete positive consecutive present intervals. Compute average FPS as 1000 divided by their mean in ms. Define 1% and 0.1% lows as 1000 divided by the mean of the slowest ceil(N × fraction) intervals. Also report p50/p95/p99/p99.9, maximum, counts over 16.67/33.33/50 ms, a histogram and a timeline. Do not equate percentile reciprocals or overlay lows with this definition. Show frame counts, per-run results, median paired deltas and ranges. Repeat inconsistent pairs. Keep latency endpoint names distinct.
- Compare original Mainhand crops at 1:1 for terrain, foliage, edges in motion, HUD glyphs and identical tiny UI lines. Use `/offhand verify` outside recording. Check a circular reference, horizon, two landmarks and character center for stretch or changes in field of view. Test selection near all four edges, cursor alignment and repeated camera turns. A sharp UI with degraded terrain supports separate sampling. Neither result measures internal resolution directly.

## Optimization decisions and feasibility

### Interpreting the scale sweep

Two simple models predict very different quality at the same setting. These are arithmetic projections assuming linear scaling on both axes. Neither model describes a measured target.

| Scale | Whole client × scale | Mainhand × scale |
| ---: | ---: | ---: |
| 100% | 4000×2560 | 2560×1440 |
| 85% | 3400×2176 | 2176×1224 |
| 75% | 3000×1920 | 1920×1080 |
| 60% | 2400×1536 | 1536×864 |
| 50% | 2000×1280 | 1280×720 |

The area-matching heuristic sqrt(Mainhand area / client area) gives **60%**. It equalizes total pixel counts under the full-client model. It cannot guarantee native detail in the primary view. Start quality review at 85%, and treat 60% and 50% as diagnostics. Compare GPU busy against squared scale for A and B, recording changes of resampler or AA path around 100%. A steeper spanned slope suggests additional scale-sensitive work. A persistent offset suggests work independent of that setting. Do not extrapolate a fitted intercept into an engine minimum.

| Option | Feasibility, potential gain and risk |
| --- | --- |
| Constrain the world | Already implemented at the frame level. Preserve native Mainhand and full workspace. Further engine-level restriction has no verified control. Revisit only if the fixed-window viewport test exposes a correctable layout fault. |
| Presentation | First priority when a sync or mode change dominates. A player-selected setting may improve pacing with no lost area but may introduce tearing, higher power or reset the span. Avoid automatic changes and undocumented window tricks. |
| Smaller client | P3 improved timed UI intervals and retains more working height than P2. Both displaced the saved HUD. Keep full portrait as default while testing a separately fitted layout, map fit, reachability and presentation. |
| Background or UI | Simplify only a measured expensive layer. Preserve theme, opacity, readability and hit testing. Keep native clipping for desktop access. Removing it does not shrink the client. |
| Addon work | If profiling identifies repeated geometry or UI writes, first count calls per frame and time each phase. Consider reuse within one callback only after proving a benefit. Stale geometry across resize, combat, profile or scale transitions risks misplaced secure UI. |
| Optional guidance | Reuse existing area summaries. After evidence, offer reversible suggestions based on measured GPU headroom, desired FPS, topology and tolerated detail. Avoid inferring capability from model name or writing CVars silently. |

For a practical lower bound, measure the fastest repeatable result with **full** portrait, correct WorldFrame, required UI and acceptable quality, against a matched single-display reference. Report the residual in ms on this hardware and build. An empty or cropped workspace is a diagnostic reference. No supported method reviewed can promise zero cost for the extra UI or a separate render surface. Hardware selection should follow the measured residual and the player's preferred quality and frame budget.

## Prioritized backlog and acceptance

| Priority | Next decision | Evidence required to proceed |
| --- | --- | --- |
| P0 | Separate HUD placement from client area in repeated full/P3 and P1/P2 pairs | Check a separately fitted HUD, chat and input. Preserve the original HUD. Verify WorldFrame and compare GPU busy and presentation intervals when trace access is available. Repeat with UI hidden only if geometry survives. |
| P1 | Repeat the Redridge scale checks in paired A–F blocks in Elwynn, bracketing 85% and 75% with 100%. Add Restore-only, native-size and P1/P2/P3 controls. Reserve T1/T2 for evidence of sync sensitivity. | Separate area, scale, time drift and presentation. Recheck with preferred sync settings. |
| P1 | Run I/J plus reciprocal controls, K/L and probe pairs. Repeat with populated panels and alternate which UI state goes first. | Separate Lua and provider costs from the small effect of hiding the empty UI. Reproduce relevant effects in G/H. |
| P2 | Only if ambiguity remains, review isolated WorldFrame, fill and native clipping fixtures | One variable at a time, no production hooks, preserve and restore ownership. If the supported evidence cannot resolve internal passes, leave that question open. |
| P3 | Present the measured trade-off and smallest justified change for review before coding | Prioritize guidance or an existing layout when sufficient. Keep each functional candidate independent and reversible. |

Proposed decision thresholds for a future candidate, subject to player priorities:

- Require at least three valid pairs per condition. Target a repeatable reduction in median frame interval or p99 of at least 10% and larger than repeat-to-repeat variation, with no material regression in the other metric, lows, dropped frames or latency. If ranges overlap heavily or signs disagree, extend testing. Confirm the benefit in normal play and review city tails separately. Compare like-for-like quality and workspace, labeling any reduced-area or reduced-detail result separately.
- Retain full 2560×1440 visible world, correct projection, player-approved image detail, crisp UI, matching mouse input, accurate planned bounds within the existing one-pixel check and usable portrait workspace. No silent crop, scale, cap, sync or driver changes.
- Check panels, OpenMap, chat, bags, saved positions and supported addon ownership across reload, cold start, restore, re-span, missing/stale topology and mixed-height/DPI layouts. Verify protected descendant actions and Edit Mode ownership in and out of combat with fresh error and taint evidence. Confirm original layout and input restoration. No sustained increase in CPU, memory pressure or recurring layout writes.
- Follow the [compatibility and release procedure](COMPATIBILITY.md#forever-release-pass) for a future change. This investigation's static checks and simulations leave both existing Forever backpack and workspace-restart release scopes pending. No release evidence was renewed.

## Validation record

The checkout compatibility check passed six manifests and 265 Lua suites. All 17 checker tests passed, and the addon validator checked paths, XML and Lua 5.1 syntax. The separate installed comparison reported the bridge difference described above. The shared knowledge project passed 154 tests and the new note was indexed. Its metadata validator reported an unrelated provenance mismatch for the previously imported `skills/n4ux-wow-addon-development/references/offhand.md`. That baseline and its recorded hash were left untouched. The exact-build UI findings above link directly to upstream source.

## VSync window recovery on Mainhand

On December 12, a local Companion candidate and the installed beta.49 addon were tested on Forever 1.60.1.71346. Each pass began with a confirmed 4000×2560 standard span over the left portrait and right landscape displays. In WoW's Graphics panel, applying Vertical Sync reproduced the reset in both directions. The Enabled setting persisted across the explicit re-span between passes.

| Graphics change | First sample stranded (UTC, December 11) | First sample restored (UTC) |
| --- | --- | --- |
| Disabled → Enabled | 23:45:06.938 | 23:45:12.033 |
| Enabled → Disabled | 23:46:15.113 | 23:46:20.186 |

Both times the same window shrank to an outer 2114×1353 at (−1440, −1114), retained its three-rectangle 4000×2560 clipping region, and regained a resize border. The candidate restored the original outer 2130×1392 at (215, 0) on Mainhand. Windows reported a 2114×1353 client and no clipping region. About five seconds elapsed between the first stranded and first restored samples. The next span requires **Span WoW Now**. The final settings file recorded VSync 0 and RenderScale 1, and the installed Store Companion was relaunched.

The native trace is `dist/mainhand-recovery-qa/live/window-20261212-004457-004.jsonl`. The tested executable's SHA-256 is `2ace01f5c1940983f8154dd39318687af10edf7d4c7cbd9133ca84f2974bb9b6`. This live test covered the standard local span. The separate character HUD fit for shorter Companion layouts was exercised in the Lua regression suite.

### In-game recovery on December 12

The earlier native trace establishes where Windows put the game. The player
later found the Game Menu unreachable on addon Beta 50 with the separate
rapid-relaunch Beta 7 Companion. On enabling VSync the smaller client
reported 2114×1353, `MISMATCH`, `isSpanned=false` and UIParent
1874.9445×1200. The visible-state flag for GameMenuFrame was true.
Its center was still anchored to UIParent's bottom left at (2231.7949,
595.6921), with effective scale 0.64 on both frames. This placed the center
356.85 UI units past the right edge.

Forever's [stock menu](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_GameMenu/Shared/GameMenuFrame.xml#L7-L15)
starts at UIParent center. [Opening it](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_GameMenu/Shared/GameMenuFrame.lua#L38-L41)
does not explicitly replace the anchor. Offhand had tracked absolute
points for the protected menu only. The first test ZIP, SHA-256
`5b62bf8d91646ea901f0d21e23d6e3ab678c78a0774b4b4d87a0699f372f9928`,
also tracks the ordinary menu and releases a matching point on a settled
resize or the next native toggle. Lua tests cover open and hidden frames,
early Escape, combat deferral, a changed point and controller ownership.

The player could open the menu, backpack and map after disabling VSync
and after enabling it again. The original report of invisible bags and map
did not recur consistently, even before the fix. No trace establishes
whether the unseen menu blocked those inputs.

After the next span, an already open Baganator 872 backpack remained on
Mainhand. Its workspace entry was missing. The root was clamped at
BOTTOMRIGHT relative to BOTTOMRIGHT with offsets (−31.99999, 139.99998),
matching Offhand's temporary (−32, 140) point. Restoring the saved
workspace coordinates from before the reset returned it to Offhand.

The combined candidate remembers the temporary anchor in memory. If
the backpack capture runs before normal placement, it preserves the saved
position and requests one restore for that display transition. A changed
anchor or workspace record ends that ownership. The new Lua case reproduced
loss of the position before the change and passed afterward. It covers the
observed point rounding, combat deferral, an open backpack, a closed bag
reopened later and a deliberate move to Mainhand. The original regression
had called the normal position restore before allowing capture to resume.

**Passed live on the combined test ZIP** `1636c92b83466736d20b5c3c85d6799a1f76b52e5bddaddb850d081e7a817e2f`.
The player confirmed that the open backpack returned to its original
Offhand spot after re-spanning in both VSync directions. The saved
workspace position at the reload preceding this pass matched the original
coordinates. Menu and map access were confirmed on the preceding menu
build. The final reply covered backpack placement only.

## Offline replay

For the isolated GetMetrics comparison, run the following in standalone Lua 5.1.5 from the checkout root. The first column identifies the simulated client width. The second is microseconds per call using os.clock batch timing. The synthetic scale, device names and fallback geometry are test inputs. No frames, live client or GPU are involved.

```lua
local a={isForever=true,db={enabled=true},companionMinVersion="2.1.2-beta.19"}
OffhandDB={preferredGeometrySource="EXACT"}
for _,m in ipairs({"ManualCanvas","WorkspaceRegions","WorkspaceScale","Viewport"}) do
  assert(loadfile("Core/"..m..".lua"))("Offhand",a)
end
local w,h=4000,2560
UIParent={GetWidth=function() return w*768/h/.366 end,GetHeight=function() return 768/.366 end}
GetPhysicalScreenSize=function() return w,h end
OffhandCompanionTopology={schema=1,companionVersion="2.1.9-beta.6",mode="DUAL_DISPLAY",
  physicalWidth=4000,physicalHeight=2560,game={x=1440,y=6,width=2560,height=1440},
  workspace={x=0,y=0,width=1440,height=2560},mainhandDevice="R",selectedDevices={"L","R"},
  panelScaleMetadata={version=1,game={device="R",percent=100},
    workspaces={workspace={device="L",percent=100}}}}
for i=1,10 do
  if i%2==1 then w,h=4000,2560 else w,h=2114,1353 end
  local v=a.Viewport
  assert(v:GetMetrics().isSpanned==(w==4000))
  collectgarbage("collect")
  local t=os.clock()
  for j=1,30000 do assert(pcall(v.GetMetrics,v)) end
  print(w,(os.clock()-t)*1e6/30000)
end
```
