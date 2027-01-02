# Offhand Companion for Linux

**Offhand and the Offhand Companion are designed and made by N4UX.** This is a Linux version of the Companion,
following N4UX's Windows Companion and the Mac Companion built from it.

[Offhand](https://www.curseforge.com/wow/addons/offhand) is a World of Warcraft addon that puts WoW's game view on
one screen (the **Mainhand**) and its own workspace of panels (chat, bags, map, quests…) on another screen or area
(the **Offhand**). The Companion is the small program that sets this up outside the game: it stretches WoW's
window over the screens you choose and writes a layout file telling Offhand exactly where each part is.

**New here? Follow the [Getting Started guide](docs/GETTING_STARTED.md).** It goes from a fresh Linux install to
a working Offhand setup, with every command.

## What it does

Linux 0.10.0 uses the same addon bridge as Windows Companion 2.1.9 Beta 11 with Offhand 2.1.5 Beta 56. Linux package versions and updates are independent. The Setup preview shows the game and each workspace. **Swap screens** exchanges the two roles without changing named plans. Use **?** for setup and recovery steps.

On local WoW Forever with two full displays, **Align Gamepad Aim** adds window space to center targeting on Mainhand. Check the extra pixel cost before trying a span. It can reduce FPS and needs a desktop that accepts the exact window size and X11 clipping. Use **Test WoW Span** first. Switch alignment off and span again to return to ordinary placement. A newly aligned plan needs manual confirmation before Auto-span can use it.

For a selected Forever client, Companion can follow a single verified restart from the same installation. If the process or folder is unclear, choose it again in Advanced. With Auto-span off the new window waits for your command.

- **Three layouts**, the same as the Windows Companion:
  - **Two displays:** the game on one monitor, Offhand's workspace on the other.
  - **Split:** one super-ultrawide (32:9) halved, game on one half, workspace on the other.
  - **Custom:** WoW covers only part of a wide display (for example 3840 of 5120 pixels), with the workspace
    and game widths you choose; the rest of the display stays free for your desktop.
- **Optional auto-span**, 15 seconds after WoW starts and again whenever displays change, with an optional
  background watcher that starts when you log in.
- **Finds WoW by itself** in Lutris, Steam (Proton), Faugus, Bottles and plain Wine installs, on any drive.
  Project Ascension's client (Conquest of Azeroth, `Ascension.exe`) is recognised too; Offhand's 3.3.5a support
  is experimental, and that client is still being tested.
- **Works on X11 and Wayland** desktops (GNOME, KDE Plasma, Xfce, Cinnamon, MATE and others).
- **Restore** puts everything back: Offhand's original layout file and WoW's window where it was.
- **Optional Wine frame helper and separate GNOME controls:** the frame helper takes Wine's title bar off
  WoW's window from inside Wine, as the Windows Companion does, and GNOME's dock and top bar hide while WoW runs
  with a custom layout (and come back when it closes).

It only moves WoW's *window*, the way you could by hand, and writes one file in Offhand's folder
(`Interface/AddOns/Offhand/Core/CompanionTopology.lua`). Nothing is sent to the game. The optional frame helper
changes only the window's frame, size and place: it never opens WoW's process, reads its memory or touches input.

## Install

Choose your distribution to download the latest approved build. Use the
[installation guide](docs/INSTALL.md) to verify and install your package.

| Distribution | Download |
| --- | --- |
| Ubuntu, Debian, Linux Mint, Pop!_OS, Zorin OS, elementary OS | [Debian package (.deb)](https://github.com/N4UX-GIT/Offhand-DualMonitor/raw/refs/heads/linux-downloads/offhand-companion_all.deb) |
| Fedora, Nobara, Ultramarine | [Fedora package (.rpm)](https://github.com/N4UX-GIT/Offhand-DualMonitor/raw/refs/heads/linux-downloads/offhand-companion-fedora.noarch.rpm) |
| openSUSE Tumbleweed, GeckoLinux | [openSUSE package (.rpm)](https://github.com/N4UX-GIT/Offhand-DualMonitor/raw/refs/heads/linux-downloads/offhand-companion-opensuse.noarch.rpm) |
| Arch, CachyOS, Manjaro, EndeavourOS, Garuda | [Arch package (.pkg.tar.zst)](https://github.com/N4UX-GIT/Offhand-DualMonitor/raw/refs/heads/linux-downloads/offhand-companion-any.pkg.tar.zst) |
| Bazzite, Fedora Silverblue, Kinoite or any per-user install | [Per-user archive (.tar.gz)](https://github.com/N4UX-GIT/Offhand-DualMonitor/raw/refs/heads/linux-downloads/offhand-companion-per-user.tar.gz) |

[SHA-256 checksums](https://github.com/N4UX-GIT/Offhand-DualMonitor/raw/refs/heads/linux-downloads/SHA256SUMS.txt) · [Current version and release notes](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/linux-downloads#readme) · [Previous versions](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases?q=linux-companion-v)

**Upgrading from 0.9.0?** Its updater still checks the original feed.
Use the table above to update manually when a newer version is available.

For the experimental Windows Companion under Wine, see the
[Wine setup guide](../Linux.md#windows-companion-under-wine).

Not tested yet: SteamOS on the Steam Deck.

## Everyday use

First open one WoW client in Windowed mode. Review the WoW folder and display roles in Setup, then press **Span WoW Now**. Auto-span starts off, including the first upgrade from 0.7.3. Enable it in Advanced after checking your layout. If the desktop adjusts the placement, review the reported bounds and use **Write Layout From Window** to accept them or **Restore Window** to undo the move. Restore preserves a topology file changed by the addon updater or another tool.

**Test WoW Span** shows the planned canvas and its pixel area compared with Mainhand. Choose **Start Test** to try the layout for 20 seconds. Check both screens, then choose **Keep Layout** to write the addon layout or **Undo** to return the window. Escape, closing the prompt or letting the timer expire also undoes the test. **Copy Display Diagnostics** includes the distance from each planned edge and reports whether the selected window differs from a confirmed span or Companion verified a restore. A layout you tested stays on manual placement until you keep it or use **Span WoW Now**. From an interactive terminal, run `offhand-companion test`. After an interrupted test, **Restore Window** uses the saved recovery record.

To use the window instead, open **Offhand Companion** from your app menu. It is laid out and coloured like the
Windows and Mac Companions:

- **Header:** Offhand's logo, the Website, Discord and CurseForge links, and **?** for the help and setup guide.
- **Setup tab:** **Span WoW Now** and **Restore Window**; **System Status** (WoW, the Offhand addon and its
  folder, the selected layout, auto-span); and **Configuration**: tick the displays to span, pick the **Mainhand
  (game)**, turn on **Single-display 32:9 split** for one super-ultrawide, and **Workspace layout…** for the custom
  one-monitor layout (choose a monitor, set the widths, review it in green and gold, **Save plan**).
  **Identify Displays** shows "DISPLAY n" and its role on each screen.
- **Advanced tab:** **Workspace and Startup** (auto-span on launch and its delay, start watching at login, how
  WoW's window is placed, Wine's title bar and frame, **Set Up / Remove Frame Helper**, and hiding GNOME's dock
  and top bar while WoW runs), **Display Diagnostics** (a picture of the layout, Copy
  Display Diagnostics for help requests, Write Layout From Window) and the **Activity Log**.
- **Footer:** Close Window, Check for Updates, Exit Companion.

## Commands

Everything the window does is also a command:

| Command | What it does |
| --- | --- |
| `offhand-companion` | Opens the window. |
| `offhand-companion status` | Shows your desktop, displays, WoW folder, Offhand version, WoW's window and the planned layout. Paste this when asking for help. |
| `offhand-companion displays` | Lists your displays and their names (DP-1, HDMI-2…). |
| `offhand-companion layout auto` | Automatic: two displays if you have two, split if you have one. |
| `offhand-companion layout dual` / `split` | Two displays / one wide display halved. |
| `offhand-companion custom --width 3840 --workspace 1280 --edge left` | Custom layout on one wide display: WoW's window width (or `--game 2560`, the game's width), the workspace's width inside it, and which edge of the display the window sits against (`left` or `right`). |
| `offhand-companion choose --mainhand DP-1 --workspace HDMI-1` | Picks the displays (for split and custom, just `--mainhand`). |
| `offhand-companion side left` / `right` | Split and custom: which side of WoW's window the game takes. |
| `offhand-companion swap` | Swap the game and workspace in a standard pair or single-display split. |
| `offhand-companion aim on` / `off` | Save gamepad alignment for two local Forever displays. Use `test` to preview the result. |
| `offhand-companion span` | Stretches WoW and writes the layout now. |
| `offhand-companion test` | Tries the span for 20 seconds: type `keep` and Enter to write the layout, or just Enter (or wait) to put WoW back. |
| `offhand-companion frame 5112x1406` | Allows for the title bar Wine draws inside WoW's window: give the size WoW reports (see the guide). `frame none` undoes it. |
| `offhand-companion delay 15` | Seconds after WoW starts before the automatic span (0–60). |
| `offhand-companion border hide` / `show` | Hides Wine's title bar and border just off the screen (the default once `frame` is set), or shows them. |
| `offhand-companion write` | Writes the layout from wherever WoW's window is now (if you placed it yourself). |
| `offhand-companion restore` | Puts Offhand's original layout file back and WoW's window where it was. |
| `offhand-companion folder` | Shows the WoW folders found; `folder "/path/to/_forever_"` sets one. |
| `offhand-companion helper install` / `status` / `remove` | The frame helper (for GNOME): takes Wine's title bar off WoW's window and sizes it from inside Wine. `install` is the one-click setup: the helper, Lutris starting the game through it, with GNOME bar handling selected separately in Advanced. Quit Lutris first. |
| `offhand-companion bars on` / `off` | GNOME: hide the dock and top bar while WoW runs with a custom layout over part of a display, so it gets the full height; they come back when it closes. (Two displays and the split go full screen, which covers them anyway.) |
| `offhand-companion method borderless` | How WoW's window is placed: `auto`, `borderless`, `fullscreen` or `kwin`. |
| `offhand-companion auto on` / `off` | Automatic spanning on or off. |
| `offhand-companion autostart on` / `off` | Start the background watcher when you log in. |
| `offhand-companion watch` | Runs the background watcher now (Ctrl+C stops it). |
| `offhand-companion stop` | Stops the running watcher (for example before restarting it after an update). |

Settings are kept in `~/.config/offhand-companion/settings.json`, and a short log in
`~/.local/state/offhand-companion/companion.log` (past 1 MB, the older lines move to `companion.log.1`).

## How it works

WoW runs in Wine or Proton, so its window is an X11 window: directly on X11 desktops, and through XWayland on
Wayland desktops. The Companion places it the way the desktop allows, checking first what the window manager
supports:

| Desktop | How WoW's window is placed |
| --- | --- |
| X11 desktops, and GNOME on Wayland (through XWayland) | **Full screen over the chosen monitors** if the window manager offers it, otherwise a **borderless window** moved and sized in one request. |
| KDE Plasma on Wayland (Bazzite's default) | A small **KWin script** over D-Bus sets the window's place and size and removes its border. Tested with KWin 6.8 on Bazzite's image. |

A custom layout (part of one display) always uses the borderless window, since full screen covers whole monitors.

**Wine's title bar:** in plain Windowed mode (which Offhand's setup asks for), Wine draws a Windows-style title bar
and border *inside* WoW's window. Once the Companion knows its size (`offhand-companion frame`), it makes the window
that much bigger, so the frame sits just off the screen and the game covers the layout exactly, as the Windows
Companion does by removing the frame. If the desktop won't place a window partly off screen, it falls back to
allowing for the visible frame.

**The frame helper** (GNOME, which won't place a window partly off screen): `offhand-companion helper install`
copies a small Windows program (`offhand-frame.exe`, built from `helper/offhand-frame.c`) into WoW's Wine install.
Lutris starts it as the game with `--launch` and Battle.net's launcher, so it runs in the same Wine session as
Battle.net and WoW; it takes the title bar and border off WoW's window, as the Windows Companion does. It finds WoW
by process name only: it never opens WoW's process, reads its memory or touches input. Since Wine then marks the
window fixed-size (and GNOME won't resize it), the Companion tells the helper where the window goes and the helper
sizes it from inside Wine. `helper install` sets all of it up, Lutris included; `helper remove` takes it out.

Whatever way is used, it then reads back where WoW's window really ended up and writes the layout from that, so the
file always matches the screen. WoW is recognised only by the program name Wine gives its window (`Wow.exe`,
`WowForever.exe`, `WowClassic.exe`…), never by its title, so the Battle.net launcher or a browser tab is never
moved. The capability checks, the one-request move, the exact restore and the program-name rule follow N4UX's
Offhand Linux probe.

## Windows feature parity review (0.8.0 draft)

Open **Advanced → Clients, workspace plans and recovery**. Select a running game and confirm its edition folder. Automatic discovery includes Retail, Forever, Classic, Era and Anniversary in Wine/Proton prefixes. When another client shares the addon directory, close it before writing the shared layout file.

The workspace editor accepts one game rectangle and up to three named workspaces. Coordinates start at the top left of each selected monitor. Save a plan, click **Span WoW Now**, then type `/reload` in WoW. The companion selects schema 2 for separate displays with a full game monitor and schema 3 for flexible arrangements. Saved output names and resolutions must match. A new or changed custom plan needs a successful manual span before automatic application. Choose **Use standard layout** to return to the standard display controls.

`offhand-companion clients` lists window IDs. `client WINDOW FOLDER` selects a client and `client auto` resumes single-client detection. `profile list`, `profile show NAME`, `profile save NAME FILE.json`, `profile load NAME`, `profile rename OLD NEW`, and `profile delete NAME` manage plans. Each JSON rectangle is an output name followed by x, y, width and height. For example:

```json
{"game":["DP-1",0,0,2560,1440],"primary":"map","workspaces":{"map":["HDMI-1",0,0,1280,900]}}
```

A watcher that owns a confirmed span can recover it to a visible monitor on disconnect. Manual Restore suspends automatic placement for that process. The watcher can repair a missing or packaged-default topology at the confirmed window bounds. Other edits are preserved. The bridge records Linux and its product version separately from its supported addon contract.

Forever recovery is opt-in. Close WoW and run `offhand-companion recovery forever now` to build a guarded account and character snapshot with a backup. `recovery forever on` enables it after game exit. Retail and Anniversary graphics-reset recovery is also opt-in. It requires an exact confirmed window with companion-owned clipping and stops retrying on repeated resets. A remote session identified through SSH, XRDP or the desktop session flag requires manual placement.

The application menu provides Span, Restore, Pause and Resume actions. Run `offhand-companion tray` for an optional tray menu on desktops with yad and a tray host. The updated source checks the public Offhand repository for complete releases tagged `linux-companion-vVERSION`. The probe and Windows or addon releases are excluded. Packages can also be updated through the distribution. Copy Display Diagnostics includes available KDE/GNOME scale and active color-mode readings.

Review on real hardware should cover exposed-desktop clicks through region gaps, mixed scaling and HDR, monitor loss, graphics reset, remote reconnect and Forever persistence after cold login. The current 0.7.4 tester download remains the initial QA build.

## Building

On the distribution the package is for (each needs its own packaging tool):

```sh
packaging/build-deb.sh      # Debian family: needs dpkg-deb
packaging/build-rpm.sh      # Fedora or openSUSE: needs rpm-build
packaging/build-arch.sh     # Arch family: needs base-devel, run as a normal user
packaging/build-tarball.sh  # the per-user install, for any distribution
```

The package is written to `dist/`. Each build also compiles the frame helper (`helper/offhand-frame.c` into
`build/offhand-frame.exe`, via `packaging/build-helper.sh`) with the MinGW-w64 cross compiler:
`gcc-mingw-w64-x86-64` (Debian/Ubuntu), `mingw64-gcc` (Fedora), `mingw64-cross-gcc` (openSUSE), `mingw-w64-gcc`
(Arch). Without it the package is built without the helper; everything else works the same.

## Developing

```sh
python3 -m unittest discover -s tests      # the unit tests; no display needed
sudo tests/x-smoke.sh openbox xfwm4        # a stand-in WoW on a real two-monitor X server (Xorg dummy driver)
dbus-run-session -- sh tests/kwin-smoke.sh # KDE Plasma on Wayland: KWin with virtual outputs and XWayland
sh tests/wine/helper-test.sh               # the frame helper under real Wine (needs wine, Xvfb, openbox, MinGW-w64)
python3 -m offhand_companion status        # run from the source folder
```

The Linux development workflow runs the tests, the two-monitor smoke test under Openbox and xfwm4, and builds and installs the
packages on Debian 12 and 13, Ubuntu 22.04 and 24.04, Fedora, openSUSE Tumbleweed and Arch. It also runs everything
inside Bazzite's own published images (the KDE and GNOME editions): the package and the per-user install, and on
the KDE edition KDE Plasma on Wayland with KWin itself, spanning a stand-in WoW over two outputs and in the split
and custom layouts on one wide output. The frame helper is tested under real Wine: a stand-in WoW window loses its
title bar and keeps its drawing area, is started through `--launch` as Lutris does, and is sized from `place.txt`.

## License and credits

Offhand, its Companion, its logo and its files are **© N4UX (Offhand Project), all rights reserved**, under
[Offhand's license](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/main/LICENSE). Please don't redistribute it without N4UX's permission.

- Offhand: [website](https://www.offhandwow.com/) ·
  [Discord](https://discord.gg/J2P3SM6pAY) ·
  [CurseForge](https://www.curseforge.com/wow/addons/offhand) ·
  [releases](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases)
- Linux development lead: Abysmal Kabal
