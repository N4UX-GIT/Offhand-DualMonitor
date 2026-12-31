# Interactive desk release readiness · Review 5

31 December 2026 · Private website candidate based on `a4356bf9`

**Ready for final device review. Keep publication on hold.** The desk remains a private candidate at [Website/desk/index.html](../../Website/desk/index.html) with `noindex`. The [site root](../../Website/index.html) still opens Update 1. The screenshots and walkthroughs target Offhand 2.1.5 Beta 56 and Windows Companion 2.1.9 Beta 11. The downloads still point to public releases. No hosting, addon, Companion, listing or store changes were made.

## Fixed in this review

| Finding | Change and verification |
| --- | --- |
| A new macOS or Linux session could show the right text with a blank example. Starting on another route first hid the problem. | Image loading now follows the same content group as the visible instructions. Cold arrivals via HTTP check the exact decoded image for Position and Reload on desktop and phone. |
| In landscape or with large text, going back to Menu to share a step could send Overview. | Additional Continue on PC buttons appear when the header scrolls away. Each shares its own chapter. Checked all five steps at 844 × 390 and at 200% text on phone and desktop. |
| A visible help link at the bottom of a phone could belong to the next step. Closing the dialog and sharing then sent the preceding step. | A deliberate tap sets the chapter for help and handoff. Reproduced in Firefox and Chromium. The regression opens the trial near the bottom edge, follows Restore, closes it and checks the shared Position code. A separate Firefox repeat passed 24 times at each of two sizes. |
| On a 3× phone the small header mark requested a 1.65 MB original, and the final artwork loaded during Overview. | Reused the 80-pixel icon and deferred the three-slot illustration. For 390 × 844 at 3×, initial local asset bytes fell from 3,744,099 to 1,449,178. The hero and player photos remain available immediately. This measures file sizes. Transfer times depend on the connection and cache. |

## Continue on PC

The handoff contains the step, method, layout and screen order. A link opened in a fresh context takes priority over saved choices. The browser then shows the ordinary chapter address. **Use Continue on PC to share choices again** because copying the ordinary address bar link only sends the chapter.

- A site served over HTTP or HTTPS provides a link. A loopback URL works within the test computer only. For a real phone and PC, use a private HTTPS host reachable by both devices.
- Opening the extracted preview as a local file provides a setup code. In a second copy, use **Menu → Continue on PC → Open a setup code**. For example, `desk/span-preview/mac/wide/swapped` should open macOS placement on one ultrawide with the game on the right.
- The automated pass covered malformed values, stored preferences, reset, refresh, query removal, blocked clipboard, native-share cancellation and refusal. Successful clipboard and share calls used test doubles. No setup was sent to another person or service.

## Evidence

The final run passed 26 checks per browser, 78 in total across Chromium, Firefox and WebKit. Phone and tablet tests used browser emulation. The initial Firefox run exposed the help and handoff issue above. The final runs include a regression for it.

- The [desk tests](../../tests/website-desk.py) cover keyboard navigation, touch, history, focus, 200% text, reduced motion, continuous reading, script-free fallback, the tour, media, platform-specific help and Studio. Run `python tests/website-desk.py --browser chromium` and repeat with `firefox` and `webkit`.
- In a separate local HTTP pass, emulated iPhone, Pixel and iPad senders opened links in clean desktop contexts using another engine. All five routes preserved chapter, method, layout and side after reload. Both phone orientations were included. The browser automation transferred the exact generated URL between contexts. With a simulated clipboard denial, four phone sizes selected the complete link for manual copying and accepted a pasted link.
- The extracted preview restored 300 valid setup codes at each of 390 × 844 and 1440 × 900. The desktop geometry pass covered 19 sizes, five arrangements, five methods and two screen orders. No monitor content overflowed in those 950 combinations.
- Axe 4.14.1 reported no violations in the selected WCAG A and AA checks across 36 desk states. Embedded tools and a real screen reader still need human review. The existing first-map, setup-tour, integrity and four Studio suites passed, including 691 local references, 56 captures, 46 listing destinations and 96 region comparisons.
- The local review folder `dist/desk-review-5/` contains a ZIP with 218 files with an offline build of Studio. All entries passed CRC and extraction checks. The walkthrough ran at 320 × 568, 390 × 844 and 1440 × 900. Studio exported and re-imported a media package at the last two sizes. All 104 desk file references matched the case of the tracked paths. The adjacent screenshots folder includes desktop and mobile views plus the Linux screenshot before and after the fix. The ZIP is for private review. Its SHA-256 is `b2dcb10bb647368af29d51a253e21dc945c461b083813df5c449c48808b13b47`. Use the source site for release.
- The [CurseForge listing](https://www.curseforge.com/wow/addons/offhand) identified Beta 55 as the latest file while its description still named Beta 54. The [Microsoft Store](https://apps.microsoft.com/detail/9PL4PW84Q90W) returned the expected product page. The [portable Beta 9 release](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.9) and its ZIP endpoint responded. The [Linux guide](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/main/Companion/Linux/README.md) includes both linked headings. Automated checks could not confirm the Discord invitation or Ko-fi destination.

## Remaining manual checks

### Before approving the website

- [ ] **Phone to PC.** On real iOS Safari and Android Chrome, try both orientations. Select a swapped ultrawide, open Position, use Share or Copy and open the result on a different PC. Check the right-hand game side and image after refresh. Repeat with Linux on Reload. Cancel sharing once, then copy instead. Check the receiving app preserves the complete fragment.
- [ ] **Offline fallback.** Paste a code into a second extracted copy using a real clipboard. Check the keyboard leaves the input and submit button reachable. Paste an invalid code, correct it, then reset from Help.
- [ ] **Accessibility and interaction.** Use a screen reader and keyboard to complete setup, enter and leave the tour, hear copy feedback and return from help. Try 200% browser zoom, reduced motion and large phone text. Check focus, scrolling, tap targets and the photo gallery.
- [ ] **Real installations.** Follow a fresh addon-only setup and an upgrade. Compare Windowed mode, trial and restore, Reload, confirmation and Play to the intended addon and Companion builds. Spot-check the Linux and Mac guidance on those systems. Install a generated Studio package and verify it in WoW.
- [ ] **Links and release versions.** Open the Store, CurseForge, portable ZIP, Linux instructions, Discord and Ko-fi in normal browsers. Check file names, installed versions and listing copy. Update the release text and portable destination when the intended releases are available. Retain an accurate warning while the screenshots are ahead of the downloads.

### At an approved release

- [ ] **Entry point and indexing.** Choose the public desk URL. Preserve the existing reference pages, old fragments and relative asset paths. Check canonical and social metadata, sitemap, crawler settings and removal of the private indexing restriction on the approved public page. Rehearse new links and old bookmarks on private staging first.
- [ ] **Production smoke test.** Once publication is separately authorized, repeat the phone handoff on the final HTTPS domain with a clean browser, check the first view and video, verify Studio download and confirm the previous site can be restored.
