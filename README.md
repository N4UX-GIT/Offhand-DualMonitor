<div align="center">
  <img src="https://raw.githubusercontent.com/N4UX-GIT/Offhand-DualMonitor/main/Website/assets/offhand-banner.png" alt="Offhand Logo" width="100%">
  
  # Offhand: Multi-Monitor Setup for World of Warcraft
  
  **Equip your Offhand. Dual wield your monitors.**
  
  Playing WoW stretched across two monitors usually sucks: your character is split by the bezel, and your UI is a mess. Offhand fixes this. It keeps your game centered on your **Mainhand Monitor**, and turns your second screen into a dedicated **Offhand Monitor** for your map, bags, and bulky interface panels.
  
  [![Download on CurseForge](https://img.shields.io/badge/CurseForge-Download-f56e0f?style=for-the-badge&logo=curseforge)](https://www.curseforge.com/wow/addons/offhand)
  [![Get Offhand Companion from Microsoft Store](https://img.shields.io/badge/Get_it_from-Microsoft_Store-0078D4?style=for-the-badge&logo=microsoft)](https://apps.microsoft.com/detail/9PL4PW84Q90W)
  [![Portable, Linux, and manual options](https://img.shields.io/badge/Companion-Portable_%26_manual_options-181717?style=for-the-badge&logo=github)](https://offhandwow.com/companion.html)
</div>

Open **Place addon windows > Find Addon Windows** to find eligible addon windows on Retail, Classic, and Forever. You can place a fixed alert on either screen or use **Remember a Window** to save a movable window on Offhand. Type `/offhand whatsnew` for the in-game guide. [Changelog](CHANGELOG.md)

## Contributor map

| Working on | Start here |
| --- | --- |
| Addon behavior or settings | [Core](Core/) contains the runtime, [UI](UI/) contains the settings and setup screens, and [Locales](Locales/) contains player-facing text. |
| Support for another addon | Read the [bridge guide](docs/BRIDGES.md), then find the addon's folder in [Bridges](Bridges/). |
| Windows Companion | Start with the [Companion guide](Companion/README.md) and [native source](Companion/Source/). |
| Website and setup guides | Edit the pages in [Website](Website/) and check their links with the [website integrity test](tests/website-integrity.mjs). |
| Testing or releases | Use the [documentation index](docs/README.md) for regression checks, QA evidence and packaging. For the files shipped in a particular version, see [GitHub Releases](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases). |

---

## 🚀 Features

*   **True Dual-Monitor Support:** No more UI elements split down the middle of your screens. The game stays focused on your main monitor, while your bulky UI panels are routed to your second screen.
*   **Persistent Panels:** Keep your world map, bags, and character sheet open on your second screen without cluttering your game view. They stay open even while you're moving around.
*   **Mix & Match Monitors:** Got a 4K main screen and a 1080p vertical monitor on the side? Offhand handles asymmetrical layouts, mixed resolutions, and different refresh rates naturally.
*   **Hide the Bezel:** Offhand calculates the physical plastic gap between your monitors so the game world flows behind it instead of warping. Streaming? The included OBS guide shows you how to broadcast a clean, gap-free feed.
*   **Optional Companion App:** A small, open-source setup utility that removes the Windows title bar and applies exact display geometry. The span remains after the Companion exits; background monitoring, automatic spanning, hotplug recovery, and the legacy Forever recovery bridge are optional services.
*   **Custom Canvas Backgrounds:** The website's Background Studio converts a PNG, JPEG, or WebP locally in the browser and produces a separate, code-free `Offhand_UserMedia` addon. Offhand reads validated declarative metadata without loading executable media-addon code and safely falls back to the selected theme if the package is absent or invalid.
*   **Reliable Camera Input:** While spanned, Offhand enables WoW's raw mouse input so repeated right-button camera movement cannot exhaust the hidden cursor against a mixed-height window edge. The player's previous setting is restored outside the span.

---

## 🛠️ Installation & Setup

**First setup** · [Get the addon](https://www.curseforge.com/wow/addons/offhand) · [Optional Windows Companion](https://offhandwow.com/companion.html#install) · [Manual and FancyZones](https://offhandwow.com/manual-spanning.html)

Enable the addon and enter the world. Open `/offhand guide` if needed.
Check the backup and save other UI profiles separately. Choose **Use Companion**
on Windows. When prompted, review your screens in Companion. Use **Swap screens**
if available or choose Mainhand. Click **Span WoW Now**. Back in WoW, click
**Reload UI** and check Mainhand. Choose **Confirm & open map** or **Confirm & set up HUD**
if offered. Otherwise choose **Confirm and use this layout**. Follow any HUD prompts.
You can also move your windowed map by its title bar. [Return to one screen](https://offhandwow.com/support-uninstall.html).

Before spanning, save a copy of your Blizzard Edit Mode layout and back up your
UI addon profiles. The larger UI canvas can shift custom interfaces, including
Ellesmere and Naowh setups, so some panels may need repositioning.

1.  **Install the Addon:** Download the addon from [CurseForge](https://www.curseforge.com/wow/addons/offhand) or install it via your preferred addon manager. For a manual ZIP install, extract the `Offhand` folder into `Interface/AddOns`. The main addon’s TOC files must be directly inside `Interface/AddOns/Offhand`; `Interface/AddOns/Offhand/Offhand/Offhand_Forever.toc` is one folder too deep.
2.  **Choose a spanning method:** On Windows, we recommend the [Microsoft Store Companion](https://apps.microsoft.com/detail/9PL4PW84Q90W) for exact monitor geometry and borderless placement, especially with mixed resolutions or stacked displays. The [manual/FancyZones guide](https://offhandwow.com/manual-spanning.html) remains available without an Offhand executable. For the published portable download, extract the [Companion 2.1.9-beta.9 ZIP](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/v2.1.9-beta.9/Offhand-Companion-v2.1.9-beta.9.zip) outside the WoW installation. After **Span WoW Now** succeeds, you may select **Exit Companion**; the current WoW window remains spanned. Leave it running only when you want automatic spanning, display-disconnect recovery, topology-file repair, or the Forever compatibility bridge. Review [SECURITY.md](SECURITY.md) before choosing an executable path.

[Linux Companion packages](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install) are available for testing. Linux by Abysmal Kabal. Join the [Offhand Discord](https://discord.gg/J2P3SM6pAY) for Linux feedback and experimental macOS builds. The portable ZIP in this release contains the Windows application. For its experimental Wine path, read [Companion/Linux.md](Companion/Linux.md).
When used under Wine, the Companion must be launched as the same user, in WoW's exact `WINEPREFIX`,
and with the same Wine/Proton runner version as Battle.net/WoW. The Linux guide
includes a Lutris pre-launch example and addon extraction troubleshooting.

### Separate layouts for one and two screens on Retail and Forever

For first setup, save your HUD on one screen and start the guide. Span WoW
when prompted, confirm placement and choose **Create Mainhand HUD Layout**.
If Offhand can read both layouts and your library is empty, it saves and
links **One screen** and **Two screens** automatically. On Retail, use a
keyboard and mouse.

After **Restore Window** or **Span WoW Now**, confirm **Apply** in WoW and
reload if prompted before editing. Already set up? In **Edit Mode > Layout >
Offhand Layouts**, use **Save as new** for each setup. Under **Manage layouts**,
link each copy to its screen setup and optionally a panel preset.

Blizzard layouts stay in place. Import is optional and works with all five
character slots full. Applying the first copy needs a free character slot.
Offhand reuses that slot for other copies with the same input style.
DefaultUI++ and ElvUI manage their own profiles.
See the [layout guide](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/main/docs/EDIT-MODE-LIBRARY.md).

### Wrath 3.3.5a on Windows

The published Companion supports Conquest of Azeroth (`Ascension.exe`).
The Warmane test build also recognizes the original Wrath `Wow.exe` with
Windows file version `3.3.5.12340`. Use the paired test addon and Companion
for Warmane. Select the running client, choose your displays and Mainhand,
click **Span WoW Now**, then type `/reload` in game. A live Warmane run is
pending. [Wrath setup, restore and test results](docs/WOTLK-335A-TESTING.md)

> [!IMPORTANT]
> **Verify the Companion before running it.** Official GitHub releases include SHA-256 checksums. Releases built by GitHub Actions may additionally provide a build-provenance attestation; check the individual release notes rather than assuming one exists. Prefer `Offhand-Companion.zip`. An unsigned EXE may still produce a Windows SmartScreen reputation warning; never bypass any warning for a file obtained from an unofficial source. Follow the verification steps and warning guide in [SECURITY.md](SECURITY.md).

3.  **Use standard Windowed mode.** In WoW's Graphics settings, select **Windowed** under Display Mode and apply it. **Windowed (Fullscreen)** can stretch a one-monitor image across the span and make both text and scenery look blurry. In Windows Display Settings, align the monitor rectangles with their physical positions to keep the whole canvas reachable. [Blurry text and scenery after spanning](https://offhandwow.com/support-windowed.html#blurry-span)
4.  **Choose displays and span:** In Companion, select exactly two displays (on three or more screens, Companion pre-selects two displays cleanly on a fresh setup) and choose the **Mainhand (game)** display. The other becomes the workspace. Use **Identify Displays** if the Windows display numbers are unclear. For one 32:9/32:10 screen, select only it and explicitly enable **Single-display 32:9 split**. Automatic spanning is disabled by default; launch WoW and click **Span WoW Now** after it starts. Before reloading, you can choose **Check display clarity** in WoW's placement guide. The outline should be square and both striped patches should show equally fine lines.
5.  **Confirm placement in WoW:** With Companion, click **Reload UI** after spanning. Type `/reload` in chat if prompted. On return, check Mainhand. On a fresh Forever setup, choose **Confirm & open map** or **Confirm & set up HUD** when offered. Otherwise use **Confirm and use this layout**. These options keep your UI scale. Choose **Adjust alignment and scale** for changes. FancyZones and manual placement use **Window is positioned**, **Reload UI**, **Confirm placement** and **Save WoW window**, followed by calibration. On Forever and Retail, the final step is **Create Mainhand HUD Layout**; press it outside combat with Edit Mode closed. If Blizzard's layout limit or an unavailable Edit Mode API prevents creation, **Finish Without HUD Layout** completes onboarding after an explicit warning and records a per-character deferral. The 3D viewport and ordinary workspace windows still work, and **Help & recovery > Recovery & Preview** remains available to build or assign the protected HUD later.
6.  **Reload the protected HUD when available:** On any client that exposes the required Blizzard Edit Mode layout APIs (Retail, Forever, and current Classic branches that ship a compatible Edit Mode), reload when prompted. Offhand clones the active Blizzard layout, moves default HUD anchors into the Mainhand rectangle, aligns XP with the Action Button 1/backpack boundaries, and arranges stance, pet, possess, vehicle-exit, encounter, and extra-ability controls above it. Custom-positioned source entries are preserved. **Help & recovery > Recovery & Preview** can rebuild the layout later. On clients without those APIs, the Companion quick path finishes at confirmation. Manual calibration finishes after the scale step.
7.  **Fine-tune protected HUD frames:** On Forever or Retail, open Blizzard Edit Mode after the reload and adjust the generated `Offhand` layout. Setup reuses a compatible account layout on other characters without rewriting its edits. Different monitor geometry uses a separate numbered layout; native Gamepad layouts use `Offhand - Gamepad`. Existing character-named layouts remain intact. On Forever, return to **Help & recovery > Recovery & Preview** and click **Use Current Edit Mode Layout** so that character can recover it after display changes.
8.  **Verify a cold launch:** First test with the Companion fully exited. Workspace panels, their open state, Blizzard HUD placement, and the Edit Mode options frame should return correctly. On Forever, run `/offhand diag` after the cold launch and check the persistence source. If the current client does not load the newest normal SavedVariables, use the Companion recovery bridge as a compatibility fallback and report the client build.

The final wizard screen and completion message summarize the chosen topology source, Mainhand and workspace dimensions, Mainhand side, aspect/seam calibration, protected-HUD state, and recovery status. Choosing **Finish Without HUD Layout** records a per-character deferral until you build or designate a Mainhand HUD layout later in **Help & recovery > Recovery & Preview**. The cold-launch check is recommended but does not block completion.

The Display tab option **Use raw mouse input while Offhand is spanned** is enabled by default. Keep it enabled if vertical camera movement eventually stops while holding the right mouse button. Offhand remembers the previous `rawMouseEnable` value and restores it when the layout is no longer spanned, Offhand is disabled, or the client logs out.

### Forever recovery bridge status

WoW addon code cannot resize or remove borders from the native game window. That does not require a continuously running Companion: once a span is applied, Windows retains it for the current WoW process.

An earlier Forever 1.60.1 build was live-confirmed to write Offhand's SavedVariables but sometimes load stale or default data on the next transition. The Companion recovery bridge was added for that reproduced client defect. Newer Forever builds must now be tested without the bridge before this workaround remains recommended. `/offhand diag` reports whether the current session came from normal SavedVariables, the in-client session fallback, or a Companion bridge.

During a running Forever session, Offhand also keeps a versioned, data-only copy
of its account and character state in registered CVars so `/reload` cannot revert options,
geometry, themes, frame positions, or recovery state. Normal SavedVariables are
still preferred whenever their revision proves that the client loaded the latest
table, so this fallback automatically becomes inactive after a client fix.

### Exact topology and missing-monitor safety

The current Companion passes the addon's exact Mainhand and workspace rectangles instead of making Offhand guess from the combined window resolution. Mixed resolutions and heights, portrait/landscape pairs, stacked displays, negative Windows coordinates, ultrawide Mainhand screens, and the explicit one-screen super-ultrawide split therefore use their native geometry without manual width/height compensation.

For a lower-resolution display, its workspace remains that display's real pixel
rectangle; it is not stretched to the height or scale of the larger monitor.
Windows display arrangement determines any vertical offset or unused part of the
combined canvas. The explicit one-screen 32:9/32:10 mode is currently an equal
50/50 split. While exact Companion topology is active, the in-game seam control
is disabled and cannot resize that split.

In manual mode, the seam accepts 10%-90% with 0.1 percentage-point steps, including
typed values such as `50.1%`. Exact Companion topology owns the physical seam.
Do not adjust that manual ratio to compensate for Windows borders or an offset
monitor. Recheck window placement, Windows display arrangement and bezel settings.
WoW's native loading screen can still span or crop across unequal displays:
no supported loading-screen rectangle control has been demonstrated in this
investigation. Its presentation is separate from Offhand's in-world viewport.
For a manual workaround, use Companion's **Restore Window** before loading,
then **Span WoW Now** once back in the world. This restored visible artwork in
the tested mixed-display setup; it does not repair artwork while spanned.

A single 21:9 display can use the manual path. Size Windowed WoW to the display,
confirm that the split is intentional at onboarding Step 4, and calibrate the
side and seam. Auto-Configure preserves a 16:9 Mainhand region and assigns the
remaining width to the Offhand workspace. The addon cannot query physical
monitor boundaries, so manual layouts are explicitly confirmed rather than
claimed as automatically detected.

Display choices are persisted by Windows device identity. If a saved display disconnects while WoW is spanned, Companion v2.1.2 restores a bordered WoW window that fills the surviving Mainhand work area. It also refuses another span until the saved topology is available. Offhand ignores the stale topology and restores a normal full-window viewport. On Forever, Blizzard requires protected Edit Mode layout changes to originate from a player click, so Offhand offers **Use Modern** when the workspace disappears and **Restore Saved Layout** when the exact topology returns. Reconnect the display or review the selection; Offhand will not silently compress a dual-screen profile onto one travel screen.

If a generated Companion topology no longer matches the current window, Offhand
fails safe to the full current window and preserves the saved workspace layout.
Manual and FancyZones setups use their confirmed canvas and the selected
orientation, seam percentage, and aspect ratio. After **Span WoW Now**, reload
the UI once when the layout is new, changed or not yet loaded in WoW. Companion
writes the layout to a file that WoW reads on startup or UI reload. A restore
and re-span using the same already-loaded layout can reuse its exact rectangles
without another reload or calibration.

If WoW shrinks after spanning, follow the **Span failed** warning. Restore the
window if needed, reload while restored, then click **Span WoW Now** again.
Reload afterward only if the selected layout is new, changed or not loaded.
Complete the calibration wizard during initial setup. Repeating it is not a
normal span or reload step. Continued blur or incorrect centering needs
diagnostics before making further calibration changes.

An addon update can replace the generated Companion display snapshot. If
Companion setup is selected, Offhand uses the full window while it waits for
a matching snapshot and retains your calibration. Open Companion, check the
selected displays and Mainhand, and click **Span WoW Now**. If WoW was already
open, type `/reload` once afterward to load the snapshot.

If Companion still recognizes the layout it applied to the running WoW window,
it can repair the snapshot without moving WoW. When its activity log says it
repaired the layout, type `/reload` once.

### Manual Setup (No Companion App)

1. In the setup guide, choose **Configure Manually**, set WoW to **Windowed** mode and continue to **Place WoW**.
2. Under **Where is your Offhand (UI) monitor?**, choose **Left**, **Right**, **Above**, or **Below** relative to your game monitor. Align the far edge of the WoW window with Mainhand, then drag the window edge or corner indicated by the gold arrow across Offhand. If the edges won’t move, double-click WoW’s title bar to restore the window first. For a single wide display, choose **Ultrawide** and size the window to the area you want to split.
3. The guide shows the current window size and, when it can identify both displays, an estimated combined size. Check that the window covers the intended area on both screens. You can use **Check display clarity** to inspect the square and fine lines, then choose **Back to setup** after marking them clear.
4. Choose **Window is positioned**, then **Reload UI**. Check the placement again, choose **Confirm placement**, then **Save WoW window**. On first setup, if the confirmed window matches the estimate, calibration starts with the Mainhand side and divider calculated from your display choices. Check the divider against the bezel and adjust it as needed. On a shorter side-by-side Offhand display, use **Display setup > WoW window layout > Measure Offhand height** to mark its visible top and bottom edges.

**Save WoW window** records the dimensions used for calibration. If WoW later opens on one screen, stretch it back across your displays to use that layout again.

For help aligning the displays and moving the window, see the [manual spanning guide](https://offhandwow.com/manual-spanning.html).

### Custom Backgrounds

Use the [Background Studio](https://offhandwow.com/background-studio.html) to create a custom Offhand canvas background. Processing and ZIP generation happen locally in the browser; the source image is not uploaded.

1. Close World of Warcraft completely.
2. Extract the generated `Offhand_UserMedia` folder beside `Offhand` in the same `Interface/AddOns` directory. Do not place either addon inside the other.
3. Start WoW and confirm both **Offhand** and **Offhand User Media** are enabled in the AddOns list.
4. Open `/offhand`, select **Appearance**, and enable **Use installed custom background**.

The **Studio recommendation** uses the fit mode stored in the generated package. Fill, Fit, and Stretch can also be selected in-game without regenerating the image. Crop focus, zoom, opacity, darkening, and matte color remain controlled by the Background Studio package. Replacing its texture requires a full client restart; `/reload` alone does not reload interface texture files reliably. Normal Offhand updates do not modify the separate user-owned media folder.

Single-image media packages contain only `Offhand_UserMedia.toc`, `BackgroundRecipe.json`, `README.txt`, and `Textures/Background.tga`. Library packages optionally support a second image with `Textures/Background2.tga`. In Studio, use **Add background**, edit each selected image, then export one package. Choose each region's background by name in **Appearance**. Named workspace layouts retain image and fit choices. Both images share the existing texture budget.

Media packages contain no Lua or native executable. Do not install a media ZIP received from another person directly, because any archive can be modified after generation. Open it through Studio's **Update package** path and generate a clean replacement. The importer reads archives in memory without extracting or executing them, accepts only allowlisted Studio file layouts, applies strict path, size and manifest limits, and discards legacy `Background.lua` when producing a code-free replacement. A missing assigned image falls back to the region theme while retaining the saved assignment.

---

## ⚙️ Configuration & Commands

Type `/offhand` (or `/oh`) to open settings. Drag the bottom-right corner to scale the settings window. Right-click that corner to restore the default size.

*   Use **Display setup** to choose your Mainhand monitor, adjust aspect ratio and seam alignment, and set the global UI scale.
*   Use **Window placement** to choose where a panel opens or remember an addon window. **Map & windows** controls map size and which windows stay open through Escape or a reload.
*   Use **Game HUD** for pop-ups, speech bubbles, group loot and other on-screen controls. Forever also has a **Controller controls** section: in Forever's native Gamepad UI, use **Controller controls > Assign Focus Button** to give an unused button or chord to **Focus/Unfocus Interface** so you can return to gameplay while the map or bags stay visible and press it again to navigate an open window.
*   Use **Appearance** to set your overall theme, border accents, and background. With a custom display plan active, you can also set a theme and background for each workspace. Background Studio packages support their recommended fit or a Fill, Fit, or Stretch override.
*   Use **Profiles** for general addon settings across characters. Use **Window placement > Panel layouts** (or **Profiles > Show advanced options**) to inspect which set of in-game positions, opening rules, scale, and workspace appearance is active. A single display layout works with your current panel settings.
*   To switch saved display plans, open **Advanced > Workspace profiles** in Companion. Select the plan, click **Load selected**, then **Save changes**. Click **Span WoW Now** and type `/reload` in WoW. The first use of a plan copies your current panel settings. Later switches restore each plan's own settings and keep changes to the layout you left. A panel layout you load manually stays active until you switch to another saved display plan. To go back, load the previous display plan, span, and reload.
*   In **Window placement > Where panels open**, choose a **Panel type**. With a custom display plan, **Opens on** sets its opening rule. Manually moving a window takes priority. **Use routing again** clears the selected panel type's manual positions after confirmation.
*   Choose **Choose opening position** to set its next opening position. Select Mainhand (your game view) or an Offhand workspace and drag the blue preview into place. Outlines show other assigned, closed panels. Choose **Apply position** to save or **Cancel** to discard. If WoW loads a window on demand, open and close it once so Offhand can measure it.
*   Under **Window placement > Where panels open**, **Offhand map, Mainhand character** offers to open the World Map on the primary Offhand workspace and Character on Mainhand. If Offhand can place just one panel, the button reads **Offhand map** or **Mainhand character**. The confirmation lists each change. Accepting saves a separate panel layout under the displayed name and carries over existing assignments. To switch back, load your previous layout under **Window placement > Panel layouts**.
*   **Map & windows > Map size & navigation > Zone Map location** moves the small local map opened with WoW’s Zone Map binding. Choose **Primary workspace**, **Mainhand**, or an additional numbered workspace. Offhand places the map in the upper right if its border fits. Selecting a screen can move a previously saved Blizzard tab. **Let WoW place it** restores its original position. If another addon replaces or detaches the local map, use that addon's controls.
*   In **In-game window scale**, choose **Show advanced options** to preview a manual scale or a Windows-based estimate. Choose **Apply size** to save the preview. **Discard preview** or closing Advanced returns to the saved value. To restore normal size, choose **Preview 100%** and then **Apply size**. The same controls are available under Advanced during calibration.
*   Use `/offhand preset` to see your active panel preset. To load a saved preset, type its exact name after `/offhand preset load`. Outside combat, **Cycle Offhand panel presets** or `/offhand preset next` switches to the next preset that fits your current display plan. Your WoW window stays on the same displays.
*   For a small monitor or tablet, open **Window placement > In-game window scale > Show advanced options** and select its workspace. Choose **Preview 150%** to see a sample, then **Apply size** to resize supported windows there. Choose **Preview previous size** and apply to return to the prior manual scale or Windows estimate. Chat keeps its own checkbox, and panel fit still depends on the available space.
*   **Recover Missing UI** lists the windows and HUD elements Offhand can bring back to Mainhand. When you confirm, Offhand checks which of those elements still need recovery.
*   Click **?** in a settings heading for help with that section. Help for in-game window scale is available before you open Advanced options.
*   Use **Help & recovery** to open the setup guide, launch the wizard, or jump to recovery.

### Forever Beta: Action Bars and Combat Frames

Forever Beta uses Blizzard Edit Mode as the owner of action bars and combat frames. Offhand deliberately does not move those protected HUD frames because doing so can taint Edit Mode and break party or raid frame updates.

During first-time setup, the Wizard's final **Create Mainhand HUD Layout** action clones the active Blizzard layout, preserves custom-positioned entries, moves default HUD anchors into Mainhand, selects the generated layout, and requests a reload. If creation cannot succeed, **Finish Without HUD Layout** records a per-character deferral and completes onboarding without claiming that protected frames were repaired. The normal repair prompt stays suppressed, while **Help & recovery > Recovery & Preview** remains available for an explicit later retry. Use Blizzard Edit Mode afterward only for personal fine-tuning. On Forever, click **Use Current Edit Mode Layout** in **Help & recovery > Recovery & Preview** after saving those personal changes. The designation is stored per character rather than in a shared Offhand settings profile. Recovery resolves the saved name before using its numeric slot, so reordered custom layouts cannot select an unrelated profile. If a saved display disappears while Offhand is active, click **Use Modern** in the recovery prompt for a readable single-screen HUD. When the exact topology returns, click **Restore Saved Layout**.

Offhand leaves the Edit Mode manager and protected HUD frames entirely under Blizzard ownership. If its controls are inaccessible after spanning, close Edit Mode, click **Restore Window**, then use **Help & recovery > Recovery & Preview > Create Mainhand HUD Layout** outside combat and reload when prompted. Click **Span WoW Now** again if the window was restored. Use **Move All Panels to Mainhand** only for ordinary movable panels.


### Slash Commands
| Command | Effect |
| :--- | :--- |
| /offhand or /oh | Opens the configuration dashboard. |
| /offhand guide (or setup) | Opens the setup guide on all supported clients. Use the − and + buttons in the title bar to resize it. If calibration is unfinished, you can continue from the saved step or restart setup. |
| /offhand guide restart | Asks for confirmation, then starts the guide again so you can choose a different placement method. Saved profiles, HUD layouts and calibration values are preserved. |
| /offhand wizard (or calibrate) | Launches the interactive display calibration wizard. |
| /offhand verify | Opens a visual check for stretched or blurry output on the game display. |
| /offhand whatsnew | Reopens the release highlights and Companion update links shown after an addon update. |
| /offhand window | Toggles Forever addon window selection mode (`list`, `forget <name>`, `next`, `add`, `done`). |
| /offhand preset | Lists or switches saved panel layouts (`list`, `load <name>`, `next`). |
| /offhand gather | Opens **Move All Panels to Mainhand** (confirms before pulling workspace panels back to Mainhand). |
| /offhand toggle | Enables or disables Offhand dual-monitor mode. |
| /offhand help (or ?) | Prints a summary of slash commands in chat. |
| /offhand diag | Prints a support snapshot for versions, display geometry, persistence, Edit Mode, and map ownership. |
| /offhand diag full | Reports topology, setup progress, persistence revisions, HUD fitting, chat anchors and snapping, and a graphics snapshot without starting a capture. For an FPS drop, compare the same scene with WoW focused before and after spanning. |
| /offhand diag chat | Adds all native chat windows, including hidden extras, with anchors and snapping state. |
| /offhand diag tooltip | Adds tooltip and backdrop geometry without starting a capture. |
| /offhand diag tooltip capture | Starts a 30-second hover capture outside combat. Hover the affected item after running it. |
| /offhand diag panels | Adds interaction-frame visibility, panel controllers, native bag state where supported, and detailed compatibility ownership. |
| /offhand diag gamepad capture | Records up to 30 seconds of changes to visible panels, controller focus, stick bindings and tooltip state. Close chat and repeat the interaction. |
| /offhand diag gamepad | Stops and prints the last controller capture. Read it before reloading. |
| /offhand diag debug | Includes the raw feature probes and retained notification evidence for a deeper investigation. Does not start a capture or enable debug mode. |

---

## 🛟 Offhand Monitor Recovery

Drag supported windows by their headers between either monitor freely. 
If you accidentally drag a window off-screen or change your monitor configuration and lose a panel, open **Help & recovery → Recovery & Preview → Move All Panels to Mainhand**, or type `/offhand gather`. After confirmation, this moves eligible open windows back to the Mainhand Monitor. Use **Recover Missing UI** in the same section when you want to recover only off-screen elements.

To return to one monitor, simply disable Offhand's dual-monitor mode in-game, and click **Restore Window** in the Companion App to restore the bordered bounds remembered before the first span. If a saved display disconnects, automatic recovery still fills the surviving Mainhand. The display controls refresh automatically when Windows reports a monitor connection change.

On Forever, exit WoW normally before closing Companion. Companion only refreshes the cold-start recovery snapshot after the WoW process has fully stopped.

If text looks too small after removing Offhand, fully exit WoW and relaunch at
your normal window size with the addon disabled. Check **UI Scale** and, where
available, **Text Scale** in the game's settings. If only chat message text is
affected, check the chat tab's **Font Size** menu. See the
[font recovery and reporting guide](docs/FONTS-AFTER-REMOVAL-20261109.md) for
details and the information needed to investigate further.




