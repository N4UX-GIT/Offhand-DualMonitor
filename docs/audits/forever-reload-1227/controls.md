# Forever reload controls on QA5

The [faster action bar capture](action-icons.md) caught a brief incomplete bar even on stock Forever. A zero in the table here means that the first sample was filled at this capture rate.

On 27 December 2026, the Offhand workspace image flashed through the map in **three of three** baseline restores with the map open. It was absent in **four of four** final restores. Action icons could still fill late with either group of addons running independently.

## Live comparison

These tests used Forever 1.60.1.71619, Offhand 2.1.5 Beta 55 `zones-border-layout-qa5` and Companion 2.1.9-beta.9. Each fresh session started with the same saved preferences and character near Shadowfang Keep. The selected right Mainhand was Display 1 at 2560 × 1440 and 96 DPI. WoW fit the 16:9 windowed request into a 2405 × 1353 drawable before spanning to 5120 × 1440. Render scale and UI scale were 1.

The controls kept installed files fixed. The seven disabled audio packs remained parked. Stock used just the three enabled Blizzard modules. Offhand alone added only Offhand. Its code could still read the installed code-free media package, as the captured artwork confirms. The other-addons control excluded both Offhand entries. The normal set included all 22 selections, including OpenMap 0.8.19.2 and Baganator. The client wrote the expected selection in every session.

Loading art and world times start at the client log's loading enable marker. Icon and terrain times start at the first sampled world frame. A zero means the icons were visible in that frame. Each row represents one reload.

| Configuration | Loading art | World | Action icons | Terrain |
| --- | ---: | ---: | ---: | ---: |
| Stock, map and bags open before reload | 2.314 s | 5.234 s | 0 ms | Closed |
| Stock, both closed | 2.321 s | 5.301 s | 0 ms | Closed |
| Stock, both closed again | 2.340 s | 5.380 s | 0 ms | Closed |
| Other addons, map and bags open before reload | 2.557 s | 7.023 s | 36 ms | Closed |
| Other addons, both closed | 2.499 s | 6.911 s | 33 ms | Closed |
| Offhand alone | 2.441 s | 5.756 s | 45 ms | 45 ms |
| Offhand alone, map closed | 2.485 s | 5.877 s | 0 ms | Closed |
| Offhand alone, map reopened | 2.382 s | 5.727 s | 40 ms | 78 ms |
| Normal set | 2.702 s | 7.833 s | 84 ms | 465 ms |
| Patched Offhand alone | 2.442 s | 5.891 s | 45 ms | 45 ms |
| Patched Offhand alone, repeat | 2.520 s | 6.228 s | 0 ms | 40 ms |
| Patched normal set | 2.716 s | 7.962 s | 79 ms | 460 ms |
| Patched normal set, repeat | 2.755 s | 7.944 s | 79 ms | 473 ms |

All 1,341 loading samples differed only within the progress bar. The capture sampled the game at 2560 × 720. Run medians ranged from 36 to 39 ms and the longest interval was 59.25 ms. Timing uses capture midpoints and the first sample showing the change. For icons and terrain, we compared fixed crops against their final appearance using mean absolute RGB differences below 2 and 1 respectively on a 0–255 scale. These are sampled observations. Sub-frame changes, smaller details and effects outside the capture may escape detection.

## What changed

Two diagnostic reloads showed world entry scheduling a deferred restore and the display callback consuming the pending restore in the same update. When the deferred callback ran 132 and 130 ms later, the map was already visible. An experiment that delayed both paths still showed blank icons for 37 and 42 ms, and terrain arrived at 125 and 151 ms. A further run with the map left closed still showed empty icons for 35 ms. Those diagnostic runs are excluded from the table.

The final fix leaves panel timing alone. It records the active profile on the first Forever UI reload, then checks for a hidden-to-visible map transition in the shared restore routine. Only the actual destination workspace holds its custom image and dim layer for two UI updates. The solid background stays visible. A theme change cancels the pending reveal. The map, HUD, bag providers, quest list and input handlers keep their existing behavior.

## What remains

- The stock and other-addons controls left the map and bags closed. A separate manual stock map opening showed a plain map background, terrain 41 ms later and remaining panel art over the next few samples. Stock therefore provides a control for map drawing, with no automatic panel restore to time.
- Both addon groups could show empty action slots independently. The samples do not identify a single cause or exclude an additional cost from Offhand. The normal set still reordered quest headings and filled bag icons by 79 ms in both final runs. The map header and side edges matched their final pixels by then. Terrain continued to fill within the panel. We saw no repeated jumps of the window borders.
- With Offhand alone the native backpack appeared once about 1.4 s after world return, consistent with the existing 1.5 s scheduled restore. It did not repeatedly move or toggle. The normal set uses a different bag provider.

## Verification and cleanup

The installed comparison flagged a different QA branch, including display handling and map changes. Only the Init, Canvas and UserMedia changes were temporarily applied to QA5. The checkout passed 267 Lua suites, 17 checker tests, six-manifest validation and the whitespace check. The workspace simulation covers display-first and entry-first restoration, a changed profile, actual region versus saved region, an already open or closed map and canceled media holds. Historical release scopes still require their own tests.

After the client exited, the three temporary files and the Companion recovery file matched their original hashes. All 22 backed-up settings files matched byte for byte. Companion regenerated its topology record with the same span as the first test. BugGrabber had no new records. The local comparison in `dist/reload-controls-71619/comparison.html` contains cropped frames and per-run timings. It is excluded from the addon package.
