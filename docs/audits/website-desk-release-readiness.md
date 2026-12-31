# Interactive desk release readiness · Review 6

31 December 2026 · Private website candidate based on `4cb9ebe0`

**Ready for hands-on review. Publication remains on hold.** The [desk](../../Website/desk/index.html) still has `noindex` and the [site root](../../Website/index.html) still opens Update 1. The walkthrough shows Offhand 2.1.5 Beta 56 and Windows Companion 2.1.9 Beta 11. Download links lead to the currently public builds. No changes were made to hosting, installed software, the store or the public listings.

## Changes in this review

- **Step 1.** Removed WowUp from the desk, fallback instructions and support pages. **Get on CurseForge** opens a new tab. The instructions ask the visitor to return after installing. Windows, Linux, Mac, manual ZIP and upgrade guidance remain available.
- **Progression.** A visible **How will you position WoW?** label and teal selector draw attention to **Place it myself**. The only solid gold button in the step is **Next · Manual setup**. Its label follows the selected method. People who already have the addon can advance directly. Both controls fit at 320 × 568.
- **Accessibility.** The tour’s Play and Pause buttons now use their visible text as their accessible names. Background Studio’s package labels now have a 6.56:1 contrast ratio, up from 3.22:1. The security policy link is underlined. Regression tests cover the step hierarchy, the accessible button names and the rendered Studio contrast and underline.

## Checks completed locally

- [x] **Desktop and mobile.** All 26 [desk tests](../../tests/website-desk.py) passed in each of Chromium, Firefox and WebKit, for 78 passes. Coverage includes reduced motion, touch, keyboard, history, rotation, the tour, player photos, recovery, script-free access and Studio. The desktop check retained the monitor layout across 19 sizes, five arrangements, five methods and two screen orders (950 combinations). Phones and tablets were emulated.
- [x] **Continue on PC.** The extracted preview restored all 300 valid codes at both 390 × 844 and 1440 × 900. On local HTTP, five handoffs from emulated iPhone, Pixel and iPad browsers to fresh desktop sessions in a different engine preserved chapter, method, layout and screen order after refresh. Portrait and landscape were covered. One additional WebKit run timed out before the layout picker appeared. The cause is unconfirmed. Ten consecutive emulated iPhone repeats with touch tracing opened the picker and completed the handoff.
- [x] **Copy, paste and recovery.** In separate Firefox contexts, entered an invalid code, corrected it by pasting the result of **Copy code** and **Copy link**, then opened the swapped Mac ultrawide example, decoded its image and reset. Firefox used its isolated browser clipboard. Blocking Windows clipboard access in Chromium selected the full text for manual copy. The Windows clipboard stayed unchanged. Share success, refusal and cancellation were simulated.
- [x] **Accessibility.** Checked keyboard order, focus return, the error alert, accessible names, forced colors and 200% text. Chromium browser zoom through 400% allowed the user to continue without horizontal scrolling. Axe 4.14.1 reported no violations for the selected WCAG A and AA rules in 36 desk states and 18 embedded tour and Studio states after fixes. Spoken output still needs a listener.
- [x] **External links.** Checked all 24 distinct HTTPS destinations linked from the website HTML, including the eight on the desk. Checked page titles or content, both Linux section anchors and the portable archive. Browser checks resolved the rate limits, redirects and verification pages seen on some direct requests. These were read-only checks. The downloaded program was never run.
- [x] **Package rehearsal.** Used temporary folders to rehearse a fresh Beta 56 installation and an upgrade from the published Beta 55 ZIP. Verified six TOCs in `Interface/AddOns/Offhand`, preservation of `CompanionTopology.lua` and `ForeverState.lua`, the new `CompanionWindowCoverage.lua`, the separate Companion executable and a separate Studio media folder. Candidate hashes matched the [paired build record](first-map-qa10i-r6-b11.md). The shared knowledge query for Forever 1.60.1.71619 supplied guidance only. The shared `docs/offhand-website-installation-evidence-20261127.md` notes and actual archive contents supplied the file evidence. In-game behavior remains a separate check.
- [x] **Supporting suites.** First Map, setup tour, site integrity and all four Studio suites passed. These checked 10 pages, 691 local references, 56 captures, 46 listing destinations and 96 region comparisons. The previous fixes for delayed images, adjacent chapters, landscape handoff and deferred artwork remain covered.

## Public destinations

| Destination | Result on 31 December |
| --- | --- |
| [CurseForge](https://www.curseforge.com/wow/addons/offhand) | Correct project and [Beta 55 main file](https://www.curseforge.com/wow/addons/offhand/files/10521982). The listing description still mentions Beta 54. |
| [Microsoft Store](https://apps.microsoft.com/detail/9PL4PW84Q90W) | Correct Offhand Companion product page. The installed Store version remains unverified. |
| [GitHub](https://github.com/N4UX-GIT/Offhand-DualMonitor) and [portable Beta 9](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.9) | Repository and release opened. The linked ZIP passed CRC checks and contains the executable, license and readme. |
| [Linux installation](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install) and [everyday use](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#everyday-use) | Both anchors landed on the intended headings in Edge. |
| [Discord](https://discord.gg/J2P3SM6pAY) and [Ko-fi](https://ko-fi.com/n4uxaddons) | Verified the N4UX AddOns invitation and N4UX profile. Ko-fi opened in an existing session. |

## Repeating the review

Open `dist/desk-review-6/Review.html` or extract `Offhand-desk-preview.zip` first. All 218 files passed archive and extraction checks. All 104 desk file references matched the tracked path case. The offline walkthrough passed at 320 × 568, 390 × 844 and 1440 × 900. Studio exported and re-imported a media package at the latter two sizes. The adjacent screenshots folder includes Step 1, zoom and forced colors. The ZIP is for private review only and includes a self-contained Studio. Its SHA-256 is `3eba5321ce3ae4c5fe911a2976dd3783d64a6ad67f6fdc06c7aae4c94f366d26`.

For the automated checks, run `python tests/website-desk.py --browser chromium` and repeat with `firefox` and `webkit`.

**Use Continue on PC when sharing.** An incoming handoff overrides saved choices. After applying the choices, the ordinary address bar contains only the chapter. On HTTP or HTTPS, the site generates a link. A loopback address works only on the test computer. The local file preview generates a code. In another copy use **Menu → Continue on PC → Open a setup code**.

## Remaining manual checks

### Before approving the website

- [ ] **Physical phones and PC.** Use a private HTTPS host accessible to both devices. In iOS Safari and Android Chrome, choose macOS, open the layout picker from In WoW and select a swapped ultrawide. Continue to Position. Share to your own PC and verify the game appears on the right with the correct image after refresh. Rotate the phone and repeat on Linux at Reload. Cancel sharing once, then copy instead. Check the receiving app preserves the entire fragment.
- [ ] **Native clipboard and keyboard.** In a second extracted copy paste `desk/span-preview/mac/wide/swapped` using the system clipboard. Try a typo, correct it and reset from Help. Check that the phone keyboard leaves the submit button reachable.
- [ ] **Screen readers and touch.** Use NVDA or Narrator on Windows and VoiceOver or TalkBack on a phone. Listen for the placement choice, Next, playback state, copy feedback and errors. Check focus after closing Help, the tour, Studio and a photo. Repeat with large device text.
- [ ] **Live installation.** Follow the instructions against the intended builds. Compare Windowed mode, trial and restore, Reload, confirmation and Play. Verify Studio artwork in WoW and spot-check placement on macOS and Linux.
- [ ] **Version alignment.** When the pending downloads are available, confirm the installed Store version and check the CurseForge main file, description, portable destination and published checksums against the walkthrough. Keep the public-build notice while they differ.

### At an approved release

- [ ] **Entry point and indexing.** Choose the public desk URL. Preserve the existing reference pages, old fragments and relative asset paths. Check canonical and social metadata, sitemap, crawler settings and removal of the private indexing restriction on the approved public page. Rehearse new links and old bookmarks on private staging first.
- [ ] **Production smoke test.** Once publication is separately authorized, repeat the phone handoff on the final HTTPS domain with a clean browser, check the first view and video, verify Studio download and confirm the previous site can be restored.
