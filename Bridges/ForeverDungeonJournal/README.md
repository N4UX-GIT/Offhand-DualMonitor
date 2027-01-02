# Built-in ForeverDungeonJournal Bridge

Built-in Offhand bridge (`Bridges/ForeverDungeonJournal/Bridge.lua`) for
**ForeverDungeonJournal**. It holds the journal parts of
`Core/CanvasAddonEscape.lua` and `Core/HUDRecovery.lua`, moved behind the
bridge contract with unchanged behaviour. The journal keeps its own geometry
and visibility.

## What it does

- Escape leaves the journal root `ForeverDungeonJournalFrame` open while it is
  on the workspace and the addon is loaded. The root is known by its name
  alone; its source location is not read.
- Its close button is the root's `closeButton`. The addon window picker may
  remember the journal's placement.
- The minimap visibility report lists its minimap button
  `LibDBIcon10_ForeverDungeonJournal` after the minimap, present or not.

## How core reaches it

- `data.windows`: the sourceless name `ForeverDungeonJournalFrame`, owner
  `ForeverDungeonJournal`.
- `IdentifyWindow(frame, name)`, `GetWindowCloseButtons(frame)`.
- `data.catalogs`: the `ForeverDungeonJournal` catalog entry
  (`learnPlacementFile` `core/journal.lua`, slash opener
  `FOREVERDUNGEONJOURNAL`).
- `data.frameRules.minimapDiagnosticFrame`: the minimap button.

It registers on every client and reads the addon when asked.

## Evidence

Automated tests pass (tests/forever-addon-settings-escape.lua,
tests/learned-addon-windows.lua, tests/bridges-contract.lua). The move itself
has not been run in a live client.

## Default anchors (Anchors.lua)

`Bridges/ForeverDungeonJournal/Anchors.lua` is a separate default-anchor bridge
(id `ForeverDungeonJournalAnchors`, no catalog), inert unless the addon is
loaded on the Forever client. While a window is still at the addon's own
default it moves it to the same spot of the game rectangle: the journal root
(CENTER 0,10), the update notice (CENTER 0,120), settings (CENTER 0,40),
favourites (CENTER -260,20), run log (CENTER 0,20), mode chooser (CENTER 0,60),
unlock toast (CENTER 0,170), the export, import, progress and copy boxes and
the RPG confirm and done boxes and the tracker-closed notice when they sit on
UIParent (CENTER 0,0), the two reset boxes (TOP 0,-135), the Onyxia popup
(TOP 0,-100), the waypoint arrow (TOP 0,-150), the route ready box
`ForeverDungeonJournalRouteReady` (CENTER 0,120 while the arrow has no place;
centred on the arrow it is left alone) and route note
`ForeverDungeonJournalRouteNote` (TOP 0,-190) from `Systems/RouteReady.lua`,
the run tracker (TOPRIGHT -260,-220), the first quest tracker (TOPRIGHT
-330,-230) and the small map
`ForeverDungeonJournalSmallMap` (TOPRIGHT -24,-250, divided by the small map's
own scale, until the player moves it). Dragged windows, saved spots and boxes the addon centres on the journal or the tracker are left
alone. A journal placed with Addon windows is anchored TOPLEFT to BOTTOMLEFT,
so the two never act on the same anchor. The journal's place the addon saves
in `ForeverDungeonJournalDB.journalPos` (on a drag, a scale change or a resize)
is not touched, so a scale change while the bridge holds the journal keeps it
at that place in later sessions. Diagnostics:
`ForeverDungeonJournalAnchors=<moved>/<total>`. Read against DungeonJournal
4.0.3. Contributed by Kintrok (@DCtheGeek).
Automated tests pass (tests/bridge-foreverdungeonjournal-anchors.lua). Live Forever QA is pending.
