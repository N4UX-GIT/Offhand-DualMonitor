# Beast Training Tracker

On Forever, `Alerts.lua` creates `BeastTrainingTrackerToast` as a hidden button
170 UI units below the top center of `UIParent`. The addon resizes and shows the
same button for learned abilities, special tames, milestones and Hunter Rank.
Its click handler dismisses the notification. [Author's v2.1.3 package](https://www.curseforge.com/wow/addons/beast-training-tracker/files/9862937)

Offhand translates the default anchor to Mainhand when popup redirection is on.
In Forever's **Addon Tools → Find Addon Windows**, select Beast Training Tracker
to place the alert on either monitor or drag its outline while the alert is
hidden. The tracker keeps its original click-to-dismiss and fade handlers.
**Reset position** returns an Offhand-placed alert to its usual location, including
automatic Mainhand redirection when enabled. If another mover has taken over,
Reset leaves that position in place. Other eligible tracker windows remain
available to the scanner.

The Lua fixtures in `tests/bridge-builtin-load.lua` and
`tests/learned-addon-windows.lua` cover the automatic and manual placements.
A Hunter learning an ability in Forever remains the live acceptance check.
