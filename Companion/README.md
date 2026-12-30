# Offhand Companion

Native Windows desktop companion application for the Offhand World of Warcraft add-on. See [Linux.md](Linux.md) for native Linux tester packages and the experimental Wine path.

## Language (Windows development build)

Companion follows the Windows display language by default. Use **Language** on
the dashboard to choose a different language, then select **Exit Companion**
and reopen it. Closing the dashboard can leave Companion in the tray.
Choose **Automatic (Windows)** to follow Windows again. This preference is
independent of WoW's language and your display plans.

The Windows build includes English, German, Spanish (Spain and Latin America),
French, Italian, Korean, Brazilian Portuguese, Russian, Simplified Chinese and
Traditional Chinese. English is the fallback for unsupported languages and
missing text. Hover over the span and restore buttons to see their English
names if your in-game guide uses those names. Commands and technical
identifiers stay unchanged. Windows may show its own dialogs and errors in
the system language.

The initial catalogs include machine-assisted translations and still need
native-speaker review. To correct a translation, edit the corresponding value
in `Companion/Locales/<locale>.json`. Keep the English keys, placeholders,
commands and line breaks intact. The normal `build.bat` embeds the catalogs
in the executable. No additional language files or downloads are required.

From the repository root, run `python tests/test_companion_localization.py`
to check coverage and guide labels. On Windows, run
`./tests/companion-localization.ps1` for language selection, profile controls
and scaled dashboard and span dialog checks using isolated settings.

## Choose one setup method

Use only one window-placement method: Companion (recommended on Windows),
FancyZones, or manual placement. These are alternatives. This document covers
Companion; the other methods do not require it. Keep the same choice in
`/offhand guide`, place the window, then return to that guide and click
**Reload UI**. Check Mainhand and choose **Confirm and use this layout** or
**Adjust alignment and scale**. Custom workspaces, named plans, themes and
backgrounds are optional after the standard setup works.

### Checking a manually positioned window (development source)

On Windows, Companion can measure which parts of the WoW client area land on
physical monitors while you position the window yourself or use FancyZones.
Use matching addon and Companion builds with manual window coverage support.
Leave **Auto-span** off, keep Companion's background monitoring active and
select the WoW client you are testing. Place the window, wait for two seconds
after Companion recognizes the client, then use `/reload` in WoW. Open the
wizard or `/offhand diag` to see coverage for that placement, including any
clipped edge and its depth in physical pixels. Repeat after moving the window,
even if you kept the same size. The addon reads a snapshot when its UI loads.

Companion uses the drawable area inside the window frame. It updates the
measurement on the next polling tick when the window or displays change.
Minimizing the game, pausing background monitoring or opening two WoW windows
from the same installation makes the measurement unavailable.

## Dashboard and setup order

**First setup** · [Get the addon](https://www.curseforge.com/wow/addons/offhand) · [Optional Windows Companion](https://offhandwow.com/companion.html#install) · [Manual and FancyZones](https://offhandwow.com/manual-spanning.html)

Enable the addon and enter the world. Open `/offhand guide` if needed.
Check the backup and save other UI profiles separately. Choose **Use Companion**
on Windows. When prompted, review your screens in Companion. Use **Swap screens**
if available or choose Mainhand. Click **Span WoW Now**. Return to WoW, reload,
confirm and follow any HUD prompts. Try **Open map on Offhand** if offered, or
drag the windowed map there. [Return to one screen](https://offhandwow.com/support-uninstall.html).

Span WoW Now and Restore Window are at the top. Configuration contains display
selection and **Test WoW Span**. System Status, Display Diagnostics and Activity Log are collapsed by
default; use Show when you need their details. Installed addon files do not
prove that Offhand is enabled for the active WoW client.

Follow the five first-time steps in Help, finish calibration in the same in-game
guide, arrange panels and verify a normal relaunch. Daily automation and custom
areas come afterward. The tray menu contains Pause/Resume background monitoring.

WoW draws login, character selection and loading screens across its full
window. In the world, your character should be centered on Mainhand. If
scenery and text both look blurry, click **Restore Window**, select
**Windowed** in WoW's Graphics settings, then click **Span WoW Now** again.

### Confirming a span (Windows development build)

Open Companion whenever you like. When you first click **Span WoW Now** or
**Test WoW Span**, check the selected WoW client in the reminder. Log in to
a character with Offhand enabled, select **Windowed** in Graphics and follow
`/offhand guide` → **Use Companion**. Choose **Confirm span** when the guide
asks you to span. For a test, choose **Continue to test** and review the layout.
**Cancel**, Escape or closing the reminder leaves the window unchanged.

The reminder starts enabled, including on upgrade. **Don't ask again** takes
effect after Companion verifies a successful span. For a test, you must also
choose **Keep span**. To turn the reminder back on, right-click the Companion
tray icon and choose **Show span confirmation again**.

While the reminder is enabled, **Auto-span WoW on launch** waits for you to
click **Span WoW Now**. For unattended launches, confirm a span with **Don't
ask again** selected and enable Auto-span. Restoring a window is always
available without this prompt.

Companion checks how much more memory Windows can commit before resizing
and can check again after a failed resize. This uses system totals only.
The check runs locally, takes no game process handle and does not track
other apps, close them or change Windows settings.

With less than 4 GiB of commit capacity remaining, a manual span offers
**Cancel**, **Check again** and **Span anyway**. Below 2 GiB, automatic
spanning pauses for that launch. Save your work, close unused apps and
try **Span WoW Now** when ready. These thresholds are provisional.
The memory warning stays active even when the setup reminder is off.

## Start with standard layout

**Standard layout is already selected for a new setup.** For two full monitors,
check both under **Span displays**, choose **Mainhand (game)** and click
**Span WoW Now** at the placement step. No custom workspace editor is needed.
The optional equal single-display split also belongs to standard layout.

Choose **Configuration → Test WoW Span** to check a new arrangement.
Check which display holds Mainhand (the game) and which holds Offhand
(your panels), then choose **Start test** to try the window for 20 seconds.
**Cancel** leaves the WoW window in place. If the span fits, choose
**Keep span** to send the layout to the addon. If it's new, type `/reload` in WoW afterward.
During the countdown, Companion pauses manual window coverage. After either
choice, active monitoring measures the settled WoW window on its next poll.
Choose **Undo**, press Escape or let the countdown expire to return WoW
to its previous window. Companion also attempts to undo the span if the
window or displays change, or if you exit Companion normally.
If Companion is forcibly terminated during the countdown, the previous addon
topology stays on disk. The live WoW window may remain spanned. Reopen
Companion and use **Restore Window** to return to a bordered window.
Companion remembers an unconfirmed local arrangement across launches. To
allow automatic spanning with it, choose **Keep span** or **Span WoW Now**.
Your selected settings remain available to adjust and try again.

Choose **Copy Display Diagnostics** to include the planned window's pixel area in a report.
After you start a test, **Activity Log** also shows how the planned size
compares with your current window. Both include gaps between the displays.

Custom workspaces are for an unequal split, a workspace covering only part of a
second monitor, or additional workspace areas. In the layout chooser, keep
standard unless you need one of these arrangements. Custom editors require the
explicit **I want custom workspace areas (optional)** choice. The second-monitor
custom option means a selected rectangle, not ordinary two-full-monitor setup.

Saved custom layouts are restored on launch. To return to full monitors, open
**Workspace layout (custom)…**, choose **Use standard display layout**, review
**Span displays** and **Mainhand (game)**, then span again and reload the WoW UI.
Named workspace plans remain saved. **Restore Window** alone does not change the
saved layout mode.

## Features
* **Optional Auto-Spanning**: Detects World of Warcraft launches and can span the game window borderlessly across your multi-monitor virtual desktop. This is disabled by default so a first launch cannot move WoW before the display selection is reviewed.
* **Addon Verification**: Validates that the Offhand add-on is properly installed in your WoW client's `Interface\AddOns` folder.
  It recognizes every supported Offhand TOC and reports the common accidental
  `Interface\AddOns\Offhand\Offhand` nesting explicitly.
* **Zero Console Flashing**: Compiled as a native Win32 subsystem application (`Offhand.exe`).
* **System Tray Integration**: Minimizes silently to the Windows notification tray with quick-actions and live status tips.
* **Built-in Guidance**: Hover dashboard controls for detailed tooltips, or use the `?` button (also available from the tray menu) for the complete setup, daily-use, Forever recovery, and troubleshooting guide.
* **Quiet Store Update Detection**: Store installations check
  availability through Windows Store services after startup, at most once every six hours.
  **Update available…** is a passive button, with no popup or automatic restart.
  Clicking it opens Microsoft Store, which handles installation. Portable
  installations retain their manual GitHub check.
* **DPI-Aware**: Full Per-Monitor V2 scaling ensures crisp fonts and accurate window positioning on mixed-resolution / mixed-scale setups.
* **Post-Span Render Resync**: After the exact borderless span is established,
  the Companion performs a one-pixel resize nudge and immediately restores the
  exact display bounds. This gives WoW a second ordinary window-resize event
  after the final style is active without reading process memory, injecting
  code, sending gameplay input, or changing the saved monitor topology.
* **Wine Process-Path Fallback**: If .NET cannot read `Process.MainModule`, the
  Companion retries with the limited-access Win32 image-path API implemented by
  Wine. WoW and the Companion must use the same prefix and the same Wine/Proton
  runner version; see [Linux.md](Linux.md). This improves Wine compatibility
  without claiming a native Linux build.
* **Exact Display Topology**: Persists Windows display identities, an explicit
  Mainhand role, and the actual rectangle of each selected screen. The addon no
  longer has to guess a layout from the combined window resolution.
* **Missing-Monitor Fail-Safe**: If a saved display is disconnected, spanning
  stops with a recovery message instead of collapsing WoW and its UI onto the
  remaining screen.
* **Super-Ultrawide Split**: An explicit one-display mode divides a 32:9/32:10
  display into equal game and workspace halves. It is never enabled implicitly.
* **Forever Layout Recovery**: While WoW is closed, mirrors the newest valid
  account and character Offhand SavedVariables into a guarded addon snapshot.
  This works around Forever beta builds that write `Offhand.lua` but fail to
  load it on the next client launch.
* **Forever Pre-Login Span**: Forever clients honor the configured launch delay
  before spanning their main window, including an explicit `0`-second option
  for users who need the final multi-monitor canvas before login.

The Companion does not have to remain open after a successful manual span.
Selecting **Exit Companion** leaves the current WoW window spanned. Background
operation is needed only for automatic spanning, active display-disconnect
recovery, topology-file repair, the current-session exact Restore Window
snapshot, and the optional Forever recovery bridge.

---

## Downloads & Distribution
* **Microsoft Store (recommended for Windows)**: Install the Store-signed,
  Microsoft-managed package from
  <https://apps.microsoft.com/detail/9PL4PW84Q90W>. Store installations receive
  updates through Microsoft Store.
* **`Offhand.exe`**: Ready-to-run standalone executable. No installer needed; uses the Windows .NET Framework.
* **`Offhand-Companion.zip` (portable and Linux/Wine alternative)**: The canonical
  runtime-only archive containing `Offhand.exe`, `README.txt`, and `LICENSE`.
  Source, build scripts, manifests, and development assets remain available in
  the repository and GitHub source archives. Microsoft Security Intelligence reviewed the submitted Beta
  18 executable and archives without retaining a malware detection. Microsoft's
  first Beta 19 review was also clean but was superseded during testing. The
  final Beta 19 executable and minimal archive, including the DPI-layout and
  topology-repair fixes, also passed hash-specific review. Edge may still
  call an unsigned standalone EXE **"not commonly
  downloaded"**; that is a SmartScreen reputation notice rather than an
  antivirus detection. Verify `checksums-sha256.txt`, and never disable security
  software to run Offhand.
* **Open Source Auditability**: 
  * Full source code is in `Source/Program.cs`.
  * To compile yourself, run `build.bat`. It uses the native Windows C# compiler (`csc.exe`) built into Windows 10 & 11.
  * Official releases include SHA-256 checksums. GitHub Actions builds may also include a build-provenance attestation when the release notes explicitly say so. See the project `SECURITY.md` for verification guidance and the complete behavior disclosure.
  * The GitHub release attachment is the canonical executable. Compiler metadata can give a source-checkout or locally rebuilt `Offhand.exe` a different hash even when its source is identical. Release packaging reuses one build across the standalone download and both Companion-containing archives.

## Choosing a running WoW client

When several WoW clients are open on your desktop, use **WoW client** above **Span WoW Now** to select
the window you want to extend. The list shows the window title, process name and PID. If the titles match,
you can find the PID on the **Details** tab in Windows Task Manager. **Span WoW Now**, **Restore Window**
and automatic spanning use that selection. Restore a spanned window before choosing another one.

With a single running client, the Companion can select it automatically. If a client you explicitly chose
closes, choose its replacement in the list. The selection applies to the running window. Clients using the
same WoW installation still share the addon's generated `Core\CompanionTopology.lua` file.

## Settings and shortcuts

The native companion stores settings in `%LOCALAPPDATA%\Offhand\OffhandConfig.ini`,
independent of the launch working directory. If no saved file exists, it reads the
legacy INI next to the executable. Changing an option saves to the new location.
Unreadable/unwritable settings are reported without terminating the application.
The auto-span delay is clamped to 0–60 seconds. The Companion does not register
system-wide shortcuts; manual Span and Restore buttons remain available.

These settings describe the C# companion; the PowerShell alternative has its own
controls and does not share the native application's preference file.

On a fresh install, **Automatically span WoW window on game launch is disabled**.
Use **Span WoW Now** for the initial setup after reviewing the selected displays.
Enabling auto-span is an explicit preference and is remembered on later launches;
updating the Companion does not overwrite an existing saved choice.

In the 2.1.5 source, Store installations schedule a quiet availability check
30 seconds after the dashboard first opens, then at most once per day, including
while running in the tray. A package-local `StoreUpdateCheck.ini` stores only the
build, last attempt time and result, separately from layout preferences. Failed
checks also count toward the same six-hour interval. Unavailable Store services never block
Span or Restore and are explained only in the update button tooltip. Cached
availability survives restarts but expires after one day and does not carry over
to a different build. Preview/diagnostic builds skip automatic checks.

**Store Updates** becomes **Update available…** only when Microsoft reports an
update. Both open the official product page (`9PL4PW84Q90W`); the Companion does
not download/install updates, restart itself or contact GitHub in this channel.
Microsoft Store's own automatic update settings continue to apply. For releases
through 2.1.4, the Store button simply opens this page without an availability
query. In a portable installation, **Check for Updates** makes one HTTPS request
to the official
`N4UX-GIT/Offhand-DualMonitor` GitHub Releases API. Beta portable installations
consider both published beta/prerelease and stable Companion builds; stable
portable installations ignore prereleases. Release metadata carries the actual
Companion version, so a later addon-only release that reuses an existing
Companion does not create a false update prompt. The exact matching GitHub
release page opens only after an update is found and the user confirms.

## Display selection and topology

### Display diagnostics (development source)

The dashboard uses the window width and sizes its status text to fit. Each
section has a keyboard-accessible **Show/Hide** control; collapsed state is
remembered in Companion settings. **Activity Log** starts collapsed. Span,
Restore and Pause remain outside collapsible sections, and the footer controls
stay outside the scrolling content. The window can be resized or maximized.

The **Display Diagnostics** card shows the selected Mainhand and Offhand displays'
active Windows color modes and scale percentages. An HDR-capable display operating in SDR is shown
as **SDR, HDR available**. A selected HDR/SDR pair gets an advisory about possible
excessive brightness or washed-out colors. The advisory does not block spanning.

Different Windows scales, such as 100% and 150%, are shown as informational.
Equal scales above 100% are also displayed. These are supported configurations;
they do not by themselves indicate blur or a geometry problem. Windows scaling
is distinct from physical monitor pixel density and WoW's UI/render scale.

**Display Troubleshooting** explains comparisons with Auto HDR or RTX HDR disabled
for WoW, followed by a Windows HDR-off comparison if needed. The dialog can open
Windows Display Settings. **Copy Display Diagnostics** copies the current modes,
selected output identities, bounds, scale percentages and query details for a
support report. Scaling guidance covers native resolution, Restore/Span
comparisons and an optional temporary equal-scale comparison.

Detection refreshes with the existing monitor poll, display-selection changes,
before spanning, and when diagnostics are copied. It reads Windows output state;
it does not detect game HDR conversion, measure brightness, perform tone mapping,
or change Windows/game/driver HDR or scaling settings. If an output cannot be matched or an
API is unavailable, its mode is reported as unavailable. Legacy advanced color
queries that cannot distinguish HDR from wide color also remain unavailable.
Failed scale queries remain unavailable rather than assuming 100%.
One-display split mode never triggers a mixed-output or mixed-scale advisory.

This is a source feature awaiting a new Companion candidate and mixed HDR/SDR
and mixed-scale hardware validation. The frozen public Beta 20 download does not include it.
See [implementation and QA notes](../docs/COMPANION-HDR-DETECTION.md).

Normal Offhand operation uses exactly two checked displays. Select the display
that should contain the 3D world and Blizzard combat UI in **Mainhand (game)**;
the other selected display becomes the Offhand workspace. Monitor choices are
stored by Windows device name rather than transient list position, so a display
order change does not silently swap roles.

For one 49-inch or similar 32:9/32:10 display, check only that display, enable
**Single-display 32:9 split**, and choose whether the game belongs on the left
or right. For a 32:9 Mainhand plus a separate workspace monitor, leave split
mode disabled, select both screens, and choose the 32:9 screen as Mainhand.
The one-display split is currently an equal 50/50 division. Exact Companion
topology is authoritative, so the in-game seam slider is disabled in this mode
and does not resize the two native rectangles.

When spanning, the Companion writes the exact normalized game and workspace
rectangles to `Core\CompanionTopology.lua`. This supports side-by-side, stacked,
portrait/landscape, unequal resolutions and heights, negative Windows desktop
coordinates, and ultrawide Mainhand displays without hardcoded resolution
presets. If WoW had already loaded the character UI when **Span WoW Now** was
clicked, use `/reload` once so the addon reads the new snapshot.

Then open `/oh`, follow the first-time guide, and complete the calibration
wizard. On Forever and Retail, its final step is **Create Mainhand HUD Layout**.
Press it outside combat with Blizzard Edit Mode closed, then reload when
prompted. Offhand creates and selects a Mainhand-safe copy of the active
Blizzard layout while preserving custom-positioned entries. The in-game
**Recovery & Preview** card can refresh or rebuild that generated layout later.

Offhand currently accepts exactly two physical displays, or one display in
explicit split mode. Selecting more screens is rejected instead of guessing
which should become the workspace.

## Forever SavedVariables recovery

The Companion remembers the last detected WoW installation. When that client
closes, or when the Companion starts from the installed addon's `Companion`
folder while WoW is already closed, it finds the newest valid account-wide
`Offhand.lua` and the valid character files belonging to that account under
that installation's `WTF` folder.
It atomically generates `Core\ForeverState.lua`, retaining the previous copy as
`ForeverState.lua.bak`. The generated Lua is guarded to interface versions
16000–16999, so it is inert on other WoW clients.

WoW must be fully closed before the Companion reads or updates this snapshot.
The addon consumes each generated version once per client session, then uses its
versioned session CVar fallback for subsequent `/reload` operations. The fallback
captures the complete Offhand account and character state without executing serialized code.
Each reload advances a revision stored in both the ordinary SavedVariables table
and the fallback. If Forever loads that revision normally, the standard table is
authoritative and the fallback stands down automatically; this makes the recovery
path compatible with a future client-side fix. With multiple
accounts or characters, the most recently written valid account snapshot is
selected. Character snapshots remain separate in a versioned payload. The addon
applies only a record matching the current player GUID; otherwise it preserves
the current character's disk data. Unknown or recreated identities cannot inherit
another character's selected settings profile or HUD. The addon also rejects
mismatched character assignments from older Companion bridges.

Deploy the addon guard before updating the Companion. Older addons can use the
generated matching-GUID compatibility assignment when identity is available
during file loading, but require the updated addon to recover identity that
becomes available later. The persistence diagnostics field `bridgeCharacter`
reports `used`, `unmatched` or `not-used` separately from account recovery.

Run `tests/companion-forever-recovery.ps1` for the focused cross-language bridge
fixture and `lua tests/forever-cvar-persistence.lua` for legacy and revision cases.

This bridge is a compatibility fallback for a SavedVariables loading defect
reproduced on an earlier Forever 1.60.1 build. Its necessity on newer builds is
being revalidated. Prefer a cold-launch test with the Companion fully exited;
`/offhand diag` reports which persistence source actually initialized the
session. Keep the Companion running through WoW shutdown only when that test
shows the bridge is still required.

## Restore Window

Use the Restore Window button to return WoW to a bordered window. The Companion remembers
the bounds before its first successful span of a window and fits restored bounds
inside a monitor's work area. If no bounds were remembered, it uses a window up to
1920x1080 on the primary monitor, reduced to fit. Remembered bounds last for the
current Companion session only.

A successful restore pauses automatic spanning for that WoW process. Click Span
Now to resume, or launch a new WoW client. Restarting the Companion clears this
temporary pause. If one of a saved pair is absent, the Companion refuses to
span and the addon's stale-topology guard restores a full-window viewport. This
makes a travel/single-monitor launch recoverable without navigating a shrunken
quarter-size interface.

Restore checks both Win32 results and the resulting bounds before reporting
success. If the requested move fails, it attempts to restore the previous style
and bounds and reports the failure. A manual restore also asks Windows to return
keyboard focus to WoW; if Windows refuses that focus change, click the restored
WoW window once.

If spanning reports Windows error 5 while removing the borders, Windows has
blocked one process from controlling the other. Close both programs and launch
WoW and the Companion at the same privilege level. Prefer running both normally;
only elevate the Companion when WoW must also run as administrator.

To minimize antivirus heuristic overlap, the Companion does not create Windows
startup entries or inspect process security tokens. If WoW is intentionally
configured to run as administrator, launch the Companion at the same privilege
level only for that session; normal launches are preferred.
