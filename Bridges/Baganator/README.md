# Built-in Baganator Bridge

Built-in Offhand bridge for **Baganator**. `Data.lua` supplies facts only (bag
ownership roles, bag name rules, the popup rule, the catalog entry and the
custom bag workspace record setting, whose stored key stays
`baganatorWorkspacePanels`). It also shares Baganator's backpack root name
patterns in the `Baganator` bridge namespace (`backpackRoots`). `Bags.lua` is
the bag persistence provider: the former Baganator branches of
`Core/BagPersistence.lua` and `Core/CanvasPersistence.lua`, moved behind the
bridge contract with unchanged behaviour.

## What Bags.lua does

- Its backpack roots are the names matching `backpackRoots` that are direct
  `UIParent` children. Baganator names every child region after the backpack
  root, so a name match alone (title text, textures, buttons) is not a root;
  saved records under such a child name are pruned.
- Persisted root names resolve directly, which is enough for reload
  restoration before Baganator announces a frame replacement. The one
  global-table scan runs only in a deep discovery pass: after Baganator's own
  `ADDON_LOADED` and after login. Its `BackpackFrameChanged` callback registers
  replacement roots; `BagShow` asks for one deep pass while no root is known
  yet (load orders where Baganator creates its first frame after Offhand's
  login handler).
- Baganator keeps its own native Escape registration and anchor: it is first
  in the escape order, its Escape observer label is
  `baganator_toggle_observer`, workspace restoration leaves its registration
  and a native title drag on Mainhand alone (`selfAnchored`), and on Forever
  its drag-stop reconciles ownership before the next Escape
  (`dragStopCapture`). While Offhand protects a workspace root, the native
  bags parked with the combined backpack are closed.
- On an ordinary Forever two-display span, Baganator 876 can reopen a
  backpack from its own corner after an explicit close and reload.
  If its centre is inside Offhand and the frame overlaps Mainhand, the
  bridge shifts the live anchor just enough to fit. It leaves Mainhand
  bags, oversized bags, active drags and the vendor's saved position
  alone. A later native drag takes precedence over the temporary offset.
  Baganator's direct bag key toggles visibility without sending `BagShow`.
  The root's `OnShow` observer queues a check after the vendor has sized
  the backpack, ahead of the normal workspace position capture.
  [Offline seam coverage](../../tests/bridge-baganator-seam.lua) includes
  scaled and stacked displays and both callback orders.
- It is preserved through the Options panel only, opens through the shared
  bag toggle and claims that toggle, so a second claimant (EllesmereUI on
  Forever) blocks the toggle. A visible root without a rectangle keeps its
  saved open state while Baganator rebuilds its anchor.
- Beta 43, moved from core the same way: a root Offhand protects from Escape
  stays protected while a rebuild clears its anchors (`rebuildsAnchors`); on
  Forever Baganator reports its root's hide, so a native `CloseAllBags` or an
  unpaired Escape does not stand in for it (`reportsRootHide`); while the
  `Baganator` global exists its visible backpack is the window the stock
  inventory and numbered bag keys follow (`RoutesInventoryBindings`); and
  `/offhand diag panels` on Forever prints `Baganator diagnostics: ...`
  (`GetPanelDiagnostics`). Its callbacks discover roots while the Forever bag
  key option is on even without Escape persistence (`DiscoverEnabled`).

On Forever in Gamepad UI, Baganator 872 closes its backpack on combat entry.
With workspace persistence enabled, Offhand pairs an Offhand backpack's
actual hide with Baganator's synchronous `CloseAll` callback. After combat,
the bridge uses Baganator's `BagShow` event to reopen it. The request lasts
for the current world session and uses the vendor's existing backpack anchor.
On build 71346 a normal panel announcement enters UI mode even when the
panel does not request selection. For this automatic reopen only, the bridge
registers the visible backpack as a passive popup before Baganator's deferred
announcement. The temporary skip flag lasts for that call. Baganator still
unregisters the backpack on hide. The bridge skips recovery if another panel
has focus, the root is protected or the passive controls are unavailable.
Explicit opens continue to use Baganator's normal gamepad navigation.

## Stand-in globals

DaylightUI_Bags can publish `_G.Baganator` for plugins before it creates a bag
window. Offhand recognizes this table by its own `DaylightUI = true` field.
The same check covers bag ownership, inventory keys and the fallback on clients
without an addon-load query. A loaded Baganator counts in the compatibility
report. The legacy `Baginator` global still counts as a HUD bag replacement.

## How core reaches it

`bagProvider` (docs/BRIDGES.md, section 4), each call in `pcall` from the bag
persistence engine: `IsRoot`, `IsRootName`, `Discover`, `InstallCallbacks`
(`loadAddon = "Baganator"`, `deepDiscovery`), `IsDirectEscapeRoot`
(`escapeOrder = 10`, `escapeSource`), `CloseParkedBags`, `ClaimsSharedToggle`,
`selfAnchored`, `dragStopCapture`, `panelTransitions = "options"`,
`rebuildsAnchors`, `reportsRootHide`, `RoutesInventoryBindings` and
`GetPanelDiagnostics`. It
registers on every client before Baganator exists and reads Baganator's
global when asked, so a Baganator that loads after Offhand is still served.

## Evidence

Automated tests pass (tests/baganator-persistence.lua,
tests/workspace-toggle-keys.lua, tests/canvas-persistence.lua, tests/bag-discovery-performance.lua with its
memory probe stubbed, tests/bridges-contract.lua). The move itself has not
been run in a live client.
