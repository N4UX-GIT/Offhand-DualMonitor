# Offhand · First visit implementation and verification

31 December 2026 · Private website candidate · No deployment

Open [the interactive desk](../../Website/desk/index.html). The [earlier homepage](../../Website/index.html) remains the reference for full guides and the fallback landing page. The prior interactive design is preserved at `039398f6` on `codex/website-desk-layouts`. The [audit](website-desk-first-visit.md) records the starting point.

## Changes and acceptance

| Phase | What changed | Evidence |
| --- | --- | --- |
| 1 · Mainhand instructions | Install, place WoW and check the map form one path through the six scenes. Method, Windowed mode, backups, placement acknowledgment and the visible confirmation choices all come before Next. | The Mainhand-only test reads the actual visible text and follows Next on all three routes at 320, 375, 390 and 1440 CSS pixels wide. It checks that Next is the last visible control in each instruction block. |
| 2 · Navigation | Page Down no longer jumps over In WoW. Chapter links and the pager add history entries. Scrolling replaces the current fragment. Layout, sides, method and continuous reading are retained for the tab. Help offers reset. | Five consecutive Page Downs at 1366 × 720 and 1366 × 900, wheel, Back, Forward, Home while comparing, refresh, blocked storage, resizing, older fragments, recovery and the photo shelf. |
| 3 · Downloads and handoff | The addon is the only required download. Windows Companion, manual placement and FancyZones remain distinct paths. The guide branches on the wording of the confirmation the player sees. Public and pending builds are labeled separately. | ZIP upgrade guidance, installed-player shortcut, fallback confirmation, manual calibration, alternate methods, public links and the release source comparison below. |
| 4 · Comparison and photographs | The desk keeps the original tagline, game capture, credits, five layouts, swap, 11-scene tour and recording. Show before works on a phone. Try this arrangement sets the layout and orientation from a photo. | Both directions of map movement, reduced motion, full game view, all six photos and originals, gallery shortcuts, arrows, Escape, focus and video cleanup. The Lodenk, Kaylani and curved examples explicitly identify the nearest preset. |
| 5 · First success and recovery | The player checks character centering, map access and the title bar. The guide explains the 20-second trial and how to return to one screen. Optional illustrations cover gear, detached chat and space for another desktop app. | Tested the success and troubleshooting branches, nested recovery, HUD links, all three examples, guide links, enlargement and return. The custom-area example shows video sharing a screen. None of these previews inspects or changes a real installation. |
| 6 · Access and loading | The brand uses its visible text. Enlarged text and small screens flow as a document. Desktop users can select Help → Read all steps on one page. Small icons and demand-loaded guide images replace eager media requests. | Keyboard, forced colors, 200% root font, compact selector, blocked scripts and media, deferred downloads, local HTTP and automated accessibility checks below. |

## Regression evidence

- [Desk suite](../../tests/website-desk.py) with Playwright Chromium, Firefox and WebKit. Each engine exercised the setup, menus, reference pages, screenshots, layout controls, first-map decisions, recovery and the fallback. The default Playwright WebKit configuration tabs through form controls. Its link order was checked in the document and by direct keyboard activation. Chromium and Firefox traversed the installation links with Tab.
- [Site and listing integrity](../../tests/website-integrity.mjs) checked ten reference pages, 622 local references, 46 listing destinations, release labels, public portable pins, the noindex flag and deferred assets. The original homepage and setup tour suites passed. All four Background Studio suites passed, including 96 region comparisons. Companion preferences and packaging checks passed.
- Additional Chromium checks covered forced colors with 2× display density at 320 × 675, 844 × 390, 1280 × 720 and 1440 × 900. Separate 200% root-font checks at 320, 390, 1280 and 1440 CSS pixels found no document overflow. The enlarged header scrolls away. Automated axe-core 4.14.1 checks reported zero violations in 18 desktop and 16 mobile states. These tests do not establish WCAG conformance.
- Cold Chromium requests for the local desk dropped from 19 files totaling 4,522,926 bytes to 13 totaling 1,443,027 bytes, about 68% fewer bytes. At 1440 × 900 and 390 × 844 with an 80 ms, 5 Mbit/s local HTTP simulation, Resource Timing reported 1,446,927 transfer bytes on first load and 600 on reload. This measures a local server and browser cache. Production hosting, compression and cache policy can differ.
- Extracted `dist/first-map-desk/Offhand-first-visit-review.zip` into a separate temporary folder, verified its CRCs and opened each version from `Compare.html`. Exercised the current tour, stacked manual setup through Play, the shared-monitor image and one-screen recovery from the extracted desk. SHA-256 `5b3545c7d52d2ac52641449c0f44aa5c1ad3ca1cef569d0397d899401aa19ae2`.

## Versions and evidence boundaries

The [addon manifest](../../Offhand.toc) identifies 2.1.5 Beta 56. The [Windows Companion source](../../Companion/Source/Program.cs) identifies 2.1.9 Beta 11. The two local R6-B11 ZIP digests match the [previous release report](first-map-qa10i-r6-b11.md). The addon’s downloadable portable pairing still names Beta 9, consistent with [release preparation](../COMPANION-NEXT-RELEASE-PREPARATION.md). The pending versions appear on the desk under Other downloads, the fallback homepage, the Companion guide and the local listing draft. Existing Beta 55 and Beta 9 destinations retain their own labels. No release binaries, store submissions, tags, live installations or public pages changed.

The shared WoW knowledge project status check succeeded. The Forever 1.60.1.71619 setup question returned no exact walkthrough. Its website installation evidence covers TOC placement and Windowed mode. The [actual English controls](../../Locales/enUS.lua), [onboarding flow](../../UI/Onboarding.lua) and Companion release notes supplied the product wording. The browser tests cover the instructions. Prior game QA remains separate.

## Before publishing

- [ ] Run the [five first-time sessions](website-desk-first-visit.md#five-first-time-sessions). Record wrong turns, time to a usable map and successful restoration.
- [ ] Check a physical phone, browser zoom, Windows text scaling, keyboard and screen-reader output, including closing an embedded guide and returning to the same step.
- [ ] Confirm the uploaded addon, portable checksum, Store rollout and listing versions. Only then replace pending labels and version-specific links.
- [ ] If promoting the desk to the homepage, retain a stable reference homepage for the embedded FAQ, client list and setup details. Verify the final hosted paths and incoming listing links. The current preview stays under `Website/desk/` with indexing disabled.
