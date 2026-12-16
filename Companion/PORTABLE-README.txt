OFFHAND COMPANION
=================

Version: {{VERSION}}
Offhand.exe SHA-256: {{EXE_SHA256}}

INSTALLATION
------------
1. Extract the ZIP to a folder you control. If another Companion is running,
   choose Exit Companion from its tray menu before starting this copy.
2. Enter the game in standard Windowed mode with Offhand enabled. Open
   /offhand guide, choose Use Companion and start Offhand.exe.
3. Review the selected displays and use Identify Displays before enabling
   automatic spanning.
4. When the guide asks, click Span WoW Now and confirm you are in game.
   Return to the guide and click Reload UI. Type /reload
   in chat if prompted. Check the diagram and click Confirm and use this layout,
   or choose Adjust alignment and scale.
5. Follow any prompts for Create Mainhand HUD Layout outside combat with
   Edit Mode closed, then reload when prompted.
6. After the span is applied, you may select Exit Companion. Leave it running
   for manual window checks, automatic spanning, active monitor recovery, topology repair, or
   the optional Forever compatibility bridge.

BEFORE SPANNING
---------------
The reminder starts on, including after an upgrade. Auto-span waits until
you select Don't ask again and complete a span. For a timed test, choose
Keep span to save that choice. Use Show span confirmation again in the
tray menu to bring the reminder back.

Low Windows memory can disrupt a span. Save your work, close unused apps
and choose Check again. Critical memory pressure pauses automatic spanning.

Use Language on the dashboard to override the Windows display language.
Choose Exit Companion and reopen the app to apply the change.

TEST A WOW SPAN
---------------
In Configuration, choose Test WoW Span. Check which display holds the game
and which holds your panels, then choose Start test to try it for 20 seconds.
Cancel leaves the WoW window in place. If the span fits, choose Keep span.
For a new layout, type /reload in WoW afterward. Undo, Escape or the timer
returns your previous window.

MANUAL WINDOW PLACEMENT
-----------------------
With Offhand Beta 45 or later, leave Companion running with background
monitoring on and select the local WoW client. Auto-span can stay off.
After moving or resizing WoW, wait a few seconds, then type /reload.
Open /offhand wizard or /offhand diag to see the clipped edge and its
size in physical pixels. Reload again after moving the window.

No installer is required. Offhand Companion uses the .NET Framework included
with supported Windows installations. Preferences are stored under
%LOCALAPPDATA%\Offhand.

SECURITY AND SOURCE
-------------------
Download Offhand only from the official GitHub releases page:
https://github.com/N4UX-GIT/Offhand-DualMonitor/releases

Verify Offhand.exe against the SHA-256 value above and the separately published
checksums-sha256.txt release asset. Never disable security software to install
or run Offhand. Report unexpected detections through the project issue tracker.

The complete source, build instructions, security documentation, and release
history are available in the public repository:
https://github.com/N4UX-GIT/Offhand-DualMonitor

LICENSE
-------
See the included LICENSE file.
