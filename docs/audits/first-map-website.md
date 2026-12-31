# First Map website and CurseForge review

31 December 2026 · Private work on `codex/first-map-qa10i` · Based on `f2888d20`

**Hold both public surfaces.** [Homepage](../../Website/index.html) · [Walkthrough](../../Website/index.html#setup) · [CurseForge source](../CURSEFORGE_DESCRIPTION.md) · [Still comparison](../../Website/assets/offhand-map-comparison.png) · [Design brief](../WEBSITE-AND-CURSEFORGE-PLAN.md)

The player sees **Equip your Offhand. Dual wield your monitors.** alongside the real desk and its matching game capture. Spada, Lodenk and Kaylani appear before the guide. The photographs show what people actually use. The illustration explains how the game window changes.

## Six phases

| Phase | Implementation and local evidence |
| --- | --- |
| 1. Copy and pictures | Home and listing use the original line, the same required download, optional app, setup choices and recovery. Compared with `f2888d20`. No old homepage ID, link destination, image source or listing URL was lost. The full-size viewer cycles through six original images, with credits, original-file links, Escape, arrows and focus return. |
| 2. See the result | The guide opens on a working two-screen example. **Show before** puts the map over the game and **Show with Offhand** moves it back. Checked both positions and sizes in both directions on paired, stacked, portrait, triple and split displays. The original 30-second capture remains opt-in. All eleven demo selections and the return to setup worked. |
| 3. Follow the steps | Three numbered HTML steps cover install, placement and first map. A single example follows the six sections on larger displays. Native scrolling, deep links, keyboard controls, browser history, opening other download methods, manual placement and recovery were exercised. Phones and short windows retain user-controlled steps. |
| 4. Motion and access | Scroll-driven motion ends in a still frame. Deliberately stepping through the existing interactive example retains the looping map and pause control. Tested pause persistence and resume, reduced motion, forced colors, delayed scripts, blocked images, text-only operation, enlarged text at 320 CSS pixels and emulated touch. Fixed a layout-change overflow, final-step clipping, a pause override and a short-screen sizing issue in WebKit. |
| 5. Listing | Real desk first, player credits and links, one static before/after comparison, three numbered steps and an [uncropped gallery](../../Website/assets/offhand-player-setups.jpg). The GIF is opt-in because playback controls on the author page remain unverified. The local Markdown rendering passed at 320, 390 and 1360 pixels. Checked the walkthrough, existing-install and gallery links by opening the local destinations. All 46 references to website pages, anchors and repository images resolved locally. |
| 6. Regression and release | Ran the checks below. Saved a local rollback copy of the preceding site and listing. Attended review and live listing verification remain open. No tracking, new public releases, Store submissions, uploads or changes to the add-on or Companion. |

## Reproduce the checks

Use the repository's website test environment with Python Playwright and the corresponding test browsers. The browser tests use local files and intercepted requests. The tests never start WoW.

```powershell
node tests/website-integrity.mjs
python tests/website-setup-tour.py
python tests/website-first-map.py --browser chromium
python tests/website-first-map.py --browser firefox
python tests/website-first-map.py --browser webkit
Get-ChildItem tests/background-studio*.mjs | ForEach-Object { node $_.FullName; if ($LASTEXITCODE) { throw $_ } }
```

The new suite passed in Chromium, Firefox and WebKit. WebKit's default Tab behavior skips links, so the test focuses the skip link explicitly before testing keyboard activation there. The existing Chromium suite passed its 12 examples, nine touch tours, three manual links, 10 menus, 50 viewport checks and accessibility alternatives. Static checks covered 10 pages and 622 local references. All four Background Studio test files passed.

The Companion preferences suite passed, including public and prepared version guards. All 112 Python tests and 315 Lua suites passed. The compatibility checker with `--require-fresh-live --package` accepted the existing backpack and workspace records for the private R6-B11 add-on ZIP. This run checked source and package identity. No new client session or installed-folder comparison was performed. See the [original live report](first-map-qa10i-r6-b11.md) for its limits.

In isolated folders, both the add-on and Complete ZIPs in `dist/paired-first-map-qa10i-r6-b11` passed checksum and archive integrity checks. For each ZIP, extracted just `Offhand/` into a fresh AddOns folder and into a fixture built from tag `v2.1.5-beta.55` with simulated generated files. All 305 add-on files matched the expected bytes in each case. Six TOCs were directly under the add-on folder. Restoring the two backed-up files preserved topology and Forever state while retaining the new window coverage file. No EXE entered AddOns. These are filesystem tests.

The wording follows `Locales/enUS.lua`, `UI/Onboarding.lua`, Companion controls and the R6-B11 Forever 1.60.1.71619 report. The shared WoW knowledge search and build-specific query supplied supporting installation evidence in `docs/offhand-website-installation-evidence-20261127.md`. The candidate source and observed client behavior determine the conditional map and HUD choices.

## Attended review

- [ ] Start five new players on the listing without coaching. Ask what Offhand does, which download is required and how to undo the change. Aim for at least four correct answers out of five **on each question**. Record wrong downloads, missed handoffs, elapsed time to a usable map and whether undo succeeded. Use direct observation with consent.
- [ ] On physical phone and desktop browsers, check navigation with touch, keyboard, actual browser zoom and a screen reader. Verify that gallery captions identify the photos, step announcements stay quiet during scroll and focus returns after closing. Include reduced motion and a slow connection.
- [ ] Walk through a first install and an upgrade using the actual proposed public files. Verify the game screen, available map or HUD prompt, title bar reachability, manual alternative, recovery and separate HUD profiles. Follow the [remaining release checks](../BETA56-READINESS.md#manual-checklist).
- [ ] Verify the public versions and destinations before release. The copy still references the Beta 55 add-on and Windows Beta 9 downloads. The conditional First Map controls describe the newer private candidate. Validate the downloads and revise the labels together when their availability is confirmed.
- [ ] Preview the listing in the actual author editor before publishing. Inspect text, mobile wrapping, image hosting, link handling and the fallback when images are disabled. The local Markdown preview substitutes text for remote-only images. Keep the GIF optional.

## Handoff and rollback

In the local worktree, `dist/site-first-map/curseforge-preview.html` opens the listing with local site links. The verified archive `dist/site-first-map/rollback-f2888d20.zip` contains the preceding website and listing. Both are ignored review artifacts. To regenerate the comparison and gallery from the website's own components, run `python scripts/render-website-comparison.py` and inspect the resulting PNG and JPG.

When publication is authorized, check the website and new image destinations first. Verify the public anchors and image from a clean browser before switching the listing. If the handoff fails, keep the previous listing or restore it first, then restore the matched website files from the archive. The proposal and original prototype remain available for comparison.
