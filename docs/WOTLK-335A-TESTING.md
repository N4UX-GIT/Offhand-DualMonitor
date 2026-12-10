# Wrath 3.3.5a compatibility tests

## Warmane Windows test candidate

The Warmane report shows Store Companion `2.1.9-beta.6`, addon Beta 49
and WoW `3.3.5 / 12340 / Jun 24 2010 / 30300`. Companion listed
`World of Warcraft · Wow` and reported **Layout sent to WoW** for two
1920×1080 displays with Display 1 as Mainhand. After reload, Step 4 still
reported a window mismatch. The Store build can write a layout for that
process, but only selects its build-12340 window handling for Ascension.
The screenshots do not contain native window measurements.

The paired Warmane Companion recognizes `Wow.exe` with Windows file version
`3.3.5.12340`. A separate Windows file-read regression reproduced a timing
failure in the first private candidate. Test 2 listens for the next marker
read as soon as it has handled the previous one. The reporter subsequently
confirmed the spanned UI and that action bars returned on Restore Window.

A later full-screen screenshot shows the French welcome page with its title
bar visible and its **Commencer** button below the screen. The reporter had
clicked **Span WoW Now** on Step 1. The guide's pre-span bounds and the
installed candidate are unknown. Test 3 added guide sizing controls. Test 4
also addresses an unfinished manual calibration that kept taking the reporter
back to the wizard when they typed `/offhand guide`. Test 5 makes the guide's
size controls available on all supported clients and adds checks for the
completed-setup, chat and buff reports below. Tests 3–5 use the Test 2 Companion.

1. Close WoW and exit Store Companion from its tray menu. Extract the entire
   Test 5 ZIP. Back up the previous addon outside the AddOns folder, then
   copy `AddOns\Offhand` into the Warmane installation's `Interface\AddOns`.
   Keep your existing SavedVariables.
2. Run `Companion\Offhand.exe` from the extracted folder. Its title must
   include **Warmane Step 4 Test 2**. Start one Warmane client in Windowed
   mode and select **Wow (Wrath 3.3.5a)** in Companion. In game,
   `/offhand diag` should show `beta50-setup-test5`.
   Open `/offhand guide` and check that **Commencer** is visible on the French
   welcome page. Use the **−** and **+** buttons in the title bar to adjust
   the size of the guide. To reproduce the report, leave Step 1 open,
   click **Span WoW Now** in Companion and check the footer before reloading.
   Choose **Commencer** and check that the footer stays reachable after
   advancing and going back.
3. For the reported setup, keep both 1920×1080 displays selected and Display 1
   as Mainhand. Resume Step 4, click **Span WoW Now** in Companion and
   **Reload UI** in the guide. Leave Companion running through the reload.
   Check that the world is on Mainhand, the minimap is round and the pointer
   lines up on both screens. Confirm the layout and continue to Step 5.
4. Click **Restore Window**, type `/reload`, and compare the window position,
   size, borders and HUD with their starting state. If Step 4 stays locked,
   capture the Companion client label and status plus the **Wrath window**
   and **Topology** lines from `/offhand diag` before restoring. If the picker
   lacks the Wrath label, record the Windows file version of the running Wow.exe.

### Switching from an unfinished manual calibration

1. With manual placement confirmed and calibration in progress, note the
   current calibration step. Type `/offhand guide` and choose to continue
   calibration. Verify that the wizard opens at the same step.
2. Type `/offhand guide restart` and cancel the confirmation. Verify that
   your calibration step and placement method are still available.
3. Run the command again and confirm. The welcome page should open. Choose
   **Start setup**, select Companion, and proceed through window placement.
   After the guide's required reload, check that setup follows the Companion
   route. Your saved profiles, HUD layouts and calibration values should
   still be present.

### Relaunching after completing setup

The reporter completed setup with Test 2 and saw the guide again after
**Exit Game** and a relaunch without a span. In a cold-start simulation, both
the Manual and Companion routes retained completion when the two native
SavedVariables tables were saved and loaded. An old Companion layout could
still prompt a Manual user to place the window again. Test 5 corrects that case.

1. With the existing profile and character, capture `/offhand diag` after
   finishing setup. Note the placement method and one distinctive saved value.
2. Use **Exit Game**. Relaunch the same installation, account and character
   with automatic spanning off. Before pressing Span, restarting the guide
   or using `/reload`, capture any prompt and `/offhand diag` again.
3. Compare the **Wrath saved state at UI load** line with the current setup
   status and the value from step 1. A completed Companion setup may request
   the saved window placement again. After applying the span, verify the
   existing calibration and panel placement.

### Chat windows on stock Wrath

The French screenshot shows the Combat Log filters and overlapping message
text. To distinguish docked tabs from two floating windows, run
`/offhand diag chat` while the overlap is visible. Capture the selected tab
and the `ChatFrame1` and `ChatFrame2` lines, including visibility, dock
membership and anchor. Then switch between General and Combat Log and
check whether each displays only its own messages. Keep any deliberately
detached window in its existing position for this comparison.

### Dominos and Bartender4 action bars

For the Test 6 addon-only update, exit WoW, back up the old Offhand folder
outside AddOns, and copy the ZIP's `Offhand` folder to `Interface\AddOns`.
Keep the Test 2 Companion and existing WTF settings. Reapply the span
and reload to refresh the Companion layout after installing the addon.
The candidate line in `/offhand diag` should read `warmane-bars-test6`.

The Warmane reporter confirmed the Test 5 UI and span. Their capture shows
a 3840×2160 canvas with two 1920×1080 displays in the upper half. Dominos
1.16.2 positions numbered bars relative to UIParent. Bartender4
4.4.2-12-g94f3b58 also uses UIParent for its action bars. A bottom anchor
can therefore lie below both monitors. The screenshot does not include the
providers' versions, anchors or visibility.

Test 6 temporarily moves a numbered, screen-anchored bar fully outside
both display rectangles into Mainhand on stock Wrath with a standard
Companion span. The provider controls its own buttons, visibility and profile.
Test Dominos and Bartender4 separately on the same character. With each
enabled, check the bars and normal keybinds before Span, after Span and
reload, and after Restore Window. Check paging and entering/leaving combat.
If a bar still disappears, capture `/offhand diag bars` while spanned and
after Restore. The report includes the loaded versions and each recognized
bar's visibility, alpha, rectangle in UIParent units, and whether Offhand
adjusted it. On December 10 the reporter confirmed both Dominos and Bartender4
action bars work with Test 6. The Warmane investigation is closed for Beta 50
and Companion beta 7 preparation. The installed bar versions, individual
combat and paging checks, and cold-start disk contents were not reported.

## Install

1. Copy the `Offhand` folder directly to `Interface\AddOns\Offhand`.
2. Confirm `Offhand.toc` is directly inside that folder.
3. At the character screen, confirm Offhand is enabled without selecting
   **Load out of date AddOns**.
4. Enable Lua errors with `/console scriptErrors 1`, then restart or `/reload`.

## Beta 47 setup and calibration, December 2, 2026

On CoA build `12340` with DragonUI 3.0, the published Beta 47 addon detected
that the saved span did not match the single-monitor window. **Window Setup**
opened the guide. **Start setup**, **Use Companion**, **Already installed** and
**Place WoW** advanced to the placement page.

Windows Companion 2.1.9-beta.6 spanned the selected CoA window across a
2560×1440 Mainhand on the right and a 1440×2560 workspace on the left.
After **Reload UI**, the guide confirmed the span and Companion version.
**Adjust alignment and scale** opened seam calibration. Advancing with zero
bottom offset and 70% UI scale, then choosing **Create Mainhand HUD Layout**,
produced the “Offhand Mainhand” preset. Offhand reported 35 HUD systems moved
and confirmed that it saved the configuration. Companion subsequently confirmed
**Restore Window**. This run used a copy of an existing profile.

## Conquest of AzerothCore, Windows QA14

For subsequent DragonUI 3.0 development and the CoA settings audit, see the
[DragonUI preset workflow and test results](COA-DRAGONUI-QA.md).

When upgrading from an active span, use the previous build's Restore Window button and reload
first. Exit CoA and any running Companion or older span helper. Extract the
contributor ZIP. If upgrading, move any old `Offhand` and
`Offhand_CoAWindow` folders to a backup outside the game's AddOns directory.
Copy only `AddOns\Offhand` into the CoA installation's `Interface\AddOns`
folder. Run the paired `Companion\Offhand.exe` from the extracted package.

Select the CoA client, displays and Mainhand in Companion. Use Companion
geometry in Offhand. Click **Span WoW Now** and type `/reload` in game.
Click **Restore Window** and type `/reload` to return to the starting window.
The main addon checks the window during the normal UI load. For a standard
two-display span, Companion preserves CoA's aspect by adding any extra drawable
area outside the visible regions. Keep your usual game resolution. Count the
loading screens, check that the minimap and portrait stay round, and try the
pointer on both displays. Restore should return the original window and HUD.
For a cold-launch test, enable auto-span and leave Companion running before
starting CoA. QA11 uses zero delay for CoA when the user has never saved a
delay. If you previously saved a delay, **0** reproduces the timing tested
here. Enter the world normally and check the HUD on Mainhand at first login.
QA12 pairs its updated single-folder addon with the QA11 Companion. See the
[QA11 first-login and Restore results](COMPANION-CLIENT-MATRIX.md#coa-qa11-cold-launch-with-no-saved-delay).
The earlier
[QA8 live results](COMPANION-CLIENT-MATRIX.md#coa-single-folder-qa8-26-november-2026)
cover both window modes, first login after auto-span and stale measurements.

### First-run guide, calibration and World Map

The QA12 archive blocked **Next** on the display-mode page when both
**Windowed Mode** and **Maximized** were checked. QA13 accepts that
combination on CoA's Companion route. On 26 November 2026 the corrected
guide passed in Windowed (Fullscreen) on build 12340 through Detection,
Placement, Seam, Scale and Workspace Ready.

With a matching two-monitor plan already loaded, the entire placement guide
was visible immediately after the first Span, before the addon placed the
world. Its center measured within one pixel of (1280, 720) on the 2560 × 1440
Mainhand. The plan only positions the guide. The normal reload supplies the
current measurements for placement confirmation. With the packaged empty
plan, the player can use **Span WoW Now** and type `/reload` directly.
That path also reached a fully visible confirmation with the world still
spanning the canvas. An initial empty plan or changed monitor selection
cannot predict the Mainhand rectangle before this reload.

The Dwarven Outfitters quest area covered its numbered map pin on Mainhand
and after dragging to Offhand, reopening and reloading. Restore reproduced
the same window handle, outer and client rectangles (2560 × 1440 at 0, 0),
and Win32 style (0x94000000). Both video options remained checked. After
the Restore reload QA13 still displayed its saved-layout mismatch notice.

### QA14 Restore notice

On 26 November 2026, a fresh CoA 3.3.5.12340 process started with the saved
span plan, no current Companion observations, and a single 2560 × 1440
borderless window. The addon displayed the expected mismatch warning.
After Span and one UI reload, the addon accepted the span and placed the
world on Mainhand. After Restore and one UI reload, two advancing native
measurements identified the intentional Restore. The world filled the
original window and the warning stayed closed. A further UI reload also
passed with fresh Restore measurements. The handle, style, client area and
outer rectangle matched the starting window.

On 26 November 2026 the QA12 Companion route passed in CoA 3.3.5.12340 in
ordinary Windowed mode. The live run used an existing installation with
first-run setup progress reset and a tracked, incomplete Dwarven Outfitters.
The Mainhand was 2560 × 1440 on the right of a 1440 × 2560 portrait display.

1. From the welcome page, select Companion, choose the already-installed
   option and confirm Windowed mode. Click **Span WoW Now** in Companion,
   acknowledge Span in the guide and use its **Reload UI** button once.
2. Confirm the displayed placement and start calibration. With this build
   the guide reached confirmation on the first reload. Its confirmation and
   calibration launch pages centered on Mainhand once the addon read the
   paired window measurements.
3. Complete Detection, Placement, Seam and Scale. The world moved to
   Mainhand, the seam guide toggled on and off, and the dialog stayed
   centered during live HUD scale previews. Finish displayed Workspace
   Ready and the completed state survived a UI reload.
4. Open the World Map with quest objectives shown. The blue quest area
   covered the numbered pin on Mainhand, followed the map to Offhand at
   its larger scale and remained aligned after closing, reopening and
   reloading. This run covered one tracked quest while out of combat.

### Earlier QA7 addon and QA5 Companion

Extract both folders from the QA7 addon archive into `Interface\AddOns` and
use the QA5 Companion. Enable Offhand and select Companion geometry. The
`Offhand_CoAWindow` folder contains a helper that loads automatically.

Test in ordinary **Windowed** mode. Use **Span WoW Now**, then `/reload`.
Allow six seconds after the UI loads for the second window measurement.
Check that the world and HUD occupy Mainhand. Use **Restore Window** and
`/reload` and compare the result with the starting window. With auto-span
enabled, also check the first login after the Companion spans the game at
the login screen.

The QA6 manual Span and Restore tests also passed in **Windowed (Fullscreen)** on CoA
3.3.5.12340 with a landscape Mainhand and a portrait workspace on the left.
Players already in that mode can keep it and use the same Companion buttons
and normal UI reload. Restore returns the original borderless window.
The [client matrix](COMPANION-CLIENT-MATRIX.md) records the world, HUD and
pointer measurements, plus the separate ordinary Windowed first-login test.

### CoA Video > Display settings

| Windowed Mode | Maximized | CoA test coverage |
| --- | --- | --- |
| Checked | Unchecked | Ordinary Windowed. Use this for first-time setup. |
| Checked | Checked | Windowed (Fullscreen). Manual Companion Span and Restore passed with an existing profile. |
| Unchecked | N/A | Exclusive fullscreen is outside the supported workflow. |

The contributor screenshot shows ordinary Windowed at 2560 × 1440 (Wide),
Disable Resize off, Use UI Scale on at 0.84, Hardware Cursor and Vertical Sync
on, Triple Buffering and Reduce Input Lag off, and foreground/background caps
of 200/30 FPS. These are reference values from the screenshot. QA did not
sweep these controls or establish 0.84 as a required scale.

Leave Disable Resize unchecked for the contributor baseline. Its effect when
checked has not been isolated. Keep the current resolution and graphics
preferences. CoA's display API reported 1024 × 768 during a measured
4000 × 2560 span, so validate the actual window, world and pointer on both
displays. If alignment differs, record the starting UI scale, Hardware Cursor
state and Windows scaling per display before changing anything.

The shared first-run guide checks for `gxWindow=1` and `gxMaximize=0`.
It can prompt a borderless user to switch to ordinary Windowed, even though
the configured CoA Companion workflow passed with Maximized checked.

## Conquest of AzerothCore, Windows QA 3 and 4

Use the `conquest-qa3` addon with the `conquest-qa4` Companion for the
QA4 dashboard guidance. The addon includes the
cold-login minimap fix. The Companion also skips Forever recovery when CoA
exits. Earlier QA2 installations can retain recovery files from previous runs.

On Windows build 12340, put the addon's `Offhand` folder in `Interface\AddOns`. In the
Companion, select the running Conquest client, both displays, and the intended
Mainhand. Use the Companion geometry option if you previously chose Manual.

1. Start Conquest in **Windowed (Fullscreen)** and click **Span WoW Now**.
2. In the game, type `/reload` to load the new layout. If the window visibly
   covers both displays and the world still stretches across them, use
   `/offhand coaspan` to confirm the span and place the world and HUD. A UI
   reload clears that confirmation.
3. Click **Restore Window** to return to the original borderless monitor.
   Type `/reload` in the game to release the HUD placement. On this build the
   UI reports the same 4:3 canvas both before and after the window resize.

Ordinary Windowed is the Retail control. On the tested CoA build and layout,
the native span and Restore worked, but the world still covered both displays
after a normal reload. The tested fallback uses Windowed (Fullscreen).

For automatic spanning, enable **Auto-span WoW on launch** in the Companion
before starting CoA. The 15-second delay was tested. When the game has visibly
spanned before character login, enter the world and type `/offhand coaspan`.
If Offhand asks you to reload, use `/reload` and repeat the command. After
**Restore Window**, use `/reload` to return the world and HUD to the primary.

The offset portrait/landscape test passed for world bounds, the native player
frame, minimap, action bar, pointer input and two borderless restores.
Bartender4 bar 1 kept its own anchor and local scale in the out-of-combat
QA3 test. Its on-screen position changed with the shared UI scale and
returned after Restore and reload. Combat and other HUD replacements remain
separate tests.

## Conquest of AzerothCore, Windows QA 1

The downloaded `Ascension.exe` carries original filename `WoW.exe` and file
version `3.3.5.12340`. Confirm the running build with
`/run print(GetBuildInfo())`. The paired QA builds are based on addon
`2.1.5-beta.42` and Companion `2.1.9-beta.4`. Their archive names include
`conquest-qa1`. Record the archive hashes to distinguish them from the releases.

1. Exit the contributor's span helper, including its tray or background instance,
   and close any other Companion. Keep the contributor's addon folder as a
   backup outside AddOns. Extract the QA addon to the flat game install beside
   `Ascension.exe`, under `Interface\AddOns\Offhand`. Extract the paired
   Companion ZIP to a separate folder.
2. Start the game in Windowed mode and open the test Companion. Keep automatic
   spanning off. Confirm it lists the game window and reports the installed
   addon. If it does not, record the Companion Activity Log and stop here.
3. Log in and capture `/offhand diag full` before spanning. Use **Span WoW Now**,
   then `/reload` to read the topology. Capture the same diagnostic. Compare the
   expected dimensions, live dimensions and UI canvas with the actual two
   displays. Check that the minimap stays round and clicks land under the pointer.
4. Use **Restore Window**, capture the diagnostic again, and check that the
   workspace no longer occupies the second monitor. Repeat Span and reload
   before continuing with the panel, combat and persistence checks below.

The contributor prototype identifies itself as Beta 36 and documents Ascension
setup, a separate Windows span helper and render-size controls. Its guide
describes a stretched image when the render size stays on one monitor. The
November 26 Conquest runs measured native screenshot size, input, HUD placement
and Restore on offset landscape and portrait displays. Use a Companion build
that recognizes `GxWindowClassD3d` when repeating the live QA.
[Conquest live results](COMPANION-CLIENT-MATRIX.md#26-november-2026--conquest-with-the-official-addon-and-companion)

## Required checks

### PvE Mode buff regression check

On CoA 3.3.5.12340 the QA6 addon and QA5 Companion reproduce the flicker in
ordinary Windowed mode before Span, while spanned, and after Restore.
CoA and Offhand repeatedly assign different anchors to the same buff frame.
While spanned, the native anchor can land outside the visible monitors.
The [live comparison](COMPANION-CLIENT-MATRIX.md#coa-pve-mode-buff-flicker-26-november-2026)
records the cause and control run. With QA7, repeat all three phases and
check that the icon remains visible on Mainhand. While a temporary weapon
enchant is active, also check its icon, spacing and timer as it expires.
The [QA7 measurements](COMPANION-CLIENT-MATRIX.md#coa-qa7-buff-placement-26-november-2026)
cover PvE Mode before Span, while spanned and after Restore in both ordinary
Windowed and Windowed (Fullscreen). Both runs checked native enchant anchors.
The visible icon, spacing and expiry of an active weapon enchant still need a live test.

### Warmane buff placement

On stock Wrath build 12340, the client anchors `BuffFrame` to
`ConsolidatedBuffs` every rendered frame while neither weapon has a temporary
enchant. Older Offhand builds also repositioned `BuffFrame` because their
exception depended on CoA's `VanityBuffs`. The Lua regression now checks that
native aura updates schedule no Offhand layout, and that Span and Restore move
only the default aura root. [Pinned Wrath FrameXML](https://github.com/tekkub/wow-ui-source/blob/c4e0255fc574598428ee1c25f160ab949798bc98/FrameXML/BuffFrame.lua#L381-L405)

On Warmane, track one named long-duration buff near the minimap before Span,
after Span and reload, and after Restore. Check whether its position changes
while its duration counts down. With a temporary weapon enchant, check its
icon and timer beside the buffs and watch the row when the enchant expires.
If two icons remain visible, record the tooltip name of each and which addon
owns each frame, if known. Acceptance on the reporter's client remains open.

### Compatibility checks

1. Log in with no Lua error and run `/offhand diag`.
2. Confirm the legacy diagnostic reports interface `30300`. Record whether
   the timer is `compat` or `native` and which physical-size source is in use.
3. Open `/offhand`, complete the wizard, and reapply the layout.
4. Verify that the 3D world is confined to Mainhand and the workspace canvas is
   confined to Offhand.
5. Open, move, close, and reopen the World Map, Character frame, and every bag.
6. Verify action bars, player/target frames, party frames, chat, minimap, and
   tooltips remain clickable and inside the intended physical monitor.
7. Enter combat, open/close only normally permitted panels, leave combat, and
   confirm deferred layout changes recover without a blocked-action warning.
8. Run `/reload` and repeat the panel-position and `/offhand diag` checks.
9. Log out normally and confirm SavedVariables reload on the next login.

## Reporting

Include the first complete Lua error, the full `/offhand diag` output, window
pixel dimensions, Mainhand dimensions and side, UI scale, and whether the error
occurred on login, `/reload`, opening settings, or opening a specific panel.

Record which checks passed on CoA and which still need a live run. For a
portrait-display report, also record the display connection and orientation.
