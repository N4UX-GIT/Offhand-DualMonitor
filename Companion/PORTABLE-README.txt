OFFHAND COMPANION
=================

Version: {{VERSION}}
Offhand.exe SHA-256: {{EXE_SHA256}}

INSTALLATION
------------
1. Extract all files from Offhand-Companion.zip to a folder you control.
2. Start World of Warcraft in standard Windowed mode, then start Offhand.exe.
3. Review the selected displays and use Identify Displays before enabling
   automatic spanning.
4. Click Span WoW Now. If WoW already reached the character UI, type /reload.
5. In WoW, open /oh and complete the setup wizard. On Forever and Retail,
   press Create Mainhand HUD Layout on the final step outside combat with
   Edit Mode closed, then reload when prompted.
6. After the span is applied, you may select Exit Companion. Leave it running
   for manual window checks, automatic spanning, active monitor recovery, topology repair, or
   the optional Forever compatibility bridge.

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
