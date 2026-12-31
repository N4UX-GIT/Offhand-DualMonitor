# From first look to first map

31 December 2026 · **Implemented locally, pending attended review** · [Open the homepage](../Website/index.html) · [Read the listing](CURSEFORGE_DESCRIPTION.md) · [Review tests and release checks](audits/first-map-website.md)

The [original prototype](preview-first-map.html) and proposal below explain the design. The implemented homepage leads with **Equip your Offhand. Dual wield your monitors.**, the real desk, its game capture and credited player photos. The interactive example follows those images. Both public surfaces remain unchanged.

**Lead with the outcome.** A player should see a centered game on one display and the open map on the other before reading a setup instruction. Offer **Get the add-on** and **Show me how** immediately. Keep a separate **Already installed** link. Anyone who already wants Offhand should be able to start without watching a presentation.

The local concept demonstrates the two-screen route, comparison, side swap and normal scrolling. It contains no download action, analytics, desktop detection or release switch. On narrow and short screens it leaves the example at the top and lets the instructions flow. Open it in a browser from this checkout.

## What changed already

The reference is the Beta 55 link update at `716cb371`, followed by private R6 at `52fd8ee7` and this follow-up at `5344bfb7`. The public [homepage](https://www.offhandwow.com/) named Beta 55 and Windows Beta 9 in the snapshot checked. The [CurseForge description](https://www.curseforge.com/wow/addons/offhand) still named Beta 54 and Windows Beta 9 in its release paragraph. The description and the file selected by a downloader can differ. Recheck both rendered listings and destinations on release day.

| Surface | Changes in the checkout |
| --- | --- |
| [Home](../Website/index.html) | Three numbered steps. Install the required add-on, enter WoW and choose screens, then confirm and try a map. Added direct setup links, the Complete ZIP folder check, a route for existing installs, a collapsible choice of placement methods and one-screen recovery. |
| [Companion](../Website/companion.html) | Clarified the separate Windows download, first-run screen review, optional Swap screens, Identify Displays, System Status file check, reversible 20-second trial and the handoff back to WoW. The tutorial is available in Help. |
| [In-game guide](../Website/in-game-setup.html) | Backup and separate provider profiles, temporary stretching, Reload UI, conditional First Map and HUD choices, fallback for other versions, map title reachability and Reduce Motion in Appearance. This pass removed a stale replay-arrow instruction. |
| [Custom workspaces](../Website/custom-workspaces.html) | Clarified multi-workspace versus custom examples and the images’ example dimensions. The advanced editor stays off the standard route. |
| Shared tour and navigation | Existing artwork and a four-step local example on all three setup pages. Five examples cover side by side, stacked, portrait, three displays and a single ultrawide. Includes side swap, back, next, start over, keyboard status, short looping map illustration and a still alternative. Improved narrow layouts and malformed or encoded anchor handling. This pass added pause and resume to the looping step, fixed focus when Back becomes disabled and disabled motion in forced colors. |
| [CurseForge source](CURSEFORGE_DESCRIPTION.md) | The Beta 55 draft had already updated the release link, HUD-size recovery for users who tried Beta 54, provider, map, bag and chat guidance and the resize caveat. The R6 change adds a first-setup block with add-on, optional Windows, manual and FancyZones links, backup, screen review, span, reload, map and return instructions. This follow-up aligns both the lead and the detailed instructions with the actual map and HUD buttons and the older fallback. No interactive listing or new public download was deployed. |

## The proposed journey

Use one illustration of the same desk throughout. Keep the controls visibly separate from the simulated screenshots. Label each action **In WoW**, **In Companion** or **On the website**. The steps below form one story with three practical tasks.

| Moment | What to show | What the player should understand |
| --- | --- | --- |
| First five seconds | **Keep the map open. Keep playing.** One uncluttered game display and a single full-size map on the other. A before/after control briefly puts the map back over the game. Follow with one clear, anonymized real-game image. | WoW stays centered on the game screen. These are in-game panels inside one spanned game window. |
| 1 · Install | Highlight the required add-on. Show the client selector and enable it in the client the player uses. Keep the optional Windows helper secondary. | Enter the world and type `/offhand guide` if needed. Check the backup. Save other UI profiles separately. Offer an existing-install shortcut. |
| 2 · Place the window | Show **Use Companion**, Windowed mode when prompted, game side and display preview. Swap only if supported. A single brief stretch shows what spanning looks like. | Choose Mainhand. Try **Test WoW Span** for 20 seconds with Undo or timeout. Keep the trial or use **Span WoW Now**. A stretch before reload is expected. |
| 3 · Use the map | Bring the guide back onto Mainhand. Show **Reload UI**, the correct game side, then one short map move ending with the title bar reachable. | On eligible fresh Forever setups use **Confirm & open map**. **Confirm & set up HUD** skips the trial map. For other versions use **Confirm and use this layout** when shown, then the map shortcut or windowed map. Finish HUD prompts. |
| Undo or explore | Show **Restore Window** returning the window. Only now reveal bags, Character, chat and the existing [layout demo](../Website/demonstration.html) one at a time. | Restoring the window and restoring another add-on’s HUD profile are separate operations. Link directly to help. |

Keep the Windows path expanded for visitors choosing it. Manual and FancyZones users branch at placement into their own actions, including **Window is positioned**, **Confirm placement**, **Save WoW window** and calibration. Link Linux and macOS instructions before the Windows download. Keep multi-monitor variations behind **My desk is different**. Never infer a visitor’s monitor layout or guarantee an unsupported panel.

## How to build it

1. **Agree the copy and screenshots.** Start from the checked-in guide and action labels. Maintain one ordered set of actions with client and version conditions. Write separate short instructions for the standard and manual routes. A reviewer should be able to match each verb to a visible control on the target build.
2. **Prototype the outcome.** Use [this example](preview-first-map.html). Compare the current home page with the result-first version. Ask five new players what Offhand does, which download is required and how they would undo it. Aim for four correct answers out of five on each question before adding more artwork.
3. **Build the web walkthrough.** Reuse the current sprite, colors, relative landmarks and layout calculations in `setup-tour.js` and `setup-tour.css`. Render the headings, actions and links as HTML first. Use one sticky figure beside short sections on wide screens. An IntersectionObserver or equivalent section calculation chooses a discrete scene. Preserve ordinary scrolling, anchors, keyboard navigation, browser back and skip links. Keep the existing step buttons synchronized. Never capture the wheel or force a wait.
4. **Keep motion instructional.** Animate the map transfer or the window edge once per intentional step for about half a second. Use transform and opacity, reserve space for images and keep the final state visible. Avoid pointer chases, repeated backdrop motion and a full-screen video download. A short, muted real capture belongs behind an explicit Play button. Provide text alternatives and captions. Use a static result in reduced motion and forced colors. Keep a pause control for any ongoing loop. See [W3C guidance](https://www.w3.org/WAI/WCAG22/Understanding/pause-stop-hide.html).
5. **Adapt to CurseForge.** Use one compact before/after graphic with meaningful alt text, a sentence about the result, the three steps in readable text and one link into the walkthrough. Keep the required add-on, optional helper, manual route, client limitations and recovery visible. Use the gallery for actual screenshots. Try a single short animation only after verifying the author editor and rendered page, with a legible first and last frame. Prefer a static image when playback cannot be controlled. Follow the [author guide](https://support.curseforge.com/support/solutions/articles/9000199552-project-submission-guide-and-tips). Keep the listing useful with images blocked.
6. **Prove it and roll out separately.** Test a first install and an upgrade, text-only use, keyboard, screen reader, zoom, physical phone, slow load, left/right, stacked and ultrawide examples. Require a working first screen before JavaScript and no lateral page scroll at 320 CSS pixels. Have participants start with the listing and reach a usable map without verbal coaching. Track wrong download choices, time to the first usable map, failed handoffs and undo success. Page clicks alone cannot establish in-game completion. Use observed sessions and existing consented measurement only. Keep the current three-step guide as the rollback page.

The normal build work can be done directly with Sol Medium. Each step depends on the preceding check. Release the revised copy only after testing the downloads it names. Keep a single release record for both surfaces, verify anchors against the deployed site and preview the CurseForge rendering before any public change.

## Suggested opening for CurseForge

**Keep the map open. Keep playing.**

Offhand keeps your world and HUD on the screen you play on. Move your map, bags and supported panels onto another screen, all inside WoW.

1. Install the add-on, enter the world and type `/offhand guide`.
2. Check your backup and choose how to place the window. Windows Companion is optional.
3. Follow the guide to reload, check your game screen and try your map.

**See the setup** · **Set up manually** · **Return to one screen**

Link these to the tested homepage anchor, manual setup and recovery page when approved. Maintain the detailed compatibility and troubleshooting sections below the short opening.
