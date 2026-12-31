# Interactive desk release readiness · Review 7

31 December 2026 · Review 7 at `20d40719` · Guide and map tests on `desk-review7-fix1` · [Beta 56 release rehearsal](beta56-release.md)

**Ready for hands-on review. Publication remains on hold.** The [desk](../../Website/desk/index.html) still has `noindex` and the [site root](../../Website/index.html) still opens Update 1. The walkthrough and staged links target Offhand 2.1.5 Beta 56 and Windows Companion 2.1.9 Beta 11. Verify the destinations once the releases are available. Hosting, public listings and the Store are unchanged.

The latest local run passed all 81 desk and 18 First Map browser checks,
four Studio suites and the site integrity check. The [remaining manual checks](#remaining-manual-checks)
still apply. The CurseForge description remains a separate review.

## Desktop handoff and zoom

- [x] **Windows clipboard.** In desktop Chrome, used **Copy code** and
  Ctrl+V in a second extracted preview. The recipient started on Manual,
  Portrait, game left. Removing the last character produced an alert and
  preserved the original layout. Correcting it to
  `desk/span-preview/mac/wide/swapped` restored Position, Mac, ultrawide
  and game right. Refresh preserved all choices. Help reset the layout
  and returned to Overview. The default survived another refresh.
- [x] **Desktop zoom.** At 200% Chrome zoom the guide switched to reading
  order, leaving a MAINHAND caption below the left instruction card while
  the diagram showed the game on the right. In `2b96e0ec`, reading cards
  omit the monitor captions. The diagram still follows the chosen side.
  Verified in the extracted preview at 200% and back at 100%, where the
  full monitor preview retained both captions. The new automated test
  covers a short window, a full desktop and an expanded phone preview.
- [x] **Keyboard focus.** Enter opened Help, the layout tour, a player
  photo and Studio. Focus moved to Close and Escape returned it to the
  trigger or Menu. All 24 checks passed at 1440 × 900 and 1280 × 652 in
  Chromium, Firefox and WebKit. Screen reader speech remains untested.

The private ZIP for this pass is `dist/beta56-release/Website-private-preview.zip`.
Its 221 files differ from the `ffa6247b` site only in `Website/desk/desk.css`.
Its SHA-256 is `03afa2359217b5386780572a0646d793295a92b0f9f4b8ddbdc38110f837d2d0`.
Extract it and open `Website/desk/index.html`. The production entry point
and public downloads have not changed.

## Follow-up on the guide and map

Use the follow-up build for the new guide control. The original Review 7
results below describe the earlier packages. Both sets remain private.

- [x] **Choose the guide screen before spanning.** In windowed WoW choose
  **Use Companion** and select the same side as Mainhand in Companion.
  This places the guide and its dialogs while WoW is resizing. The two
  screen orders can have identical dimensions. The new Companion file
  becomes readable on reload, so the guide cannot infer the side from the
  size alone. Skipping the choice retains the earlier fallback and title
  bar switch. The choice does not change the saved profile, HUD or viewport.
- [x] **Live guide and rollback.** On Windows Forever 1.60.1.71619 with
  portable Beta 11 and isolated settings, two of three connected displays
  formed a 5120 × 1440 window. Before any reload the guide appeared near
  x=1280 for left Mainhand and x=3840 for right Mainhand. The 20-second
  left trial returned to 2048 × 1152 and cleared the temporary choice.
  Repeated left placement after restoring the right span. A stock reload
  picked up the left Mainhand. The world can still stretch until confirmation.
  Companion again warned about low available memory. Spanning succeeded.
- [x] **Short title drags in simulation.** A drag that ends before native
  movement can leave the map at its starting point. The stock Forever
  windowed map now uses the initial grip if a native drag ends with at least
  five pixels of cursor motion and at most one pixel of map movement per
  axis at the same scale. The [regression](../../tests/forever-map-escape.lua)
  checks both directions, a normal move, tiny motion and the separate scale
  choices for Mainhand and Offhand. Automated clicks on the live span landed
  at the seam. This does not establish the cause of the original failed drag.
- [x] **Physical map dragging.** With the game on the left, the tester
  dragged the stock map by its title from the right workspace to Mainhand
  and back, then repeated with Offhand settings open. Both round trips
  worked. After settings closed, M closed and reopened the Silverpine map
  on the right. With the map open, `/reload` restored it on the right.
  With the map deliberately closed, a second `/reload` kept it closed
  and M reopened it on the right. The saved choices were 100% on Mainhand
  and Auto-Fit on the workspace. A size change at the seam is expected
  with those settings. OpenMap and controller drags remain separate.
- [x] **Automated follow-up.** The updated step and recovery text passed
  all 78 desk checks across Chromium, Firefox and WebKit. First Map passed
  on all three engines. The setup tour, site integrity and four Studio
  suites passed. All 315 Lua suites, 18 checker tests and 16 bridge tests
  passed. The installed files matched the private package.
- [x] **Fresh Forever release checks.** The [backpack and restart run](review7-forever.md)
  on fix1 passed the Baganator handoff, keep-open, explicit close
  and reopen checks. All six windows matched after normal reload,
  interruption and full restart.
- [x] **Detached chat on reload.** The [fix3 repeat](review7-chat-draw.md)
  passed both release checks. The temporary map backing prevented a chat
  flash through loading OpenMap tiles with Background Studio active.
  On fresh login, chat is visible at its saved position until the map
  opens. The [Beta 56 checklist](../BETA56-READINESS.md) tracks remaining work.
- [x] **Extracted preview.** Verified the guide text without horizontal
  overflow at 320 × 568, 390 × 844 and 1440 × 900. Repeated all 950
  desktop combinations, 60 animation destinations and crops, and 600
  setup-code restorations. Axe 4.14.1 reported no violations under the
  selected WCAG rules in 36 desk and 18 tour and Studio states. These
  were automated checks. Physical phones and spoken output remain open.
- [x] **Cleanup.** Closed Forever and the portable Companion, restored
  the previous QA10i addon, artwork, settings and Companion preferences,
  and verified all 720 protected files twice with zero differences.
  Released the shared desktop. No new HUD layout was saved in the test.

The addon ZIP SHA-256 is
`682f276c169c8b64a20d8f89b4383fdfa469fc204ce6a95871f090609d66e332`.
Use `dist/desk-review-7-retest/Review.html` or extract the adjacent
`Offhand-desk-preview.zip` (SHA-256
`0468b3fd41fe8a2a63843c2ee6c462c8a9f1ee4dd6acfe894192fde0e5cbe516`).
All 218 entries passed integrity and extraction checks. Only the desk
HTML changed inside the archive. The Beta 55 upgrade and artwork comparison
below are from the original run. This follow-up did not repeat them.

## Changes in this review

- **Combined previews.** All five choices keep the map, character and bags, and chat together. Wide screens put the map beside the two other panels. Tall screens stack the panels and shallow screens use one row. The Play buttons highlight one panel without hiding the others. Overview, mobile thumbnails and Play use the same crops.
- **Comparison.** The animated panel travels between its own position and the game. Verified both directions on both screen orders for each activity in all five layouts, 60 transitions. The selected crop and destination matched in every case.
- **Setup and recovery.** The guide explains when to check the preview and when to check the character. Help covers a guide on the opposite screen before reload and the tested way to assign the map without dragging.

## Retained from Review 6

- **Step 1.** Removed WowUp from the desk, fallback instructions and support pages. **Get on CurseForge** opens a new tab. The instructions ask the visitor to return after installing. Windows, Linux, Mac, manual ZIP and upgrade guidance remain available.
- **Progression.** A visible **How will you position WoW?** label and teal selector draw attention to **Place it myself**. The only solid gold button in the step is **Next · Manual setup**. Its label follows the selected method. People who already have the addon can advance directly. Both controls fit at 320 × 568.
- **Accessibility.** The tour’s Play and Pause buttons now use their visible text as their accessible names. Background Studio’s package labels now have a 6.56:1 contrast ratio, up from 3.22:1. The security policy link is underlined. Regression tests cover the step hierarchy, the accessible button names and the rendered Studio contrast and underline.

## Checks completed locally

- [x] **Desktop and mobile.** All 26 [desk tests](../../tests/website-desk.py) passed in each of Chromium, Firefox and WebKit, for 78 passes. Coverage includes reduced motion, touch, keyboard, history, rotation, the tour, player photos, recovery, script-free access and Studio. The desktop check retained the monitor layout across 19 sizes, five arrangements, five methods and two screen orders (950 combinations). Phones and tablets were emulated.
- [x] **Continue on PC.** The extracted preview restored all 300 valid codes at both 390 × 844 and 1440 × 900. On local HTTP, five handoffs from emulated iPhone, Pixel and iPad browsers to fresh desktop sessions in a different engine preserved chapter, method, layout and screen order after refresh. Portrait and landscape were covered. During Review 6 one additional WebKit run timed out before the layout picker appeared. The cause is unconfirmed. Ten consecutive emulated iPhone repeats with touch tracing opened the picker and completed the handoff.
- [x] **Copy, paste and recovery.** In separate Firefox contexts, entered an invalid code, corrected it by pasting the result of **Copy code** and **Copy link**, then opened the swapped Mac ultrawide example, decoded its image and reset. Firefox used its isolated browser clipboard. Blocking Windows clipboard access in Chromium selected the full text for manual copy. The Windows clipboard stayed unchanged. Share success, refusal and cancellation were simulated.
- [x] **Accessibility.** Checked keyboard order, focus return, the error alert, accessible names, forced colors and 200% text. In Review 6, Chromium browser zoom through 400% allowed the user to continue without horizontal scrolling. Axe 4.14.1 reported no violations for the selected WCAG A and AA rules in 36 desk states and 18 embedded tour and Studio states after fixes. Spoken output still needs a listener.
- [x] **External links.** In Review 6, checked all 24 distinct HTTPS destinations linked from the website HTML, including the eight on the desk. Checked page titles or content, both Linux section anchors and the portable archive. Browser checks resolved the rate limits, redirects and verification pages seen on some direct requests. These were read-only checks. The downloaded program was never run.
- [x] **Supporting suites.** First Map, setup tour, site integrity and all four Studio suites passed. These checked 10 pages, 691 local references, 56 captures, 46 listing destinations and 96 region comparisons. The previous fixes for delayed images, adjacent chapters, landscape handoff and deferred artwork remain covered.

### Windows live checks completed on 31 December

These are the original Review 7 checks. See the [follow-up](#follow-up-on-the-guide-and-map)
for the newer guide and physical map results.

The live pass used Forever 1.60.1.71619, two 2560 × 1440 displays in a three-display setup and the [First Map R6 / Beta 11 packages](first-map-qa10i-r6-b11.md). The addon ran on an existing QA character with isolated character and account settings. Only Offhand, its Studio media and Blizzard components were selected. No test addon, game movement, commerce or combat was involved.

- [x] **Identity and isolation.** The pre-test comparison detected the expected QA10i differences, including the guide, wizard and EllesmereUI bridge. Saved the original installation and artwork separately. Verified all 305 Beta 56 files and the portable Beta 11 executable against the paired record. The first launch resolved to an older installed Beta 7 Companion. Closed it, cleared the isolated preferences again and verified the executable path, version and client process before testing. The Store package was left alone.
- [x] **Fresh setup, game on the left.** The HUD backup prompt appeared automatically. Chose **Use Companion** from the standard Windowed client. The 20-second trial returned to 2048 × 1152 without confirmation. With three displays attached, used the Mainhand selector and **Span WoW Now** to place the game on display 2. Companion warned about low Windows commit capacity during testing. The manual span succeeded with Auto-span off.
- [x] **First map.** The guide first appeared on the right display. After `/reload` it moved to the selected left Mainhand. The world still covered both screens while the preview showed the intended split. **Confirm & open map** opened the map on the right. Used **Finish Without HUD Layout**, acknowledged the warning and checked the optional HUD reminder after reload. The trial did not create a new Blizzard HUD layout.
- [x] **Background Studio.** Installed the website-generated `Offhand_UserMedia` folder alongside Offhand. Under **Appearance → Background Studio** the image was ready and disabled by default. Enabled the 1024 × 384 image in its 1024 × 512 texture. The Studio recommendation filled the canvas. **Fit** showed all three slots. The artwork survived `/reload` and **Restore Window** returned the client to its original size.
- [x] **Upgrade, game on the right.** Verified the published Beta 55 archive against the release checkout and installed all 297 entries in the isolated setup. Completed the older five-step Companion guide, enabled the artwork and selected **Fit**. Closed WoW and Companion, installed Beta 56 and retained the session’s `CompanionTopology.lua`, `ForeverState.lua`, media and both saved-variable files. Kept the new `CompanionWindowCoverage.lua`. The installed package passed the compatibility gate before relaunch.
- [x] **Returning user.** Saw the Beta 56 update prompt, opened the release notes link field, dismissed it and followed the re-span reminder. The previous layout, profile and HUD reminder returned without repeating first-time setup. The left canvas used the same artwork and Fit setting. Across the scaled workspace crops, 29,440 sampled points matched before and after the fresh reload and 31,416 matched across the upgrade.
- [x] **Recovery without dragging.** The Beta 55 profile had no Offhand map position. The map opened on Mainhand and a synthetic title-bar drag did not move it. Closed the map and used `/offhand` → **Window placement → World Map → Choose opening position → Offhand workspace → Apply position**. M opened the map on Offhand and closed it to reveal the artwork. After another `/reload`, M opened it on Offhand again. Physical dragging remains a separate check.
- [x] **Cleanup and scope.** No visible Lua errors or coverage warnings appeared. The taint log predated this session. No live error counter was installed. Closed both QA processes, restored the launcher’s original tab, moved the 33 test captures out of the game folder and verified **720 of 720** original files by hash, including the previous artwork and portable and Store configs. Released the desktop reservation.

The shared knowledge query returned guidance only. The installed comparisons, actual UI and local package hashes supplied the release evidence. The provider inventory included historical changes and unverified third-party updates. This isolated pass did not exercise those providers. All 315 Lua suites and 18 compatibility checker tests passed. The Beta 56 installed and packaged comparison passed both before the fresh run and after upgrading. The [broader release checklist](../BETA56-READINESS.md) retains the physical input, other clients, third-party, gameplay and distribution checks.

## Public destinations

| Destination | Result on 31 December |
| --- | --- |
| [CurseForge](https://www.curseforge.com/wow/addons/offhand) | Correct project and [Beta 55 main file](https://www.curseforge.com/wow/addons/offhand/files/10521982). The listing description still mentions Beta 54. |
| [Microsoft Store](https://apps.microsoft.com/detail/9PL4PW84Q90W) | Correct Offhand Companion product page. The installed Store version remains unverified. |
| [GitHub](https://github.com/N4UX-GIT/Offhand-DualMonitor) and [portable Beta 9](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.9) | Repository and release opened. The linked ZIP passed CRC checks and contains the executable, license and readme. |
| [Linux installation](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install) and [everyday use](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#everyday-use) | Both anchors landed on the intended headings in Edge. |
| [Discord](https://discord.gg/J2P3SM6pAY) and [Ko-fi](https://ko-fi.com/n4uxaddons) | Verified the N4UX AddOns invitation and N4UX profile. Ko-fi opened in an existing session. |

## Repeating the review

For the updated guide use the [follow-up preview](#follow-up-on-the-guide-and-map).
To reproduce the original Review 7 results, use the archive below.

Open `dist/desk-review-7/Review.html` or extract `Offhand-desk-preview.zip` first. All 218 files passed archive and extraction checks. All 101 desk file references matched the tracked path case. The offline walkthrough passed at 320 × 568, 390 × 844 and 1440 × 900. Studio exported and re-imported a media package at the latter two sizes. The adjacent screenshots folder includes all five layouts and cropped live evidence. Desktop and phone exports were byte-identical to the live-tested Studio ZIP (`d3c4fe29a7f159574bd903dfeb6c01fefab742374efde6561882c201501111d3`). The website archive is for private review only and includes a self-contained Studio. Its SHA-256 is `e6c4ce82291d446d3ae4a174c9f524dbc23f3357af2bf1913cc5bd4ab2acef4e`.

For the automated checks, run `python tests/website-desk.py --browser chromium` and repeat with `firefox` and `webkit`.

**Use Continue on PC when sharing.** An incoming handoff overrides saved choices. After applying the choices, the ordinary address bar contains only the chapter. On HTTP or HTTPS, the site generates a link. A loopback address works only on the test computer. The local file preview generates a code. In another copy use **Menu → Continue on PC → Open a setup code**.

## Remaining manual checks

### Skipped for the Beta 56 review

The owner skipped further website testing. The three checks below remain
unverified. Earlier results refer only to the builds tested at the time.

- [ ] **Physical phones and PC.** Use a private HTTPS host accessible to both devices. In iOS Safari and Android Chrome, choose macOS, open the layout picker from In WoW and select a swapped ultrawide. Continue to Position. Share to your own PC and verify the game appears on the right with the correct image after refresh. Rotate the phone and repeat on Linux at Reload. Cancel sharing once, then copy instead. Check the receiving app preserves the entire fragment.
- [ ] **Phone keyboard.** Paste a setup code on a phone and check that the on-screen keyboard leaves the submit button reachable.
- [ ] **Screen readers and touch.** Use NVDA or Narrator on Windows and VoiceOver or TalkBack on a phone. Listen for the placement choice, Next, playback state, copy feedback and errors. Check focus after closing Help, the tour, Studio and a photo. Repeat with large device text.

### Distribution follow-up

- [ ] **Other platforms.** Verify macOS manual placement and Linux Companion on those systems. Compare the signed Windows Store app with portable Beta 11 on a clean machine and on upgrade.
- [ ] **Version alignment.** When the pending downloads are available, confirm the installed Store version and check the CurseForge main file, description, portable destination and published checksums against the walkthrough. Keep the public-build notice while they differ.

### At an approved release

- [ ] **Entry point and indexing.** Choose the public desk URL. Preserve the existing reference pages, old fragments and relative asset paths. Check canonical and social metadata, sitemap, crawler settings and removal of the private indexing restriction on the approved public page. Rehearse new links and old bookmarks on private staging first.
- [ ] **Production smoke test.** Once publication is separately authorized, repeat the phone handoff on the final HTTPS domain with a clean browser, check the first view and video, verify Studio download and confirm the previous site can be restored.
