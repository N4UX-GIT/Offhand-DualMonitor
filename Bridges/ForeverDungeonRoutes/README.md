# Built-in Forever Dungeon Routes Bridge

Built-in Offhand bridge (`Bridges/ForeverDungeonRoutes/Bridge.lua`) for
**Forever Dungeon Routes**. It keeps the addon's windows off the seam and lets
the route window stand in for the world map on the Offhand monitor inside a
dungeon. The bridge is inert (no frame, hook or timer) unless Forever Dungeon
Routes is loaded on the Forever client.

## What it does

- **Default anchors:** the route window `ForeverDungeonRoutesFrame`
  (Window.lua `restoreGeometry`, `CENTER 0,40`), the small map
  `ForeverDungeonRoutesMini` (`TOPRIGHT -24,-240`), the tracker
  `ForeverDungeonRoutesTracker` (Tracker.lua, `TOPRIGHT -40,-260`), the dialog
  `ForeverDungeonRoutesDialog` (Dialogs.lua, `CENTER 0,120` on its parent
  UIParent), the weekly display `ForeverDungeonRoutesWeekly` (Weekly.lua,
  `TOP 0,-10`), from 1.8.0 the pop-up that says somebody is explaining a
  boss, `ForeverDungeonRoutesTalk` (BoardTools.lua, `TOP 0,-150`), and from
  1.9.0 the design chooser `ForeverDungeonRoutesLooks` (LookChoice.lua,
  `CENTER 0,20`; it opens by itself once after login), move to the
  same spot of the game rectangle while they are at the addon's own default. A
  window the player dragged is left alone. The mark bar
  `ForeverDungeonRoutesMarks` (MarkBar.lua, 1.8.0) is listed but not placed: the
  addon opens it from the route window and puts it under that window, wherever
  the window is.
- **The route window in place of the world map:** when the player enters a
  dungeon the addon knows with the world map open on the Offhand monitor, the
  route window opens in the map's rectangle (remembered whenever the map is open
  there, not maximized) and the map is hidden. A small map that was showing is
  closed first. On leaving, the route window closes, gets the addon's own
  geometry back (its saved window position, else its default) and the world map
  opens again. A reload inside the dungeon reopens the route window; a login
  outside after one gives the world map back. A route window the player dragged
  or resized is not moved back and keeps its geometry on leaving.
- **Layer:** the addon's route window is `HIGH` and toplevel, so bags could
  never sit over it. While the bridge holds it in the map's rectangle it takes
  the world map's strata and toplevel flag, and gets its own back when it hides.
- **Escape:** while the route window is open on the Offhand monitor and Offhand
  keeps workspace panels open through Escape, its name leaves `UISpecialFrames`,
  so Escape leaves it open like the map. It is listed again otherwise, unless
  the addon's own lock keeps it out.
- **The world map key:** inside such a dungeon the keys bound to the world map
  (not Escape, not gamepad keys) toggle the route window instead, through
  override bindings on the button `OffhandDungeonRoutesMapKey`. Closing it with
  the key (or X, or Escape) counts as the player's close: leaving then does not
  open the world map. Core's own map key mask stands aside while these bindings
  are set.

## What it reads and never writes

The bridge reads `ForeverDungeonRoutes.currentKey`, `db.window` and
`db.lockWindow`, listens to the addon's `DUNGEON_CHANGED` and
`SETTINGS_CHANGED`, and calls `Window:Open`, `GetFrame`, `IsMini`, `CloseMini`
and `Refresh`, each inside `pcall`. It never writes `ForeverDungeonRoutesDB`.
Its own state (the map's last rectangle and whether the world map is owed back)
lives per character in Offhand's bridge storage. Without `Window:GetFrame` and
the other functions (an older build) the stand-in is inert and only the default
anchors work.

## Setting

Profile setting `dungeonRoutesReplaceMap` (default on). `/offhand dungeonmap on`
or `off` sets it; `/offhand dungeonmap` prints it. Off, not spanned, with
Offhand disabled, under a controller addon or the native gamepad interface, the
stand-in does nothing and releases the route window.

## Diagnostics

`/offhand diag` shows `ForeverDungeonRoutesAnchors=<moved>/<total>`,
`DungeonRoutesMap=<off|inert|idle|dungeon|shown>` and `Key=<bound keys>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Written against Forever Dungeon Routes 1.6.0 from its source and checked
  against 1.6.2. Kintrok tried the stand-in in a live Forever client on 1.6.2.
- The boss talk pop-up was added from the source of 1.8.0 and the design
  chooser from the source of 1.9.0. Neither has been seen in a live client yet.
- The world map is hidden with a plain `Hide`, never `HideUIPanel` (from addon
  code that taints the panel manager for the game's next `ShowUIPanel`), and
  out of combat only; in combat the swap waits for combat to end (up to 8
  seconds after entering).
- Automated tests pass (tests/bridge-foreverdungeonroutes.lua).
