# Built-in OpenMap Bridge

Built-in Offhand bridge for **OpenMap**'s world map. `Recovery.lua` is the
former `Core/OpenMapRecovery.lua`, and `Contract.lua` and `Map.lua` hold the
OpenMap parts of `Core/CanvasCompatibility.lua`, `Core/CanvasForeverMap.lua`,
`Core/MapScale.lua`, `Core/ExpandedMap.lua`, `Core/MainhandGamepad.lua`,
`UI/Options.lua` and the slash handler. OpenMap keeps its own geometry, scale and saved
window; Offhand reads its reviewed contract (`OpenMapAPI.major == 1`,
version 4 or later, the `OpenMapDB.worldmap` schema) and stands down when it
breaks.

## What it does

- In OpenMap 0.8.19, the minimum map width includes the visible quest
  log in both modes. Offhand accounts for that space when fitting a narrow
  workspace. If the window still reflects the previous widening option,
  Offhand waits for the current dimensions before saving a new size.

- Enabling camera follow centers the outdoor map on the player at its current
  zoom the next time the stitched window is on the workspace and combat has
  ended. Panning away pauses tracking. Middle-click the map to resume.
  It is an opt-in (Beta 43, off by default): the Forever World Map card shows
  its checkbox while `OpenMapAPI` supports follow, and the profile setting
  keeps its stored key `followPlayerWithOpenMap` (`data.settings`).
- Movement fade: while OpenMap's world map module is active its own `moveFade`
  is held opaque on the workspace map and restored afterwards, and its fader is
  re-enabled through the vendor when the map stays open.
- Map Scale: the setting uses OpenMap's `windowScale` option (range 0.5 to 1.6,
  step 0.05) on Forever, and the card shows "(OpenMap)", the OpenMap help, the
  workspace help and the two recovery buttons.
- **Recover OpenMap title** and **Move OpenMap to Offhand** also work in
  windowed dungeon views. The first fits the whole window on Mainhand,
  reducing scale only if it would overflow. The
  second fits the whole window on the primary workspace. OpenMap’s saved
  anchor and dimensions are updated before its frame hooks reapply them.
  The equivalent commands are `/offhand recovermap` and `/offhand recovermap offhand`.
- Before changing a custom layout, the bridge compares OpenMap's saved width
  and height with the visible window. The saved width may cover the whole
  window or just the map body. For a body-only width, the difference must match
  the quest pane's measured width or the space OpenMap reserves for it. An
  unfamiliar rule needs two matching observations. If neither convention
  explains the size, OpenMap keeps its placement, dimensions and scale. A
  hidden map with a custom size can finish opening before a late-span restore.
- **Auto-Fit** is enabled by default for new profiles (`externalMapAutoFitOwner = "AUTO"`).
  It anchors the whole window in its current monitor and enables fitting on
  subsequent monitor transfers. While the map stays open the existing
  observer checks for a settled change in outer size, including a quest
  log width change. It only refits an overflowing window at OpenMap's own
  saved point. A numeric scale cancels automatic
  transfer fitting (`false`). Both OpenMap's title and OneForAll's window mover save
  the released point. With Auto-Fit active, dropping within eight UI units
  of a workspace edge snaps the map to it. A corner can snap on both axes.
  An unmodified return to Mainhand can restore the
  size and scale from the outward transfer during the same session.
- Placement yields to Move Any, ClassicUI Forever's active map layout,
  Blizzard's battleground/arena layout and OpenMap's WindowPlace skip flag.
- In standard UI on Forever, Offhand fits OpenMap's fullscreen map to Mainhand;
  under the Gamepad UI OpenMap's fallback leaves Blizzard's map to Offhand.
- A breaking OpenMap update is one chat notice (`openmap-contract:<reason>`), and
  with a supported contract a window mover's writes are no conflict.
- The Forever compatibility line adds `OpenMap=<version> | MapFPSCap= | maxFPS= |
  OpenMapWindow= | OpenMapContract=`.

## How core reaches it

- `mapProvider` through `Bridges:CallMap("OpenMap", method, ...)` while OpenMap is
  the World Map owner: `UpdateFollow`, `GetScaleRange`, `ReadScaleOption`,
  `HandlesExpandedMap`, `CanRecover`, `Recover`, `FitCurrentWindow`, `ReportRecoveryFailure`,
  `ObserveUserDrag`, `HandlesFullscreen`, `GetContractConflict`,
  `FormatConflict`, `SyncsWorldMapMover`, `GetOwnerDiagnostics`.
- `data`: the `map.fade` entry (order 10) with its reader and the
  `followPlayerWithOpenMap` setting; `Data.lua` holds the
  `map.owner` facts, the `map.cameraOwner` role, the map integration entry, the
  compact diagnostics segment and the catalog.
- `slashCommands.recovermap` and `GetSettingsContributions` for the slots
  `mapScaleTitle`, `mapDescription` and `map` (two buttons and the follow
  check).

It registers on every client (id `OpenMap`) and reads OpenMap when asked, so an
OpenMap that loads after Offhand is still handled.

## Evidence

Automated coverage includes the observed Forever 1.60.1.71139 mixed-height
monitor layout, ordinary and stitched windows, rejected owner writes, both
vendor release orders, and reopening after Auto-Fit. See
`tests/openmap-recovery.lua` and `tests/map-scale-settings.lua`. The
[OpenMap update checks](../../docs/COMPATIBILITY.md#openmap-update-checks)
also replay the actual vendor window handlers and compare the installed
Forever provider with the one used for the last live restart.
