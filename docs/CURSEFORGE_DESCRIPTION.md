**Offhand**

![Offhand Logo](https://raw.githubusercontent.com/N4UX-GIT/Offhand-DualMonitor/main/Website/assets/offhand-logo.png)

## Equip your Offhand. Dual wield your monitors.

Keep your map, bags, Character panel, chat, and meters accessible without burying the game underneath your UI.

**Public beta.** The current releases are **Offhand 2.1.5 Beta 45** and the optional **Windows Companion 2.1.9 Beta 5**. [See Offhand in action](https://www.offhandwow.com/demonstration.html) · [Start setup](https://www.offhandwow.com/#setup)

Stretching World of Warcraft across two monitors normally leaves the camera centered on the bezel. Offhand separates the game viewport from the extended UI canvas: your **Mainhand** holds the game world and combat HUD, while your **Offhand** becomes a workspace for supported interface panels.

![A real Offhand desk setup with portrait UI workspace and landscape gameplay](https://raw.githubusercontent.com/N4UX-GIT/Offhand-DualMonitor/main/Website/assets/offhand-irl.jpg)

*A real desk setup: gameplay on Mainhand, with maps and other panels available on Offhand.*

### Keep Discord or Netflix visible while you play

In Windows Companion, a **custom workspace** lets you choose exactly how much of your second screen WoW can use. Give the lower part to your map and bags, then put Discord or a browser with Netflix above them. When you click back into WoW, those apps stay visible in the desktop space you left free.

![Netflix above the WoW map and character panel on the left portrait monitor, with gameplay on the right monitor.](https://raw.githubusercontent.com/N4UX-GIT/Offhand-DualMonitor/main/Website/assets/offhand-netflix-shared-monitor.jpg)

*One desk, two views on the left screen. Netflix occupies the top and WoW panels occupy the bottom. Gameplay fills the right screen.*

[See the matching Companion settings and choose your workspace area](https://www.offhandwow.com/custom-workspaces.html#desktop-apps)

## See Offhand in action

[![Animated Offhand preview: crowded screen, conventional span, portrait workspace, landscape pair, and stacked displays. Select to explore the full interactive tour.](https://i.imgur.com/p4WYjqJ.gif)](https://www.offhandwow.com/demonstration.html)

**[Explore the interactive tour](https://www.offhandwow.com/demonstration.html)** for more layouts. Illustrated screen arrangements; available features depend on your WoW client.

---

## Start here: the Offhand website

[![Visit the official Offhand website for Window Setup, In-Game Setup, Background Studio, and Companion guides](https://i.imgur.com/jNES0Kq.png)](https://www.offhandwow.com/)

The official website brings the interactive demo, illustrated setup guides, and Background Studio together in one place.

**[Visit website](https://www.offhandwow.com/)**

[Explore the demo](https://www.offhandwow.com/demonstration.html)   |   [Follow the setup guides](https://www.offhandwow.com/index.html#setup)   |   [Open Background Studio](https://www.offhandwow.com/background-studio.html)

---

## Download and Quick Start

### 1. Install Offhand for your WoW client

Close WoW, install Offhand through CurseForge or WowUp, and check that you selected the intended WoW installation. For manual installation, extract the `Offhand` folder from the ZIP into that client's `Interface\AddOns` folder. Launch WoW and enter the game world.

Upgrading an existing manual install? Follow the [generated-file backup instructions](https://www.offhandwow.com/#install-addon) before replacing the folder.

The addon and the optional Companion are separate components. Installing the addon does not install Companion.

### 2. Back up your layout and follow the welcome guide

Before spanning, save a copy of your Blizzard Edit Mode layout and back up your UI addon profiles. A larger canvas can shift custom interfaces, including Ellesmere and Naowh setups. Some panels may need repositioning; Offhand does not automatically convert every third-party UI profile.

Open the welcome guide, or type `/offhand guide`. Choose how to place WoW across your screens:

- **[Companion, recommended on Windows:](https://www.offhandwow.com/companion.html)** use the optional Microsoft Store app for borderless spanning, display selection, and exact monitor geometry, especially with mixed resolutions or stacked displays. Keep **Auto-span WoW on launch** off during initial setup.
- **[FancyZones:](https://www.offhandwow.com/manual-spanning.html#fancyzones)** use Microsoft's PowerToys to create a reusable combined Canvas zone on Windows. Spanning monitors must use the same Windows display scaling percentage.
- **[Manual placement:](https://www.offhandwow.com/manual-spanning.html#manual)** resize and position the ordinary WoW window yourself. No Offhand executable is required for this path or FancyZones.

At the display-mode step, click **Set to Windowed**. If WoW is already Windowed, continue with **Place WoW**. If your client cannot apply the change automatically, use **Open display settings**, select **Windowed**, and apply it. Windowed (Fullscreen) is a different mode.

### 3. Place the window, then confirm it

**Companion:** after your character has entered the game world, select your displays and **Mainhand (game)** in Companion, then click **Span WoW Now**. Once the window covers the intended screens, return to the open guide. If offered, **Check display clarity** lets you inspect the first span. Click **Reload UI** in the guide. If prompted, type `/reload`. After reloading, check that the diagram marks your game screen as Mainhand. Click **Confirm and use this layout** to keep your saved UI scale, or **Adjust alignment and scale** to fine-tune the seam and text size. Maximizing WoW onto one monitor does not replace spanning.

**FancyZones or manual:** place the window across the intended screens, visually check its position, choose **Window is positioned**, then **Reload UI**. After reload, choose **Confirm placement**, then **Remember Window**. This confirms your chosen canvas; it does not automatically detect physical monitor boundaries.

![World of Warcraft rendered across the combined Offhand and Mainhand canvas](https://raw.githubusercontent.com/N4UX-GIT/Offhand-DualMonitor/main/Website/assets/offhand-screenshot.jpg)

*The combined WoW canvas. Unequal display heights can leave unused padding in the screenshot; calibrate to the screens you actually see.*

### 4. Calibrate Mainhand and finish HUD setup

Companion keeps your UI scale and proceeds directly to any required HUD setup. For manual calibration, click **Start Calibration** and check Mainhand, the seam and UI size. Where supported Blizzard Edit Mode APIs are available, finish with **Create Mainhand HUD Layout** outside combat with Edit Mode closed, then reload when prompted. On clients without that step, the Companion quick path finishes immediately. In manual calibration, choose **Finish Setup**.

If Blizzard's custom-layout list is full, open **Escape > Edit Mode** and its layout dropdown. Export an unwanted custom layout if you may need it later, then delete only a layout you no longer need. Close Edit Mode, reopen `/offhand wizard`, and retry HUD creation. Offhand does not delete layouts for you.

### 5. Arrange your panels and check the result

Move supported maps, bags, Character panels, chat, Spellbook, and Talents onto Offhand, where available on your client. Use Blizzard Edit Mode or your HUD addon's own controls for protected action bars and unit frames.

Exit WoW normally, relaunch, restore the intended span, and verify that your workspace and HUD return. Your character should be centered on Mainhand and your map should open on its assigned screen. FancyZones/manual users may need to reapply their zone or window placement. Companion removes the title bar when it applies a borderless span.

[Follow the illustrated setup and settings guide](https://www.offhandwow.com/in-game-setup.html).

---

## Main features

- **Mainhand-focused gameplay:** keeps the game camera away from the bezel, with supported HUD placement on your game display.
- **Accessible UI workspace:** places supported maps, bags, Character panels, chat, and meters beside the game. Remembers eligible panel positions and open state, subject to native closing behavior and combat restrictions.
- **Panel placement in Beta 45:** preview a closed panel in **Panel layout → Where panels open**, drag it into place and choose **Apply position**. On Forever, **Addon Tools → Find Addon Windows** helps identify a window that opens across the bezel. Type `/offhand whatsnew` for the in-game tour. [Panel placement guide](https://www.offhandwow.com/in-game-setup.html#beta45-panels)
- **World Map controls:** adjust the supported map's scale and keep it open while moving. External map addons retain their own placement and scale controls.
- **Flexible arrangements:** portrait/landscape pairs, stacked displays, unequal resolutions, and offsets through exact Companion topology. The single-display 32:9/32:10 mode provides an equal game/workspace split.
- **Guided setup and settings:** Windowed-mode setup, Mainhand/Offhand identification, calibration, and in-game settings with help and recovery controls.
- **Profiles and appearance:** saved profiles, themes, accents, custom backgrounds, and adjustments for supported world text, speech bubbles, and group-loot placement.
- **Native Forever controller workflow:** supported panel drag handles and a bindable gameplay/UI-focus action.
- **Recovery tools:** Recover Missing UI targets fully off-screen supported windows and HUD elements while preserving visible elements. Broader gather and HUD rebuild actions are separate and can change existing placements. Companion additionally provides window restoration and missing-monitor protection.
- **Localization:** English, German, French, Spanish, Portuguese, Italian, Russian, Korean, Simplified Chinese, and Traditional Chinese.

---

## Create a custom Offhand background

[![Background Studio with a custom gold Offhand background, Mainhand game preview, and World Map and Bags reference guides](https://i.imgur.com/87mRyI0.png)](https://www.offhandwow.com/background-studio.html)

[Background Studio](https://www.offhandwow.com/background-studio.html) previews your image beside an illustrated Mainhand display and lets you adjust its crop, fit, opacity, and darkening. World Map and Bags outlines are reference guides only; they are not exported.

Processing stays in your browser. The generated `Offhand_UserMedia` package contains a texture, declarative metadata, a recipe, and installation instructions. It contains no Lua or executable program code. Install it beside Offhand, fully restart WoW, then enable **Use installed custom background** in **Appearance → Background Studio**. Normal addon updates leave this separate package alone.

---

## Optional Offhand Companion

![Offhand Companion application](https://i.imgur.com/i2CdATA.png)

Companion is optional. Once **Span WoW Now** succeeds, you can exit Companion and the current window stays spanned. Leave it running when you want automatic spanning, active display recovery, or the Forever compatibility bridge.

Companion manages the desktop window: borderless spanning, display selection, exact monitor rectangles, restoration, and missing-monitor recovery. The addon manages the in-game viewport and supported UI panels. FancyZones and manual placement remain alternatives that do not require an Offhand executable.

In Beta 5, choose **Configuration → Test WoW Span**, then **Start test** to try a layout for 20 seconds. **Keep span** saves it. **Undo**, Escape in the trial dialog, or letting the timer expire restores the previous window. [Companion trial guide](https://www.offhandwow.com/companion.html#test-span)

[![Get Offhand Companion from Microsoft Store](https://img.shields.io/badge/Get_it_from-Microsoft_Store-0078D4?style=for-the-badge&logo=microsoft)](https://apps.microsoft.com/detail/9PL4PW84Q90W)

Microsoft Store provides a signed installation and managed updates on its own schedule. For the unsigned portable Beta 5 ZIP, use the [official Companion 2.1.9 Beta 5 release and checksums](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.5). The addon and Companion have independent version numbers.

[Read the Companion installation, Linux/Wine, and recovery guide](https://www.offhandwow.com/companion.html).

### Security and policy

Companion uses desktop window-management APIs. It does not inject code, read WoW process memory, simulate game input, automate gameplay, install a service or driver, or collect telemetry. Obtain it only from Microsoft Store or the official GitHub release; do not disable security protections or override a named malware detection to install it. [Security documentation and download verification](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/main/SECURITY.md).

These design choices, Store availability, and security reviews do not constitute Blizzard approval or guarantee account safety. Blizzard alone interprets and enforces its agreements; review its current terms before using any desktop utility. [Read the project’s account policy guidance](https://www.offhandwow.com/companion.html#account-policy).

---

## Compatibility and Limitations

### Clients and platforms

Client targets include Retail, WoW Forever, Classic Era / Hardcore / Season of Discovery, Burning Crusade Classic Anniversary, and Mists of Pandaria Classic, on their declared interfaces. Available HUD and panel features depend on the APIs exposed by your client. Interface declarations do not establish that every feature has been live-tested on every client build.

The in-game addon can be used on Mac and Linux with manual placement or a suitable window manager. Companion is a Windows application; Wine support is experimental and requires WoW and Companion to use the same user, `WINEPREFIX`, and Wine/Proton runner. Companion test builds for macOS and Linux are shared in the project Discord. See the [platform and installation guidance](https://www.offhandwow.com/companion.html) for current availability.

### Third-party UI addons

Offhand yields to external frame owners where appropriate. Compatibility varies by client and addon version:

- **OpenMap:** use OpenMap's own title handle and controls for placement and scale. Offhand supports its map in the workspace on compatible Retail versions. On Forever with supported OpenMap versions, **Auto-Fit** fits the windowed map to the display you drag it onto.
- **Leatrix Maps:** retains its own map controls. If you combine map addons, avoid enabling competing movement and scale controls in more than one addon. On Forever, to hand control to Offhand, disable **Unlock map frame** and **Scale the map** in `/ltm`, reload, and choose **Use Offhand map controls**. [Troubleshoot dimmed Map Scale controls](https://www.offhandwow.com/in-game-setup.html#map-scale).
- **Bag addons:** integration paths include Baganator, Bagnon, AdiBags, ArkInventory, BetterBags, and ElvUI. The bag addon owns its contents and opening logic; native gamepad focus can impose additional restrictions.
- **Chattynator and Ellesmere UI:** Offhand respects recognized ownership of chat and other supported UI elements. Arrange externally owned chat windows through their addon's own controls.
- **Bartender, Dominos, ElvUI, Tukui, and ConsolePort:** retain their protected HUD elements. Position them through their own tools; native Forever gamepad handling does not establish complete ConsolePort compatibility.
- **Dialogue UI:** includes a Mainhand placement adapter. As with other UI replacements, use a matching supported addon/client version and report any placement or interaction problems.

### Native Forever Gamepad UI

Bind **Toggle gameplay and window focus** in controller configuration to switch between gameplay and UI interaction. Back and Escape retain Blizzard's native window-closing behavior in protected UI modes. On supported keyboard workflows, the out-of-combat Escape-persistence option can keep eligible workspace windows open; close buttons and interaction endings still work normally.

### WoW Forever persistence

If your settings return after `/reload` but not after a full restart, see the [Companion recovery guide](https://www.offhandwow.com/companion.html#recovery) or contact us on [Discord](https://discord.gg/J2P3SM6pAY). The recovery bridge is a fallback, not a requirement for every installation.

### Performance

A larger WoW render canvas may increase GPU load compared with a single-screen window. Performance depends on the client, resolution, graphics settings, and other addons.

### Loading screens and graphics changes

WoW draws login, character selection and loading artwork across the entire game window. It can cross the bezel or look cropped while spanned. This is a game-engine limitation. Addons currently cannot confine these screens to Mainhand. A wide loading screen can appear again when you travel or reload. When the world returns, gameplay should return to your chosen screen. If you prefer single-screen artwork and already use Companion, you can select **Restore Window** before loading and **Span WoW Now** after returning to the world. For single-screen startup, turn off **Auto-span WoW on launch** and span manually once in game. To keep automatic spanning but allow more time, increase **Auto-span delay (sec)** in Companion’s **Advanced** tab. A queue can outlast the timer. [See the photos and auto-span options](https://www.offhandwow.com/in-game-setup.html#loading-screen).

If a border remains inside Mainhand after loading, check window placement, Windows scaling, and bezel settings, then include those details in your report.

---

## Recovery: choose the smallest action needed

- **A supported window or HUD element is missing:** open `/offhand`, find **Recovery & Preview**, and choose **Recover Missing UI**. It targets fully off-screen supported elements; visible elements on either display stay where they are. Inactive abilities and interaction windows stay closed. Recovered elements may need adjustment, and HUD repairs may require a reload.
- **You want workspace panels back on Mainhand:** **Gather Off-Screen UI** is a broader gather action. Read its confirmation: it can move supported visible workspace windows and update their saved placements, including windows that were already reachable.
- **The protected HUD needs rebuilding:** leave combat and close Blizzard Edit Mode, then use **Create Mainhand HUD Layout**. This can replace edits in the generated Offhand layout and reposition visible HUD systems. Back up your layout first; use missing-only recovery when you want to preserve visible elements.
- **Blizzard's custom-layout list is full:** open **Escape > Edit Mode**, use the layout dropdown to export a layout if needed, then delete only an unwanted custom layout. Close Edit Mode, reopen `/offhand wizard`, and retry. Offhand does not delete layouts for you.

If the split or window size is wrong, correct the native window placement before rebuilding your HUD or saved panel positions. See the [illustrated recovery guide](https://www.offhandwow.com/in-game-setup.html#recovery).

---

### Return to one monitor or uninstall

To resume your usual setup, follow the [single-monitor and uninstall guide](https://www.offhandwow.com/support-uninstall.html). It walks through restoring the WoW window and your previous HUD, then removing the addon and optional Companion if you choose.

## Commands

- `/offhand` or `/oh`: open settings.
- `/offhand guide`: reopen the setup guide.
- `/offhand wizard`: open display calibration.
- `/offhand gather`: open the broader gather action; review its confirmation before moving workspace panels.
- `/offhand diag`: show troubleshooting diagnostics.

---

## Support and Feedback

Start with the [Help center](https://www.offhandwow.com/support.html) or the [illustrated setup and settings guide](https://www.offhandwow.com/in-game-setup.html). For further help, use the CurseForge comments or [join the Offhand Discord](https://discord.gg/J2P3SM6pAY). Select **Offhand** in the **Start Here** channel to access its channels.

Include your WoW client/build, addon and Companion versions, display arrangement and resolutions, Windows scaling percentage, reproduction steps, screenshots, and any Lua errors. Include the output of `/offhand diag`. [Report an issue on GitHub](https://github.com/N4UX-GIT/Offhand-DualMonitor/issues).

***

## 💖 Special Thanks to the Forever Beta Testers

Offhand was shaped, battle-tested, and refined through dozens of beta iterations thanks to our dedicated Discord testing community. Offhand simply would not have recovered from the initial Reddit release without the help of these people and the time they invested to get Offhand back on the road. Massive gratitude goes out to the players who shared bug captures, "/offhand diag" logs, display configurations, and real-world desk setups throughout the **WoW Forever Beta**:

### Core Contributors & Active Testers

*   **@who.am\_i.** — Outstanding bug hunting and combat error isolation, capturing Lua stacks across combat lockdown, quest combining errors, Error Auras, and Beta 21 Party Frame placement.
*   **@ivellos** — Invaluable early testing, continuous multi-monitor configuration checks, and active community showcase participation.
*   **@bludrunk** — Tireless beta testing across successive builds, fast feedback loops, and support triage, supportive ear and bit of a badass.
*   **@alex\_292** — Dedicated daily beta testing, configuration feedback, and hands-on community troubleshooting.
*   **@.kukaracha** — Thorough Companion app window scaling testing, text scaling feedback, and dual-display layout verification.
*   **@jarmen4u** — Critical testing on multi-window chat behavior and helping isolate the secondary chat window reset defect across /reload.
*   **@baddino72** — Leading Linux & Wine compatibility testing, window manager focus handling, and multi-screen UI rearrangement verification.
*   **@luthia.** — Druid form shifting and stance bar layout testing, helping identify stance-change profile reapplication issues. Cutscene issues and more!
*   **@moshtradamus** — Identifying and documenting mixed-height monitor dead space and edge alignment challenges.
*   **@rich18144** — Reliable long-term beta testing, regression verification, and bug tracking across early releases.
*   **@magic815** — Addon compatibility testing (Better Forever Chat) and chat related issues, map issues, text scale feedback, nameplate scaling and setup reports.
*   **@\_spada** — Profile persistence feedback, dual-monitor showcases, and workflow suggestions.
*   **@.loomi** — Battleground score frame placement reports and UI resizing feedback.
*   **@meilu87** — Investigating and identifying Forever client rendering engine issues with AA/MSAA sharpness and tearing.
*   **@kustos** — Windows desktop DPI scaling and issues around 3-monitor setups.
*   **@paayog** — The first person to reach out and offer a helping hand after the Reddit debacle. Thank you!
*   **@monky9938** — The OG Linux tester, provided compatibility, companion and general testing from day 1 of the discord!
*   **@trapscallion** — UI frames and companion tester, security & packaging, all-round support!

### Showcase & Community Testers

Special thanks also to **@lodenk**, **@kaylipso**, **@\_valand**, **@tpkruse**, **@fungdark**, **@g4nsk1**, **@.darocketeer**, **@flipmyswitch**, **@wallaweegie**, **@jimmythegent**, **@felo7474**, **@.meggie.**, and all members of the N4UX ADDONS Discord who shared diagnostics, screenshots, feedback and logs and simply downloaded Offhand and took a leap of faith to trust the process and project!

### Additional Credits

*   **@abysmalkabal\_84492** - For his work on per-panel pixel scaling. A great addition to Offhand customization! Thank you!

***

## Disclaimer

AI tools assisted development and coding. Project direction, testing decisions, and published releases remain the author's responsibility.

World of Warcraft is a trademark of Blizzard Entertainment, Inc. Offhand is an independent community project and is not affiliated with or endorsed by Blizzard Entertainment.
