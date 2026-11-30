![Offhand logo](https://raw.githubusercontent.com/N4UX-GIT/Offhand-DualMonitor/main/Website/assets/offhand-logo.png)

## Equip your Offhand. Dual wield your monitors.

Keep your character and combat HUD centered on **Mainhand**, your game screen. Move your map, bags, chat and supported addon windows onto **Offhand**, your workspace. Leave the map open as you travel, check your gear, or make room for Discord or Netflix beside WoW.

**Public beta.** The current releases are **Offhand 2.1.5 Beta 45** and the optional **Windows Companion 2.1.9 Beta 5**. [See Offhand in action](https://www.offhandwow.com/demonstration.html) · [Start setup](https://www.offhandwow.com/#setup)

![A portrait monitor holds the map and UI panels beside a landscape monitor showing gameplay.](https://raw.githubusercontent.com/N4UX-GIT/Offhand-DualMonitor/main/Website/assets/offhand-irl.jpg)

## Choose how to use your screens

- **Give your panels a screen of their own.** Use a portrait, landscape or stacked workspace, or split one supported 32:9 or 32:10 display into equal game and workspace regions. Companion can account for mixed display sizes and offsets.
- **Keep Discord or Netflix visible while you play.** Select a custom area on your second screen for WoW panels in Windows Companion. Put your browser or Discord in the remaining desktop space. It stays visible when you click back into WoW. [See the photographed setup and matching Companion settings](https://www.offhandwow.com/custom-workspaces.html#desktop-apps)
- **Decide where panels open.** In Beta 45, preview a closed panel in **Panel layout → Where panels open**, drag it into place and choose **Apply position**. On Forever, **Addon Tools → Find Addon Windows** helps identify an addon window that opens across the bezel. Type `/offhand whatsnew` for the in-game tour. [Panel placement guide](https://www.offhandwow.com/in-game-setup.html#beta45-panels)
- **Customize the workspace.** Background Studio previews your artwork locally and exports a separate `Offhand_UserMedia` addon. [Open Background Studio](https://www.offhandwow.com/background-studio.html)

## First-time setup

1. **Install the addon.** Close WoW and select the client you play in CurseForge or WowUp. For a manual ZIP install, extract the single `Offhand` folder into that client’s `Interface/AddOns`. If upgrading manually, follow the generated-file backup instructions. [Installation and manual upgrades](https://www.offhandwow.com/#install-addon)
2. **Enter the world and open `/offhand guide`.** Back up your Edit Mode layout and UI addon profiles. Choose one placement method and select standard **Windowed** mode. Windows Companion can place the game for you. PowerToys FancyZones and manual resizing are also available. [Compare placement methods](https://www.offhandwow.com/#placement-method)
3. **Place WoW, then return to the open guide.** With Companion, choose your screens and Mainhand, click **Span WoW Now**, and check that WoW covers the intended area. Click **Reload UI** in the guide. When it returns, check Mainhand in the diagram, then choose **Confirm and use this layout** to keep your saved scale, or **Adjust alignment and scale**. With FancyZones or manual placement, position the window, click **Window is positioned**, then **Reload UI**. After reload choose **Confirm placement**, **Remember Window**, then **Start Calibration**. [Illustrated in-game walkthrough](https://www.offhandwow.com/in-game-setup.html#confirm-placement)
4. **Check your layout.** Finish any Mainhand HUD step your client offers outside combat with Edit Mode closed. Reload if prompted. Your character should be centered on Mainhand and your map should open on its assigned screen. After a full relaunch, reapply your placement and check the HUD and workspace again.

## Optional Windows Companion

The addon handles the in-game viewport and panels. Companion places the desktop window and supplies its monitor geometry. In Beta 5, choose **Configuration → Test WoW Span**, then **Start test** to try a layout for 20 seconds. **Keep span** saves it. **Undo**, Escape in the trial dialog, or letting the timer expire restores the previous window. [Companion trial guide](https://www.offhandwow.com/companion.html#test-span)

Get the signed app from Microsoft Store, or download the unsigned portable Beta 5 ZIP and checksums from the official release. The Store has its own update schedule. For macOS and Linux, manual placement is available and Companion test builds are shared in the project Discord. Blizzard determines its account policies. Review the project’s assessment when choosing a setup method. [Microsoft Store](https://apps.microsoft.com/detail/9PL4PW84Q90W) · [Portable Beta 5 and checksums](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.5) · [Account policy guidance](https://www.offhandwow.com/companion.html#account-policy)

## Compatibility and help

The addon targets Retail, Forever, Classic Era (including Hardcore and Season of Discovery), Burning Crusade Classic Anniversary, and Mists of Pandaria Classic. HUD and panel controls vary by client. Addons that manage protected action bars, unit frames or bags can retain control of those elements. A larger render canvas can increase GPU load.

**Why do login, character selection and loading fill both screens?** WoW draws them across the full game window. Addons cannot change that part of the engine. Enter the world to check gameplay placement. To keep startup on one screen, turn off **Auto-span WoW on launch**, use **Restore Window** if already spanned, and span after entering the world. [Photos and auto-span options](https://www.offhandwow.com/in-game-setup.html#loading-screen)

**Need to recover a panel or return to one monitor?** Start with **Recover Missing UI** for an off-screen element. The Help center also covers dimmed map scaling, restoring your previous HUD, and uninstalling Offhand or Companion. [Search the Help center](https://www.offhandwow.com/support.html) · [Return to one monitor or uninstall](https://www.offhandwow.com/support-uninstall.html)

For help with your own setup, include your WoW client, addon and Companion versions, display sizes and scaling, and the output of `/offhand diag`. On Discord, select **Offhand** in the **Start Here** channel. [Join Discord](https://discord.gg/J2P3SM6pAY) · [Report an issue](https://github.com/N4UX-GIT/Offhand-DualMonitor/issues)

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
