# Offhand interactive desk · Six first-visit improvements

31 December 2026 · Private review 4 · Based on `5f990bc4`

This implements the [desktop and mobile audit](website-desk-desktop-mobile.md) on the [interactive desk](../../Website/desk/index.html). The public landing page, release downloads, Companion and addon files are unchanged. The earlier previews remain available.

## What to try

| Phase | Change | Acceptance check |
| --- | --- | --- |
| 1 · Install | **Get the addon** is the main download. ZIP, upgrades and portable versions are together. **Place it myself** is the starting choice. Selecting the Windows, Linux or Mac link also selects the matching instructions. | From a fresh visit, continue with just the addon. Check the guide offers manual setup. Change platforms and verify the instructions follow. The preview identifies the two pending Betas before the public download links take you away. |
| 2 · Place WoW | The guide names the app or screen for each action. Change the method, arrangement and game side without starting again. The 20-second trial uses the appropriate Windows or Linux button names. | Try manual ultrawide, stacked displays, a pair, portrait and three screens. Reverse the order. Check the game area, confirmation and recovery instructions. Check FancyZones and macOS. |
| 3 · Follow on a phone | The relevant screenshot and help appear before Next. Secondary examples expand in place. | Open the guide image, Windowed mode help and **Wrong screen?**. Rotate or resize the window. The same chapter should stay in view. |
| 4 · Continue on PC | The phone Install step and the menu offer **Continue on PC**. The handoff contains the chapter, placement method, arrangement and side. | From a local file, copy a code. In a second preview, use **Menu → Continue on PC → Open a setup code**. A site served over HTTP or HTTPS offers a link instead. Reset from Help. |
| 5 · See it in action | The real player setups appear earlier on phones. The video and illustrated tour have distinct labels. The comparison reads **See without Offhand** and **Show Offhand**. | Check the photos at 320 × 568 and 390 × 844, try a player’s arrangement and return to setup from the tour. Open a fresh landscape page and verify the header stays visible. |
| 6 · Play | **Make room for Discord** opens the shared-screen example from Map, Gear & bags or Chat. The caption explains that the pictured player has a video in the free space. | Open another example or a detailed guide, go back, then close. Confirm the original Play activity is still selected. Try restoring one screen. |

The platform wording follows the [Windows Companion source](../../Companion/Source/Program.cs), the [Linux guide](../../Companion/Linux/README.md) and the [manual setup instructions](../../Website/manual-spanning.html). The layout control changes the website preview and guidance only.

## Browser and package checks

- [Desk regression suite](../../tests/website-desk.py) in Chromium, Firefox and WebKit, including keyboard and touch input, 200% text, reduced motion, continuous reading, history, saved preferences, blocked storage, script-free alternatives, the tour, player photos, help and Studio. A repeated WebKit resize originally skipped from confirmation to Play. A regression check now follows the same chapter through desktop, phone, tablet and back.
- Additional Chromium geometry check across 13 desktop sizes from 1024 × 680 to 2560 × 1440. All 650 combinations of size, method, layout and side fit the monitor frames. At 390 × 844 and 1440 × 900, the extracted preview restored all 300 valid setup codes at each size. These were additional local checks outside the committed suite.
- Local hosted-link simulation and separate browser contexts covered old choices, invalid codes, reset and copy fallback. The link omits query parameters, local file paths, Studio contents and account data. Browser sharing and clipboard success used test doubles.
- The existing website integrity, first-map and setup-tour suites covered 691 local references, 56 captures, 46 local CurseForge targets, 50 viewport checks and 12 setup examples. The four Background Studio suites covered package generation, import, library updates and 96 website-to-Lua fit and crop comparisons.
- Extracted the private ZIP, opened `Review.html` without a server and followed Overview through Play at 1440 × 900, 390 × 844 and 320 × 568. Exported and reimported a Studio media ZIP at the first two sizes. The review folder contains screenshots alongside the ZIP.

## Review limits

These checks used desktop browser engines and emulated mobile viewports. A physical phone, operating system share sheet, a real external install and a fresh WoW session remain separate checks. Before publishing, verify the linked public builds match the screenshot versions, then remove the preview warning and update the pending release wording. No deployment or store submission was made.
