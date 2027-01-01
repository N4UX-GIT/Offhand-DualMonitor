# Website Update 2 · Desk prototype

**Private comparison build, 31 December 2026.** [Update 1](../../Website/index.html) · [Open the desk](../../Website/desk/index.html) · [Go directly to the game guide](../../Website/desk/index.html#start-in-wow)

Update 1 is preserved at `778d9604` on `codex/website-update-1`. The experiment lives on `codex/website-update-2-desk` and has no navigation link from the original pages. It keeps the current homepage, listing, public downloads, add-on and Companion in place. The shared menu script hides duplicate navigation only in the desk's named reference viewer.

## What to try

- Scroll from the original headline through Install, In WoW, Position, Reload and Play. Use the chapter links to skip ahead. The desk stays in place when there's enough space. Phones, short windows and enlarged text can use ordinary stacked sections.
- On the opening screen, swap displays, compare a map covering the game with a separate workspace and hide the text to inspect the original capture. The desk models a portrait workspace and a landscape game screen. Other arrangements remain in the full layout tour under Help.
- Choose Windows Companion, manual placement or FancyZones during installation. The following steps use the selected method. Change it later under Help or on the second monitor. Choices affect the example only and reset on a fresh visit.
- Open a player photo, video, setup screenshot, recovery instructions or detailed reference and close it. The original step remains in view. Downloads, community links and the separate Background Studio tool can open externally.
- Without scripting, the standard route remains readable. Follow the complete setup link for other placement methods. The reference pages and first-map fallback cover differences between clients and releases.

## Evidence and limits

The shared knowledge project returned installation evidence in `docs/offhand-website-installation-evidence-20261127.md`. The build-filtered query for Forever 1.60.1.71619 supplied no exact walkthrough answer. The English control names and sequence follow the checked-in `Locales/enUS.lua`, `UI/Onboarding.lua`, website references and [R6-B11 verification](first-map-qa10i-r6-b11.md). First Map remains conditional. The linked portable Windows build is the public Beta 9.

Run `python tests/website-desk.py --browser chromium` and repeat with `firefox` and `webkit`. All three Playwright engines passed the local tests for links, five desktop sizes, scrolling, keyboard, browser history, transfer endpoints in both directions, reduced motion, setup branches, restore, six photos, video cleanup, embedded guides, responsive layouts and the script-free route. Update 1's two Chromium browser suites, website integrity checks and Background Studio suites also passed.

Real players have not compared the two versions. Before adopting this version, observe first-time users finding the required download, returning from the optional app and finishing the guide without coaching. Check a real phone, screen reader and high zoom. Check all public destinations against the intended release. No game launch, external download or publication is part of these website tests.
