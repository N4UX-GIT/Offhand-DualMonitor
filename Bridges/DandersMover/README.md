# Built-in DandersMover Bridge

> **Untested in game.** This bridge was written from the addon's source and has only run against
> the mock client of `tests/bridge-dandersmover.lua`; nobody has tried it in a live Forever client.
> Most at risk: the top strip, whose computed default follows the dodge animation frame by frame
> while the addon still measures the dodge from UIParent's top centre, and the shared
> `DFPopupFrame`, which the DandersFrames bridge also fits.

Built-in Offhand bridge (`Bridges/DandersMover/Bridge.lua`) for **DandersMover**, the mover and
anchor system shipped with DandersFrames and also on its own. A mover session (`/mover`,
`/df unlock`) draws its strip at UIParent's top centre and its settings and save prompt at
UIParent's centre, which with Offhand is the seam between monitors. The bridge moves them to the
game monitor. It is inert (no frame, hook or timer) unless DandersMover (folder `DandersMover`) is
loaded on the Forever client.

## What it does

- `DandersMoverLegend` (the session strip, `TOP -> UIParent TOP 0, -PAD + t * (height + PAD + 4)`,
  `PAD` = `UI.Space.section` (10), `t` = the dodge, 0 at rest; `Proxy.lua` `legendApply`). It is
  re-anchored on every show and on every frame of a dodge, and refitted at once each time.
  `Proxy:ShowLegend` is post-hooked so a strip built by the first session is fitted on its first
  frame.
- `DandersMoverLegendTab` (collapsed strip, `TOP 0,0`), `DandersMoverSettings` (`/mover config`,
  `CENTER 0,0`), `DFPopupFrame` (DandersUI popup, the save prompt, re-centred on every show). The
  strip, tab and settings window carry the chrome scale; offsets are in their own units.
- Each moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- `DandersMoverUnlockFrame`, `DandersMoverDim` and `DandersMoverGrid`: full-screen canvases
  (`SetAllPoints(UIParent)`, `Proxy.lua`, `Grid.lua`). The grid lines and the proxies are placed in
  whole-UIParent coordinates, so fitting the canvases to the game rectangle would misalign them.
- Proxies, snap zones, the link plate and panels (they follow the measured elements) and the undo
  toast (hangs under the strip).
- The screen-centre snapping, clamps and the "Center" verb (`Session.lua`): they keep meaning the
  whole span, so "Center" puts an element on the seam.
- The strip's dodge measures its home at UIParent's top centre (`Proxy.lua` `UpdateLegendDodge`),
  not on the game monitor, so while the strip is held there it may not slide away from a drag near
  it, and may slide for a drag near the seam's top.
- A window the player dragged. Nothing is written to `DandersMoverDB`.
- DandersFrames owns the party and raid records used by the mover, the live containers and
  their previews. In a combined installation its bridge handles the shared DandersUI popup.
  A standalone DandersMover installation handles the popup through this bridge.

## Diagnostics

`/offhand diag` shows `DandersMoverAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/DanderBot/DandersFrames commit f8caabf (DandersMover v1.0.0, library
  `DandersMover-1.0` minor 9). Read from source and not run in a live client.
- Automated tests pass (tests/bridge-dandersmover.lua). Live Forever QA is pending.
