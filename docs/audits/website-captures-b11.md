# Website screenshots · Companion Beta 11

31 December 2026 · Private review · [In-game captures completed in the follow-up pass](website-captures-b56.md)

## Companion

The 12 PNGs in `Website/assets/offhand-companion-b11-*.png` come from the Windows Forms controls in [Companion](../../Companion/Source/Program.cs) and the workspace editors at `999c7451`. The Companion source matches the First Map R6-B11 release source at `5344bfb7`. These are off-screen captures of the development UI. No live Store session or client connection is depicted.

A local rendering fixture used the same control and layout methods as [the dashboard checks](../../tests/CompanionLayout.cs) and [workspace checks](../../tests/CompanionWorkspaceUx.cs). It used temporary preferences, omitted the notification tray and polling timer, and rendered the controls into bitmaps at 100% scale. Owner-drawn selectors use the controls’ own DrawItem handlers. The troubleshooting text uses the native rich text print path. Captures exclude desktop pixels, cursor and control overlays. Only the client area or the relevant panel is retained.

- Setup and display diagnostics use the main pair of 2560 × 1440 displays. The app is in its waiting state before WoW starts. The desk shows the configuration crop.
- The layout chooser shows the optional editors enabled. The examples use the actual editor controls with sample layouts, including a 5120 × 1440 ultrawide and a three-display plan with two workspaces.
- The shared-screen editor uses the existing portrait example. A 998-pixel top offset and a 1562-pixel workspace occupy the full height of a 1440 × 2560 screen.
- The earlier desk and linked legacy images remain available for comparison. No listing, live product or Store submission changed.

## Add-on during the initial capture pass

Windows was locked. The live-client skill and Computer Use rules require a user unlock before resuming. WoW never reached the world. At this point the desk still labeled the add-on images as earlier examples.

The shared knowledge query for Forever 1.60.1.71619 did not provide an exact capture workflow. The local compatibility check ran the 315 Lua suites and identified the installed QA10i baseline. The isolated Beta 56 installation matched all 305 files from the [verified R6-B11 package](first-map-qa10i-r6-b11.md). The registered Windows launcher opened the older Beta 7 Companion. That instance was closed and excluded. All 715 tracked files were restored and their hashes verified. The shared desktop reservation was released.

The [Beta 56 capture pass](website-captures-b56.md) subsequently replaced those examples and verified the restored environment.

## Website checks

- All 12 assets decoded in Chromium, Firefox and WebKit at 320, 390, 1366 and 1440 CSS pixels wide. Checked intrinsic dimensions, alternate text, image links and the enlarged desk previews.
- The desk regression suite passed in all three engines. The homepage, setup tour and static integrity checks passed. The integrity test checks PNG dimensions and references for this image set.
- The gallery and extracted local review package are under `dist/website-captures-b11/`. The review archive starts at `Compare.html` and the small image pack starts at `Review.html`.
