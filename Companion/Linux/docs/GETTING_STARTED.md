# Getting Started with the Offhand Companion for Linux

This guide takes you from a Linux desktop to WoW with Offhand's Mainhand and workspace, spanned automatically.
Do the steps in order. Each one says what you should see before you move on.

The commands are for **Ubuntu and other Debian-family systems** (Linux Mint, Pop!_OS, Zorin…). On other
families, swap the install commands as shown in the [README](../README.md#install); everything else is the same.
**On Bazzite** (or another read-only system such as Fedora Silverblue or Kinoite), look for the **Bazzite** notes in
steps 1 and 4: nothing there needs `sudo` or a reboot.

Commands go in a **terminal** (Ctrl+Alt+T on Ubuntu). Copy each block whole, including any quotes, paste it and
press Enter. Lines starting with `/` (like `/reload`) are typed into **WoW's chat** instead.

Anything starting with `sudo` asks for your password, because it installs software or changes system folders.

---

## What you need

- A Linux desktop, X11 or Wayland.
- Either **two displays**, or **one wide display** (a 32:9 super-ultrawide works best).
- A Battle.net account with **World of Warcraft: Forever**.
- About 100 GB free on a Linux-formatted drive (ext4). Battle.net doesn't work properly on Windows-formatted
  drives (NTFS or exFAT).

---

## Step 1: Install Lutris (it runs Battle.net and WoW)

[Lutris](https://lutris.net) sets up Wine (which runs Windows programs on Linux) and Battle.net for you. The
Flathub version is the one the Lutris team recommends:

```sh
sudo apt install flatpak
flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
flatpak install flathub net.lutris.Lutris
flatpak update
```

Answer `y` when asked. `flatpak update` also fetches graphics support that matches your drivers.

**Bazzite:** Flatpak is already there, so skip the `sudo apt install flatpak` line. Lutris may already be in your
app menu; if not, install it from **Bazaar** (Bazzite's app store) or with the `flatpak install` line above.

**If you'll install WoW on a second drive** (anything under `/mnt`), give Lutris access to a folder there.
Replace `/mnt/backup` with your drive:

```sh
sudo mkdir -p /mnt/backup/Games
sudo chown "$USER":"$USER" /mnt/backup/Games
flatpak override --user --filesystem=/mnt/backup/Games net.lutris.Lutris
```

Check which drives are Linux-formatted (`ext4`) and how much room they have:

```sh
lsblk -f
df -h ~
```

---

## Step 2: Install Battle.net and WoW Forever

1. Open **Lutris** from your app menu.
2. Click the **+** at the top left and choose **Search the Lutris website for installers**. (The search box in
   the main window only searches games you already have.)
3. Search for **Battle.net** and install the **Standard** version.
4. When it asks where to install, pick your games folder: for example `~/Games/battlenet`, or
   `/mnt/backup/Games/battlenet` for a second drive.
5. When Battle.net opens, sign in and install **WoW Forever**. Keep Battle.net's default install folder.
6. Start WoW once and log in to a character, then quit.

**Optional:** with a separate graphics card in a laptop or a hybrid desktop, right-click the game in Lutris,
choose **Configure** → **System options**, and turn on **Enable NVIDIA Prime Render Offload**.

**If Battle.net's window is black:** in Battle.net's settings, turn hardware acceleration on or off.

---

## Step 3: Install the Offhand addon into this WoW

This WoW is a separate install from any WoW on a Windows PC, so it needs Offhand too.

1. Download Offhand from [CurseForge](https://www.curseforge.com/wow/addons/offhand) into `~/Downloads`.
2. Find WoW's AddOns folder. With Lutris and Battle.net's default folder, it is:

   ```
   <your games folder>/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns
   ```

   If you're not sure, this finds it (it only searches, it changes nothing):

   ```sh
   find ~/Games /mnt -maxdepth 8 -type d -path "*_forever_/Interface/AddOns" 2>/dev/null
   ```

3. Unzip Offhand there, then remove the zip. Put your own AddOns path and file name in:

   ```sh
   cd "/mnt/backup/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns"
   ls ~/Downloads
   unzip ~/Downloads/Offhand-NAME.zip
   rm ~/Downloads/Offhand-NAME.zip
   cd ~
   ```

   The AddOns folder must now hold a folder called exactly **`Offhand`**, with `Offhand_Forever.toc` and a
   `Core` folder inside. If you downloaded Offhand from GitHub instead (a folder called
   `Offhand-DualMonitor-main`), move it in under the name `Offhand`:

   ```sh
   mv ~/Downloads/Offhand-DualMonitor-main "<your AddOns path>/Offhand"
   ```

If `unzip` isn't installed: `sudo apt install unzip`.

---

## Step 4: Install the Companion

Download the package for your system (see the [README](../README.md#install) for where to get it) into
`~/Downloads`, then:

```sh
sudo apt install ~/Downloads/offhand-companion_*_all.deb
rm ~/Downloads/offhand-companion_*_all.deb
```

**Bazzite (and other read-only systems): use the per-user install instead.** It installs into your home folder
only: no `sudo`, no `rpm-ostree`, no reboot, and Bazzite updates don't touch it. Bazzite already has everything it
needs. Download `offhand-companion-<version>.tar.gz` (the **per-user-install** download, see the
[README](../README.md#install)) into `~/Downloads`, then:

```sh
cd ~/Downloads
tar -xzf offhand-companion-*.tar.gz
sh offhand-companion-*/install.sh
rm -rf ~/Downloads/offhand-companion-*
cd ~
```

It says `Installed Offhand Linux Companion …`. Open a new terminal so the `offhand-companion` command is found (or
use the full path it printed). Every step below is the same from here.

Check what it sees:

```sh
offhand-companion status
```

You should see your **displays**, a **WoW folder** line with your `_forever_` folder, and **Offhand** with its
version. For example:

```
Session: GNOME on Wayland
Displays:
  1: HDMI-2  5120 x 1440 pixels, primary  at 0,0 5120x1440
WoW folder: /mnt/backup/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_
Offhand: 2.1.5 beta.42 (schemas [1, 2, 3], workspaces 3)
```

**If it says WoW's folder wasn't found**, tell it where WoW is (the `_forever_` folder, in quotes):

```sh
offhand-companion folder "/mnt/backup/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_"
```

**If it says Offhand isn't installed**, check Step 3: the folder must be named `Offhand`.

---

## Step 5: Choose your layout

Pick the one that matches your screens.

**Two displays:** game on one, workspace on the other. List the display names, then choose:

```sh
offhand-companion displays
offhand-companion layout dual
offhand-companion choose --mainhand DP-1 --workspace HDMI-1
```

Use your own names from `displays`. The Mainhand is the screen the game goes on.

**One wide display, split in half:**

```sh
offhand-companion layout split
offhand-companion side right
```

`side right` puts the game on the right half and the workspace on the left; `side left` swaps them.

**One wide display, custom sizes:** WoW covers only part of the display, and the rest stays free for your
desktop. For example, on a 5120 × 1440 display, a WoW window 3840 wide at the left edge, with a 1280 workspace
and a 2560 game:

```sh
offhand-companion custom --width 3840 --workspace 1280 --edge left
offhand-companion side right
```

The window must be at least 1440 wide, the workspace at least 480, and the game at least 960.

You can also do all of this in the window: open **Offhand Companion** from the app menu, and on the **Setup** tab
under **Configuration**, tick the displays to span and pick the **Mainhand (game)**. For one super-ultrawide, tick
it and turn on **Single-display 32:9 split**; for custom sizes, click **Workspace layout…**, tick **Use this
layout**, set the widths and click **Save plan**.

---

## Step 6: Set WoW to Windowed

Offhand's setup needs WoW's **Display Mode** set to plain **Windowed**:

1. Start WoW and log in to a character.
2. Open **Options → System → Graphics → Display Mode → Windowed**, then **Apply**. Offhand's setup guide also has
   a **Set to Windowed** button.

Change it only in WoW's menu. Editing WoW's settings file (`WTF/Config.wtf`) by hand made WoW refuse to start on
a tested setup ("graphics card not supported").

Then tell the Companion to place WoW as a borderless window. Its other method (full screen) makes WoW switch
itself to Windowed (Fullscreen), which Offhand's setup won't accept:

```sh
offhand-companion method borderless
```

---

## Step 7: Span, and allow for Wine's title bar

1. Open one WoW client in Windowed mode. Check the selected folder and monitors in Setup or with `offhand-companion status`. Press **Span WoW Now** or run:

   ```sh
   offhand-companion span
   ```

   If the desktop adjusted the window, inspect both screens. Choose **Write Layout From Window** to accept that placement, or **Restore Window** to undo it. After an exact span you should see `Spanned with borderless: …` and `Layout written to …`.

2. In WoW, reload and read the size WoW is drawing at:

   ```
   /reload
   /run print("physical", GetPhysicalScreenSize())
   ```

3. Compare it with WoW's window size from step 1 (the `WoW 3840 x 1440` part of the span message).
   - **They match:** skip to Step 8.
   - **WoW's is a little smaller** (for example `physical 3832 1406` in a 3840 × 1440 window): Wine is drawing a
     Windows-style title bar and border inside WoW's window. Give the Companion WoW's two numbers, once:

     ```sh
     offhand-companion frame 3832x1406
     ```

     It answers with the frame size (for example `left 4, top 30, right 4, bottom 4`) and writes the layout again.
     Then `/reload` in WoW. Every span after this allows for the frame by itself.

     **The title bar disappears too:** from the next span on, the Companion makes WoW's window just that much
     bigger, so Wine's title bar and border sit off the edge of the screen and the game fills your layout exactly,
     as with the Windows Companion. Run `offhand-companion span` once more now to see it. (If your desktop won't
     put a window partly off the screen, it says so and keeps the title bar visible; the layout is still right.
     `offhand-companion border show` turns this off.)

You should now see Offhand's workspace and the game side by side.

**On GNOME, with a custom layout, the title bar stays visible** (GNOME won't put a window partly off screen, or
resize a frameless one). The frame helper takes it off from inside Wine instead, in one click:

1. Close Battle.net and WoW, and **quit Lutris**.
2. In the Companion: **Advanced** > **Set Up Frame Helper** (or `offhand-companion helper install`). It:
   - copies the helper into WoW's Wine install (`C:\OffhandCompanion`, outside your WoW folder);
   - changes the game in Lutris to start through the helper (the helper then starts Battle.net, in the same Wine
     session); Lutris's game file is backed up first;
3. Start the game from Lutris as usual, then **Span WoW Now** and `/reload`.

Don't start the helper with Lutris's **Run EXE inside Wine prefix**: that opens Wine without the game's graphics
settings, and WoW then says your graphics card isn't supported (close everything, quit Lutris, start again to
fix it). To undo: quit Lutris, then **Remove Frame Helper** (or `offhand-companion helper remove`): Lutris starts the
game directly again. To restore your GNOME bar preferences, switch off the separate bar option in Advanced.

---

## Step 8: Finish Offhand's setup guide

Type `/offhand` in WoW if the guide isn't already open, then:

1. Choose the **Companion** method.
2. At **Window**, it should say Windowed is selected. Click **Place WoW**.
3. Go through **Placement** and **Calibrate** as the guide asks.

When the guide finishes, setup is done.

---

## Step 9: Let it span by itself

Turn on automatic spanning, have the watcher start at every login, and start it now:

```sh
offhand-companion auto on
offhand-companion autostart on
setsid offhand-companion watch >/dev/null 2>&1 &
```

None of these need a password: they only change your own settings.

If you're updating the Companion and a watcher is already running, stop the old one first with
`offhand-companion stop`, then run the `setsid` line again.

**Test it:** quit WoW, start it again from Lutris, and wait about 15 seconds after the game window appears. WoW
should stretch into your layout by itself, and Offhand should pick it up. To see what the watcher did:

```sh
tail ~/.local/state/offhand-companion/companion.log
```

From now on you just start WoW. The watcher also spans again 3 seconds after you plug in, unplug or rearrange
displays.

---

## Undoing things

| To… | Run |
| --- | --- |
| Put Offhand's original layout file back and WoW's window where it was | `offhand-companion restore` |
| Stop spanning automatically | `offhand-companion auto off` |
| Stop the watcher starting at login | `offhand-companion autostart off` |
| Stop the watcher now | `offhand-companion stop` |
| Forget Wine's frame | `offhand-companion frame none` |
| Take the frame helper out (Lutris back to starting the game directly) | Quit Lutris, then `offhand-companion helper remove` |
| Leave GNOME's dock and top bar alone while playing | `offhand-companion bars off` |
| Uninstall the Companion | Quit Lutris, `offhand-companion helper remove` (if you set it up), `offhand-companion autostart off`, `offhand-companion stop`, then `sudo apt remove offhand-companion` (per-user install: `sh install.sh uninstall` from its folder) |

Turn off autostart before uninstalling, so your login doesn't try to start a watcher that's gone. Uninstalling
leaves your settings in `~/.config/offhand-companion` and the log in `~/.local/state/offhand-companion`; delete
those folders too if you want them gone.

---

## Troubleshooting

Start with `offhand-companion status`: it shows most of what's below at a glance.

| What you see | What to do |
| --- | --- |
| `WoW folder: … wasn't found` | Set it: `offhand-companion folder "<path to _forever_>"` (Step 4). |
| `Offhand: not installed` | The addon folder must be named exactly `Offhand` inside `Interface/AddOns` (Step 3). Restart WoW after adding it. |
| WoW spans, but Offhand only shows the game | Read WoW's size with `/run print("physical", GetPhysicalScreenSize())` and use `offhand-companion frame WxH` (Step 7). |
| WoW keeps switching back to Windowed (Fullscreen) | Run `offhand-companion method borderless` (Step 6). |
| Offhand's guide keeps asking for Windowed mode | Set Display Mode to plain Windowed in WoW's menu, not Windowed (Fullscreen) (Step 6). |
| `Only one display is connected` | Use the split or custom layout (Step 5). |
| WoW says "graphics card not supported" after editing `Config.wtf` | Put back the copy you saved before editing, and change display settings only in WoW's menu. |
| Nothing happens when WoW starts | Look at the log (`tail ~/.local/state/offhand-companion/companion.log`). Restart the watcher: `offhand-companion stop`, then start it again (Step 9). |
| `Another Offhand Companion is already watching` | One watcher is already running (or the Companion's window is open and watching). To restart it after an update: `offhand-companion stop`, then start it again (Step 9). |
| You already play inside a Wine virtual desktop, and Offhand acts as if it isn't hearing from the Companion, or the span shows the game but no workspace | The virtual desktop is smaller than the span. See **WoW inside a Wine virtual desktop** below. |
| `WoW isn't running (no window found)` | Start WoW first. The Companion looks only for WoW's own window, never the Battle.net launcher. |
| On GNOME, WoW doesn't reach the very top of the screen, and Wine's blue title bar shows | GNOME keeps ordinary windows below its top bar and beside the dock, so a custom layout over part of a display keeps them (and Wine's title bar) in view; the layout still matches. Set up the frame helper (Step 7, **Set Up Frame Helper**): it takes the title bar off and sizes WoW from inside Wine, and you can separately enable hiding the dock and top bar in Advanced. |
| WoW says "graphics card not supported" after starting the frame helper | It was started with Lutris's "Run EXE inside Wine prefix", which opens Wine without the game's graphics settings. Close WoW and Battle.net, quit Lutris, and start the game from Lutris as usual (Set Up Frame Helper makes Lutris start the helper for you). |
| `helper status` says "not running" while WoW runs | Lutris isn't starting the game through it: quit Lutris and click **Set Up Frame Helper** again (`offhand-companion helper status` shows the Executable and Arguments Lutris needs). |
| The dock or top bar didn't come back after WoW closed | The watcher puts them back: check it's running (`offhand-companion stop`, then start it again, Step 9), or turn them back in Settings > Ubuntu Desktop > Dock and the Extensions app. |

### After changing WoW video settings

If the Companion says WoW replaced its window, open **Advanced → Clients, workspace plans and recovery**. Choose the row with the indicated PID, click **Use client**, then **Span WoW Now** and type `/reload` in game. Terminal users can run `offhand-companion clients`, then `offhand-companion client WINDOW_ID` with the new window ID from the matching PID row, followed by `offhand-companion span`.

### WoW inside a Wine virtual desktop

Some players run WoW (or another client, with the Windows Companion beside it) inside a Wine *virtual desktop*: one
Linux window that Wine treats as its whole screen. In that setup Wine tells the game the screen is the virtual
desktop's size, read once when Wine starts. If that size is smaller than the span, the game can't use the full width:
Offhand acts as if it isn't hearing from the Companion, and a span stretches the game across the screens with no
workspace. Resizing the window afterwards doesn't fix it, because the game already picked its sizes at startup.

What fixed it for a tester (their size was 3840x1080 for one wide 32:9 screen; use the full size your span needs):

1. Set the prefix's virtual desktop to the span's full size. With WoW, Battle.net and the Companion closed:
   ```sh
   WINEPREFIX="/path/to/the/prefix" wine reg add 'HKCU\Software\Wine\Explorer\Desktops' /v Default /d WIDTHxHEIGHT /f
   ```
   For Proton, run the same through the Proton runner the game uses (Lutris, Faugus and protontricks can open a
   command in the prefix). Then make sure every program in that prefix has exited (`WINEPREFIX=… wineserver -k`), so
   the next start reads the new size.
2. Start the game and, if you use it, the Windows Companion inside that same virtual desktop. Set the game's own
   resolution to the same size, in Windowed mode.
3. Make the outer Wine desktop window fullscreen across the monitors, so the Linux desktop's own panels and borders
   don't cut it off.
4. Span as usual. In the tester's case: single-display 32:9 split, game on the left, Span WoW Now.

The check that it worked: DXVK's swapchain (the size it actually draws at) changed to the full size, not only the
window. To undo it, set the `Default` value back to what it was (note it before changing it) or delete it.

Only do this if you already play inside a virtual desktop. Don't set one up for Offhand: the Linux Companion can't
see WoW inside one (it only sees the outer Wine window), the size is fixed until Wine restarts, and the outer window
has to be stretched over the monitors by hand. With WoW in its own window, the usual way with Lutris, Faugus or Steam,
none of this is needed: the Linux Companion places that window itself.

To check whether you're in one: WoW and Battle.net sit inside a single window titled "… - Wine desktop" instead of
showing up as their own windows, `xprop WM_CLASS WM_NAME` (click the window) shows `explorer.exe`, and
`WINEPREFIX=… wine reg query 'HKCU\Software\Wine\Explorer'` lists a `Desktop` value.

**Asking for help:** run `offhand-companion status` (or click **Copy Diagnostics** in the window) and share the
text. It shows your setup without anything personal.
