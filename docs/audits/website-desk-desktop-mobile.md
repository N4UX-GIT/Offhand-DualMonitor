# Offhand through a first-time player’s eyes

31 December 2026 · Private website review · Desktop and mobile

**Keep the desk. Simplify the decisions inside it.** A player can see the game on one display and their everyday panels on the other before they download anything. The biggest opportunity is the transition from “I want that” to “What do I install, and which window do I touch next?”

This walkthrough started from local desk revision 2a3bf9a5. I followed a first installation, an already-installed shortcut, three placement methods, a return to one screen and a phone-to-desktop handoff. I compared the original screens with this revision. The findings combine measured browser behavior and design judgment. They do not represent interviews, conversion data or a new WoW client test.

## What I would protect

**Keep the hero and the player setups together.** At 1440 × 900 the four photos fit between pixels 790 and 879. They give the stylized desk credibility. Keep “Equip your Offhand. Dual wield your monitors.”, the single-slot header mark, the community links and the real in-game video. Keep the latter available without autoplay.

**Keep the tour optional.** The real footage answers “Does this actually work?” The illustrated tour answers “Will it fit my desk?” Label them “Watch in game · 30s” and “Explore layouts” and keep the latter’s Get Started action on the same desk. A visitor who knows what they want can use Start setup immediately.

**Keep the escape routes.** The keyboard path, reduced motion, continuous reading, reinstall instructions, optional HUD setup and return to one screen serve distinct needs. Keep them accessible as details or contextual help. Removing functionality is unnecessary.

## 1. Give Install one obvious first action

**High priority · Both screens.** I counted eight visible controls inside the Install instructions alone. The addon, Optional Companion, ZIP, platform links and Next compete for attention. The page says the app is optional, yet the default next step tells me to choose Use Companion. If I only install the required addon, that reads like a missed prerequisite.

**Proposed design.** Lead with “Install Offhand for your WoW client.” Use Get the addon as the strongest download action. Put ZIP, upgrade and portable options in one disclosure. Keep the Store and Linux icons side by side under “Want help sizing WoW?” Offer “I’ll place it myself” once. Make the current route explicit on Next, for example “Open WoW with Companion” or “Open WoW for manual setup”. Preserve FancyZones in Change method. One primary visual action at a time.

**Pass when** a new visitor can identify the one required download, choose the route without the app and reach the in-game instructions without seeing a Companion-only prompt. During private testing, flag the pending Beta 56 and Beta 11 screenshot versions before users leave for the public builds. Remove that warning once the linked releases match.

## 2. Make each instruction match the selected screen

**High priority · Desktop and mobile.** I selected Ultrawide split, swapped sides and chose manual placement. Step 3 still told me to drag WoW “across your displays.” The short manual guide already allows a region on one screen. The trial instructions also need a check. The Windows source and Linux guide both include a test-start action that the desk skips. Windows says Keep span and Linux says Keep Layout. The Linux link opens a new tab and leaves the desk on the generic Companion route.

**Proposed design.** Put a short context label just above the task, such as “In WoW”, “In Companion” or “On your desktop”. Show the selected configuration in plain language with a Change link. For a manual ultrawide, say “Resize Windowed WoW to cover both regions of your ultrawide. Keep the title bar in reach.” For two physical displays, keep the spanning instruction. Preview changes should remain local to the website.

**Show the reversible option before a permanent placement.** For Windows, try “Want a 20-second preview? Choose Test WoW Span, then Start test. Choose Keep span if it fits, or let the timer restore the window.” Give Linux its own labels and a visible link back to the Linux guide. Keep Span WoW Now available. Put the Mac manual route where a Mac user can discover it before choosing a method.

**Pass when** each route works from a fresh page, through the menu, from a player photo and after switching methods midway. Check one physical screen, a pair, stacked, three displays and the opposite game side. Validate the displayed button names against the actual build before release.

## 3. Put mobile proof and help before Next

**High priority · Phones.** At 390 × 844, the guide’s Next button ended at y=534 and its screenshot started at y=554. Windowed mode help started at y=1115. On Reload, Next ended at y=473 while Wrong screen? started at y=964. A visitor following the gold buttons can skip the examples and the first useful recovery action. At 320 × 568, even the Install Next button started below the first screen.

**Proposed design.** On phones use a short instruction, an expandable real screenshot with a descriptive caption, one relevant help link and then Next. Put “Wrong screen?” beside “Confirm your layout” and move the longer explanation into the existing drawer. Give the screenshot a tap target large enough to inspect the actual button. Keep desktop’s parallel monitors. The two layouts can share the same content.

**Pass when** someone following only Next encounters the placement cue and can recover before confirming. Check 320 and 390 pixels wide with enlarged text, keyboard focus and long translated labels. Do not force full-size illustrations or sticky controls over the text.

## 4. Let a phone visitor continue on a computer

**High priority · Cross-device.** Reloading a manual, swapped ultrawide setup kept my choices. Opening the identical Position link in a fresh browser kept the step but reverted to portrait and Companion. Those choices currently live in session storage. A shared step link can therefore give a friend the wrong directions.

**Proposed design.** Offer “Continue on PC” beside the mobile install action. Copy a short link containing only the step, placement method, layout and game side. Provide native sharing when available and a copy fallback. Read only known values, honor the explicit choices over old tab defaults and keep existing links working. Never include local paths, image data or account information. Keep the full phone guide usable as a second screen.

**Pass when** a clean desktop session opened from a phone link displays the same step, instructions and side. Invalid or retired settings load safe defaults. The user can reset everything in one action.

## 5. Make the strongest demonstrations easier to find

**Medium priority · First view.** The desktop shows all four setups. At 390 × 844 the photo row began at y=810, leaving just the top 34 pixels in view. At 320 × 568 it began at y=812. At 844 × 390 the initial jump to Overview scrolled the entire 100-pixel header above the viewport. On the phone, the 30-second video link was only 20 pixels tall.

**Proposed design.** Keep the headline, one Start setup button and a clear comparison. Try labeling Show before as “See without Offhand” with “Show Offhand” for the return. Give the video and already-installed shortcuts comfortable tap areas. Bring the first real player setup into view sooner by combining the layout label and controls into one compact row where they fit. Keep every player reachable. On a fresh landscape visit, leave the page at the top and reserve automatic jumps for explicit section links.

**Pass when** a new visitor can identify a real player photo, see the before-and-after comparison and try a similar arrangement without losing access to setup. Retain the current still alternative and avoid another looping animation.

## 6. Finish with a reason to keep playing

**Medium priority · Play.** The three activity buttons now demonstrate a real use. In the existing Explore more uses drawer, selecting Chat first still opens Bags and character. That repeats a benefit and loses the visitor’s context. The most distinctive extra example, sharing a screen with Discord or a browser, takes another click.

**Proposed design.** Keep the in-place Map, Gear & bags and Chat examples. Make the next invitation concrete, for example “Make room for Discord”. Open the existing shared-screen example directly, or open the activity the visitor selected if the action promises more detail. Keep settings, custom backgrounds, troubleshooting and restoration within reach.

**Pass when** the selected activity, preview and next action agree, and a visitor can inspect an additional capability without restarting the walkthrough.

## Changes made in this revision

**Background Studio.** The offline builder split a quoted font import at a semicolon. CSS left behind in the file swallowed the theme’s root rule. The previous browser used Times New Roman and a transparent selected tab. The fix preserves the theme, uses the desk type and colors, restores the numbered steps, improves focus visibility and gives more room to the image chooser. The privacy explanation expands in place. A narrow-screen overflow in the package details is also corrected.

**Play on desktop.** A darker game image now supports the original three-slot logo. In the 1440 × 900 portrait layout the logo spans 318 pixels of the 776-pixel Mainhand interior. It moves alongside the heading on compact monitors. Show before and See full game still reveal the original game view.

**Play on phones.** The logo sits above the headline. Follow-up actions now appear below the two screens. At 320 × 568, the previous Chat preview started at y=641. It now occupies y=402–533. The selected activity and its result fit together. The comparison controls also stay in the overview during scrolling, preventing a 44-pixel jump seen in WebKit.

## Suggested first-time sessions

Run five short sessions without explaining the controls. Ask each participant to talk through what they expect before clicking. These are proposed sessions, not completed research.

1. Give a new desktop visitor ten seconds to explain what Offhand does and what must be installed.
2. Ask a player with only the addon to finish setup without downloading the app. Note the first point where Companion appears required.
3. Ask an ultrawide user to swap the game side, preview the layout and explain how to undo it.
4. Start on a phone with a real player setup and ask the visitor to continue at a clean computer. Record every choice they must repeat.
5. Ask a returning player with the wrong game screen to recover, try a non-map use and return to one screen.

Track the first wrong turn, duplicate downloads, requests for help and time to the first useful workspace. I would prioritize the first four changes before another visual overhaul.

## Verification and limits

The local browser pass used Chromium, Firefox and WebKit with desktop, tablet and emulated phone sizes, keyboard, touch, reduced motion and enlarged text. The responsive checks covered the five desk layouts and all three Play activities. The extracted preview opened without a server. The desktop and phone-sized Chromium runs exported a local media package, checked its ZIP contents and reimported it. External installation, real-device ergonomics and new live WoW sessions were outside this website review. Nothing was published.

Project evidence includes Website/desk/index.html, Website/desk/desk.js, Website/manual-spanning.html, Companion/Source/Program.cs, Companion/Linux/README.md and scripts/New-OfflineBackgroundStudio.mjs. The first-time measurements used the previous offline preview. Play and Studio were rechecked against the corrected files.
