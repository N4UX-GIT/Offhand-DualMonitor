# Interactive desk review · 31 December 2026

This local iteration builds on the [Beta 56 captures](website-captures-b56.md) and [Companion Beta 11 captures](website-captures-b11.md). Open `dist/desk-polish/Website/desk/index.html` or extract the private preview ZIP and open `Review.html`. For source development, serve `Website` over local HTTP and visit `/desk/`. The downloadable preview uses the existing offline Studio builder so local file restrictions do not prevent its JavaScript modules from loading.

## What to look for

1. Start the tour and select the last scene in **Explore layouts**. **Get Started** closes the viewer and puts focus on **Get the addon**. Install keeps Windows and Linux visible together when Companion is selected. Manual placement includes the macOS guide.
2. Follow the normal first-run path. The guide starts automatically and `/offhand guide` is the fallback. Reload separates the Mainhand preview check from the expected split after confirmation. The HUD-first option remains available. See [the guide launch and command handling](../../Core/Init.lua) and [the button labels](../../Locales/enUS.lua).
3. Switch between Map, Gear & bags and Chat at **Offhand equipped**. Try Show before, swap sides and switch to Ultrawide split. Fix my setup includes map recovery. Chat detachment is described for Forever.
4. Select N4UX or a player setup and try the arrangement. The gallery omits the original-file action. Images displayed on the web remain accessible to the browser.
5. Open Studio from the menu, choose an image, close and reopen. The current page keeps the image in memory. Reloading the page ends that session.

## Local verification

- The desk suite passed in Chromium, Firefox and WebKit. Coverage includes all five arrangements, three placement methods, eleven tour scenes, keyboard and pointer handoff, reduced motion, before and after comparisons, and reopening Studio. Tour and Studio checks were repeated in all three engines after the final spacing and camera adjustments.
- The first-map, setup-tour, integrity and four Studio suites passed. Integrity covered 691 local references, 56 captures and 46 local listing destinations.
- Chromium tested the hosted and extracted paths. The tour preserved manual placement over HTTP. The extracted preview completed the Companion path. Studio generated a media ZIP from a local image in both cases. The extracted preview’s media ZIP passed its CRC check.
- Preview archive SHA-256 `6d85e5537b2fdf76e1530afc69e46a527bb15c430245115bdcb9f0450456dcfe`.

No live publication, external installation or game-client testing was part of this website pass.
