# macOS helper (experimental)

*Offhand and Offhand Companion are designed and made by **N4UX**.*

The Companion is a Windows application. On a Mac, `Companion/macOS/offhand-mac.js` does the two things
the addon needs from it:

- **It writes `Core/CompanionTopology.lua`**, the exact display layout, in the same schema 1
  (`DUAL_DISPLAY`) format the Windows Companion writes. The addon needs no Mac-specific code.
- **It stretches WoW's window across your two displays.**

It runs with `osascript`, which is built into macOS, so there is nothing to install or compile.

**Status: untested on a Mac.**
- Its layout logic is tested on every build: `tests/mac-helper.test.js`, plus
  `tests/mac-helper-topology.lua`, which runs its files through the addon's own `Viewport`.
- The part that talks to macOS has not been run on a Mac yet.
- Reports from Mac players are what will move it forward (see Testing below).

## Before you start

1. **Let one window cover two displays.** Open System Settings → Desktop & Dock → Mission Control,
   turn off **Displays have separate Spaces**, then log out and back in. With it on, macOS keeps every
   window on one display, and the helper stops and tells you so.
2. **Run WoW in windowed mode.** In Options → Graphics → Display Mode, choose **Windowed**, not
   Fullscreen.
3. **Allow window control.** The first time the helper moves WoW, macOS asks to let your terminal
   (Terminal or iTerm) control your computer. Allow it under System Settings → Privacy & Security →
   Accessibility. Writing the layout file needs no permission.

## Install it as an app (optional, no certificate needed)

`build-mac-app.sh` builds **Offhand Helper.app** on your own Mac. It uses only tools macOS ships with:
`osacompile`, `PlistBuddy`, `sips` and `codesign`. You don't need Xcode or an Apple Developer account.

```sh
sh build-mac-app.sh          # puts "Offhand Helper.app" in your Applications folder (~/Applications)
```

- **Why build it yourself:** an app built on your Mac isn't marked as downloaded, so it opens with no
  "unidentified developer" warning. A downloaded app built elsewhere would be blocked without a paid
  certificate.
- **Run the build with `sh` from Terminal.** Double-clicking a downloaded script is itself blocked.
- **Credit:** the app is credited to N4UX in Finder's Get Info, its About box and the Accessibility
  prompt. It carries a free local signature, so macOS's "developer" field stays empty; only a paid
  certificate fills that.
- **Rebuilding:** after a rebuild (a new version of the helper), macOS may ask for Accessibility
  permission again.

Double-click the app to span WoW. Its messages appear in a dialog instead of Terminal. Any option below
still works from Terminal.

## Use from Terminal

Save `offhand-mac.js` anywhere, open Terminal in that folder, and run:

```sh
osascript -l JavaScript offhand-mac.js --list      # your displays and their numbers
osascript -l JavaScript offhand-mac.js             # asks which display is Mainhand and which is the workspace
```

Then type `/reload` in WoW. `/offhand diag` should report the topology as READY.

### Options

| Option | What it does |
|---|---|
| `--main 1 --workspace 2` | Picks the displays without asking (numbers from `--list`). |
| `--wow "/path/to/World of Warcraft/_forever_"` | Your WoW folder, if it isn't `/Applications/World of Warcraft/_forever_`. |
| `--dry-run` | Shows the file and the window size without writing or moving anything. |
| `--no-move` | Writes the file only; you place the window yourself. |
| `--process "<name>"` | WoW's process name, if it isn't found by default (any name containing "World of Warcraft"). |
| `--restore` | Puts back the addon's packaged inert file and shrinks WoW onto the main display. Then `/reload`. |

## What it does differently from Windows

- **Retina and non-Retina together.** macOS draws a window at one backing scale: the scale of the
  display holding most of the window. The helper converts every rectangle to WoW's pixels at that scale,
  which is the size the addon checks against. The other display shows the game resampled, so it looks
  softer; the helper says so when it happens.
- **Title bar.** A windowed Mac game keeps its title bar. The helper measures it (a standard window's,
  from AppKit) and describes the area WoW actually draws in, below the bar, rather than the whole window.
  If the workspace is the upper display, its top strip sits under the bar.
- **Two displays only, for now.** Workspaces B and C, flexible layouts, the single-ultrawide split, and
  L-shaped clipping (macOS has no window regions) are not covered.
- **Display names.** Displays are named `MacDisplay<id>` from macOS's display ID, with the display's
  name as its identity.
- **Version label.** The file says `companionVersion = "macOS helper 0.1.0"`. That isn't a release
  number, so the addon records the version as unknown and never shows its outdated-Companion warning.

## Testing (Mac players, please report)

On Offhand's Discord, report your macOS version, your displays (`--list`), and the output of each step:

1. Run `--dry-run`. Do the display list and the sizes look right?
2. Run it for real.
   - Does WoW's window move and cover both displays?
   - If not, the helper prints where macOS put it. Copy that line.
3. In WoW, run `/reload`, then `/offhand diag`.
   - Is the topology READY?
   - Is the game on the right display, and is the workspace usable?
4. Run `--restore`, then `/reload`. Is WoW back on one display, with the span off?

## Running it again

- **The layout file stays.** Run it again only after your displays change, or after Offhand updates. An
  update (CurseForge included) puts back the empty file.
- **The window may need it each time.** Whether macOS keeps WoW spanning across restarts is still to be
  tested. If it doesn't, double-click the app, or run the script again after starting WoW.

## Offhand Companion for Mac (native app, experimental)

`Companion/macOS/App` is the native SwiftUI app with a dashboard and menu-bar icon. Downloaded test packages use an ad-hoc signature. The included player guide covers first launch.

The macOS 15 and 26 jobs build universal packages targeting macOS 13. CI unpacks each ZIP, checks both executable architectures and launches the app on Apple silicon and Intel. The JavaScript helper above retains its original two-display workflow.

### Build it

1. Install Apple's command-line tools once (about 1 GB). In Terminal:
   `xcode-select --install`
2. In Terminal, go into this folder and run the build script:
   `cd path/to/Offhand/Companion/macOS`
   `sh build-app.sh`
3. The script:
   - runs `OffhandCoreChecks`, which checks the layout code against the same fixtures the addon's tests use;
   - compiles the app;
   - puts **Offhand Companion.app** in `~/Applications`, marked as made by N4UX.

### Use it

1. Open **Offhand Companion** from `~/Applications`.
2. In **Setup**, expand **System Status** to see what needs attention.
   - **Accessibility**: allow Offhand Companion. After each rebuild, macOS asks again.
   - **Displays have separate Spaces**: for a span across multiple monitors, turn it off, then log out and back in.
   - **Offhand found**: choose your WoW folder if it isn't found automatically.
   - **WoW running**: start the game in Windowed mode.
3. Choose the running client and layout. Select **Test WoW Span** and check the window against the preview. Choose **Keep Span** within 20 seconds, then type `/reload` in WoW. Check panel placement and clicks in each workspace. Collect **Advanced → Copy Display Diagnostics** and `/offhand diag full` before restoring.
4. Turn on **Span automatically when WoW starts** if you want it to do this on every launch.
5. **Restore Window** prefers the original single-display bounds, restores its owned layout file, and pauses automatic spanning for that game session.

### How it is built

- `OffhandCore` plans the span, writes the layout file and verifies reversible trials. The original two-display fixtures still check compatibility with the script helper.
- `OffhandCoreChecks` holds those rules to the same fixtures as `tests/mac-helper.test.js`, byte for byte.
- `OffhandCompanion` is the macOS side: it reads `NSScreen` and moves the window through Accessibility.

### Layout compatibility

| Layout | Native Mac behavior |
| --- | --- |
| Standard dual, single-display split and partial width | Uses the original schema 1 bridge. |
| Full Mainhand and a separate display for each workspace | Writes schema 2 with up to three workspace IDs and a primary destination. A workspace may use a slice of its monitor if the rest lies outside the window. |
| Shared display or partial Mainhand | Writes schema 3 with monitor bounds and drawable-pixel rectangles. Several roles can share one display. Named custom layouts carry their stable profile ID and name. |
| Visible desktop hole inside the requested window | Windows window regions and the Linux X11 shape backend can expose such holes. The Mac planner rejects these layouts before moving WoW or writing the bridge. |

The app checks the installed addon's advertised schema and workspace capacity. Keep rechecks the observed window, monitor identities, arrangement, and addon compatibility. The desktop may have physical voids between screens. Every covered desktop pixel on a connected display must belong to the game or a workspace, allowing for the title bar.

CI exercises pure layout fixtures and native AppKit window readback on a synthetic desktop. Live WoW testing is needed for rendering, panel routing, clicks and recovery on physical Mac setups. Developer ID signing and notarization remain separate release work.

This follows `Companion/Linux.md`'s plan: a platform-neutral core with per-platform backends, all emitting
the same `CompanionTopology.lua`.
