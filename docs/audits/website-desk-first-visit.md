# Offhand · First visit audit

31 December 2026 · Private desk build `039398f6` · Expert walkthrough and browser tests

**Keep the desk. Put every required action before Continue on Mainhand.** Offhand’s best explanation is the moment the map moves off the world and the game stays centered. The current guide asks people to piece together the next action from two displays. On a phone the second display can be a full screen below the button that skips it.

## What works

- Keep **Equip your Offhand. Dual-Wield Your Monitors.**, the real game capture and the credited desks. The game and the artwork are easy to tell apart. The desk is an effective way to teach the two screen names.
- Keep all five arrangements, side swapping, the original tour and the real recording. They answer different questions about fit, how it works and whether it works in game.
- Keep the quick route for existing installs, direct community links and the menu. In-place help, screenshots, the gallery, recovery and closing the video all preserve the visitor’s place on the tested path.
- Keep manual placement and FancyZones fully supported. The issue is when those choices appear and which controls are visible when someone moves on.

## Fix before replacing the homepage

### 1 · The next button can skip the work

**Observed.** In Chromium, a 390 × 844 viewport showed **Guide open** between y=406 and 449. **Use Companion** started at 900 and the instruction containing **Set to Windowed** at 939. Pressing the button advanced directly to Position. The issue also affects keyboard order on desktop. After following Start setup, Tab reached Get the addon, Installed and the ZIP link before reaching the method selector or Get Companion.

| Stop | Evidence at 375 × 667, measured from the top of the viewport | Suggested change |
| --- | --- | --- |
| Install | Installed at 361. The method selector started at 696 and Get Companion at 814. | Keep “only required download” attached to the addon. Label the **app** optional. Make window placement an explicit task. |
| In WoW | Guide open at 404. The placement method began at 899. | Put the command, backup, chosen method and Windowed instruction in the reading and focus order before Next. |
| Position | On the manual route, Window in place at 349. The instruction to select Window is positioned in WoW began at 796. | Put the in-game acknowledgment beside the placement instructions. Include the equivalent FancyZones action. |
| Reload | Try the map at 374. The alternative confirmation instructions started at 821. | Branch by the actual button offered. Keep both options within the primary instructions. |

**Design rule.** Mainhand tells the player what to do. Offhand shows the expected result, a screenshot that enlarges, and optional help. A person reading only Mainhand must be able to finish. Use the same HTML order for screen readers and phones. Let longer content scroll. Never force the visitor to read every tip, start a timer or prove that they installed something.

**Acceptance.** At 320 × 675, 375 × 667, 390 × 844 and 1440 × 900, follow each placement method with the secondary content ignored. All required actions must precede the next link. Repeat with Tab and Enter.

### 2 · The preview can lose or skip a step

**Observed.** On Chromium, Firefox and WebKit at both 1366 × 720 and 1366 × 900, Page Down twice produced **Overview → Install → Position**. The In WoW chapter containing `/offhand guide` never became active. Desktop chapters are spaced 64% of the viewport height apart and only the selected chapter is visible. One page of scroll can cross two of those positions.

| Reproduction | Observed result |
| --- | --- |
| From In WoW, use the down arrow or a 600 px wheel scroll to Position | Position is displayed while the address still ends in `#start-in-wow`. After the wheel gesture, browser Back returned to Install in all three engines. |
| Select FancyZones, ultrawide and reversed sides. Use the guide links to reach Position. Refresh. | Chromium and WebKit returned to Windows Companion and portrait. Firefox retained the two select values. All three lost the side swap. |
| Choose Show before, then select the Offhand home logo | In all three engines the before state remained and the headline and Start setup stayed hidden. |

**Change.** Keep ordinary scrolling and the stationary desk. Prefer real, scrollable instructions in document order with a sticky illustration. If the full-screen treatment stays, use enough space for a normal Page Down and include a continuously readable guide. Use one navigation function for chapter links, the pager and scrolling. Give explicit navigation history entries. Update the visible fragment with replaceState for passive scrolling. Let Back and Forward restore the intended step. Keep method, layout and side for this tab with a visible Reset. An explicit incoming link should win over remembered position. Restore the normal view when Home is chosen, even if Overview is already active.

**Acceptance.** Both Page Down sequences must include In WoW. Refresh on Position must preserve all three choices. Home always exposes Start setup. The experience must continue with storage blocked. Avoid wheel interception or automatic progression.

### 3 · The linked build can show a different confirmation

At review time the [public homepage](https://www.offhandwow.com/) named Beta 55. The [CurseForge project](https://www.curseforge.com/wow/addons/offhand) showed Beta 55 as its main file and Beta 54 in its description. Those are separate surfaces. The [Beta 55 release](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.5-beta.55) is distinct from this private candidate.

**Observed in source.** The public Beta 55 English strings include **Confirm and use this layout**. The private candidate provides **Confirm & open map** and **Confirm & set up HUD** only in eligible setups. The desk correctly qualifies this but visually promotes the newer path. Even on the candidate, eligibility depends on the client, current placement, map ownership and readiness.

**Change.** Make the visible button the decision point. Suggested wording follows.

> Choose Reload UI and check that your character is centered on your game screen.
>
> **See Confirm & open map?** Select it to try the map now. You can choose Confirm & set up HUD to finish your HUD first.
>
> **See Confirm and use this layout?** Select it, finish the guide and open your windowed map. If offered, choose Open map on Offhand.

Keep the manual and FancyZones confirmation, Save WoW window and calibration steps separate. Do not require a new player to identify a build number. Before launch align the listing, actual main file, website, Store and portable links. The private review did not download or certify public binaries.

### 4 · Old setup links need explicit destinations

If this becomes the homepage, existing links must still work. The [listing draft](../CURSEFORGE_DESCRIPTION.md) sends visitors to `/#setup`. Directly opening the prototype at `#setup` gave Overview. The current public homepage still has its own target. This is a migration risk.

| Incoming fragment | Local desk result | Expected destination |
| --- | --- | --- |
| `#setup` | No target | Install chapter |
| `#install-addon`, `#start-in-wow` | Correct chapters | Keep |
| `#player-setups` | Shelf on Overview | Keep and reveal the shelf on short screens |
| `#placement-method` | No target | Placement choices |
| `#features`, `#faq` | No targets | Open the relevant section or help panel |
| `#restore-window` | Play, with recovery closed | Open the recovery instructions directly |

Keep every existing full-length guide address. Some desk links still point back to the original homepage for features, compatible clients and FAQs. Retain that reference content at a stable address if the root changes. Exercise links from the listing and shared bookmarks against a staged site, including direct entry without history.

## A shorter path through the same features

Keep the current six visual scenes. Group the five setup actions under **Install → Place WoW → Check your map**. These are navigation labels, not a second progress bar. Show an action and its expected result together. The suggested copy assumes the recommended Windows route. Replace the relevant instructions as soon as a different method is chosen.

| Current scene | Suggested primary content | Offhand can show |
| --- | --- | --- |
| Overview | **Equip your Offhand. Dual-Wield Your Monitors.** Keep WoW centered while your map, bags and chat stay open beside it. One game window. One required addon. | Actual map, a clear Before / With Offhand control and a short “Preview only” label. |
| Install | Install Offhand for the WoW client you play. **Get the addon**. On Windows, **Get Companion** if you want the app to place the window. **Place it myself** exposes Manual and FancyZones. | The selected arrangement and a concise explanation of what the optional app does. |
| In WoW | Enable Offhand, enter the world and type `/offhand guide` if needed. Check your backup and save other UI profiles. Choose **Use Companion** and **Set to Windowed** when prompted. | Zoomable guide image. If offered, follow Start setup and Place WoW. Link to the standard Windowed setting if the client blocks the button. |
| Position | Open Companion. Check the WoW window and select your game display as **Mainhand**. Choose **Span WoW Now**. The temporary stretch should clear after reload. | Display diagram, **Identify Displays**, optional 20-second test and how to undo. |
| Reload | Choose **Reload UI**. Confirm using the button you see. Follow HUD prompts when offered. | Correct and incorrect screen placement side by side with “Wrong screen?” help. |
| Play | Open your map. Can you still see your character centered, reach the map title and keep the map open? **Yes, show me more** or **Fix my setup**. | The matching real capture, a route to Restore Window and the next useful feature. |

Put backup and third-party profile advice before changing the window. Keep a visible **Change method** on the main path for existing installs. In the in-game guide, explain **Other setup methods** when offered. For manual or FancyZones, select the matching method, use standard Windowed mode, position WoW and choose **Window is positioned** before reload.

Use one primary website button per step, with labels such as **Next · Open WoW** and **Next · Reload UI**. The website can show instructions and previews. It cannot inspect the player's installation, apply the monitor arrangement or verify the map.

## Show what makes Offhand useful

**Start with the difference.** At 1440 × 900, 25 clickable or selectable controls had a hit-testable center on the opening screen. At 390 × 844 there were 21. This includes the header, community links, gallery and layout controls. These are available actions, not measured confusion. Preserve the brand, direct links, real desk and credited photographs. Give **Start setup** the strongest visual emphasis, keep **Play tour** available and place the real 30-second recording alongside it as a lighter link.

1. **Compare the world with and without a map.** The current comparison removes the headline and both primary actions. Keep a stable primary action or a clear exit. Keep the whole window visible and move only the map. On phones, enable comparison on the compact preview. Preserve manual control, static reduced-motion endpoints and the full-game view.
2. **Let a real desk lead into the example.** Add **Try this arrangement** in the photo viewer. Map the original desk to portrait, Spada to stacked with the game above, Lodenk to stacked with the game below and Kaylani to the nearest three-display example. Label approximations. Keep the credit and original photo. The full tour should still be available from the first screen.
3. **Show a use case beyond maps.** After the first success, offer **Bags and character**, **Chat** and **Leave room for Discord**. Use existing captures or panel crops and the shared-monitor example. Each choice updates the desk with one short benefit and one optional setup link. Explain that leaving desktop space uses a custom area. Keep advanced settings, profiles and Background Studio behind expansion.
4. **Make reversibility visible early.** Near placement, offer “Want to try it first?” Expand to **Test WoW Span → Keep span** or wait 20 seconds to undo. Explain that **Restore Window** reverses window placement. Check HUD layouts and separate profiles independently. One-screen recovery should be available from any setup step.

Prioritize the comparison and photo-to-layout connection over additional animation. The existing motion already communicates placement. There is no evidence from this walkthrough that extra motion would improve setup success.

## Accessibility and loading

- **Text enlargement.** A 200% root-font stress test at 1280 × 720 produced 448 CSS pixels of horizontal overflow and put the CurseForge control beyond the right edge. At 390 × 844 the sticky header grew to 340 pixels. Collapse by available space and allow the header to stop sticking when text grows. Check browser zoom and OS text settings separately. This was a CSS stress test. [W3C text resizing guidance](https://www.w3.org/WAI/WCAG22/Understanding/resize-text.html).
- **Names and focus.** An axe-core 4.14.1 scan of 18 Chromium page and dialog states reported one recurring issue. The accessible name “Offhand home” replaces visible brand text. Preserve the visible words in the accessible name and verify speech activation. Keep focus in the order of the required actions and announce the current step after deliberate navigation. Keep passive scrolling quiet. [Label in Name](https://www.w3.org/WAI/WCAG22/Understanding/label-in-name.html) and [Focus Order](https://www.w3.org/WAI/WCAG22/Understanding/focus-order.html).
- **First load.** Chromium requested 19 distinct local files totalling 4,522,926 bytes at each of four tested sizes. The 1023 × 1023 header icon accounts for 1,647,665 bytes, about 36%. Supply a small favicon and suitable 1× and 2× header assets. Load the later guide screenshots and 30-second video poster when needed. The icon, banner, poster and four later setup images total 3,109,381 bytes. That is the size to investigate, not a guaranteed saving. Keep the high-priority game capture and credited photos. Verify actual transfer, caching and rendering in a throttled staged browser.
- **Without scripts.** The standard written route remains available. The method selector is hidden and the complete guide link is at the bottom. Put the static alternatives link near the required download for people without the interactive guide.

## Release order and acceptance

| Order | Scope | Check before moving on |
| --- | --- | --- |
| 1 | Fix the required instruction order, optional-app wording, visible confirmation branches and arrival links. | Complete Windows, Manual and FancyZones with only the main instructions. Exercise an existing install, a ZIP upgrade and the fallback confirmation. |
| 2 | Make step navigation reversible and resilient to refresh. Resolve enlarged-text overflow and the brand label. | Verify keyboard, scroll, fragment, history, refresh, reduced motion, constrained height, real zoom and a screen reader. Preserve the chosen method when returning from downloads. |
| 3 | Strengthen the comparison, connect each photo to a layout and show the first-map success check. Optimize media. | Verify a phone and desktop, correct credits, all five arrangements, screenshot enlargement and recovery. Measure initial requests and ensure the video remains opt-in. |
| 4 | Test first-time comprehension before adding more showcases. | Observe the tasks below, correct repeated wrong turns, then compare with the original desk. Public downloads and the listing must agree before any rollout. |

### Five first-time sessions

Use a clean profile and a test installation. Ask five people who have never used Offhand to start at the listing or homepage. Include a person using a phone for instructions, a player with vertically stacked screens and someone who prefers no desktop helper. Give the goal “Keep your map open beside your game, then show me how you would go back.” Avoid naming the controls or directing them to the secondary screen.

1. After five seconds, ask what Offhand does, which component is required and whether the preview changes their desktop.
2. Observe the download choice, how they find the game guide, placement, reload and which confirmation they recognize. Record the first wrong turn, requests for help and time to a reachable map with the character centered. Track download time separately.
3. Interrupt the session once after method selection. Ask them to return to their place and finish. Ask them to demonstrate another use case and restore one screen.
4. For this small pilot, aim for at least four of five to independently identify the required addon and reach a usable map. Everyone should be able to find recovery. Investigate every lost profile, unrecoverable layout or repeated missed instruction. Five people provide directional evidence, not a population conversion estimate.

## Scope and evidence

Reviewed [the desk](../../Website/desk/index.html) at `039398f6`, the [prior homepage](../../Website/index.html), supporting guides, the existing tour and the public landing pages. The latest [desk test suite](../../tests/website-desk.py) passed in Playwright Chromium, Firefox and WebKit. Static checks passed on 10 original pages, 622 local references and 46 listing destinations. These checks confirm their tested paths. The additional sequences above exercise gaps in that coverage.

Additional local checks used real browser interactions on the local files, blocked remote requests, simulated phone viewports, keyboard traversal, image and navigation inspection, direct anchors, refresh, accessibility scans and script-free fallback. The loading figure sums the sizes of unique files requested in a cold Chromium page. It is not a measurement of production traffic. No participant interviews, physical device tests, new game session, screen-reader session, live download installation or conversion measurements were performed.

The shared WoW knowledge query for Forever 1.60.1.71619 returned no exact setup walkthrough. The installation, Windowed-mode and launch notes in `docs/offhand-website-installation-evidence-20261127.md` were checked against project material. The active decisions are in [UI/Onboarding.lua](../../UI/Onboarding.lua), [Core/ExpandedMap.lua](../../Core/ExpandedMap.lua) and [the English labels](../../Locales/enUS.lua). Source checks also used the local tags `v2.1.5-beta.55` and `v2.1.9-beta.9`, including the 20-second trial and restore controls in Companion. These are source comparisons, distinct from [previous live QA](first-map-qa10i-r6-b11.md).

Website code, add-on, Companion, listing and releases are unchanged. Nothing was published.
