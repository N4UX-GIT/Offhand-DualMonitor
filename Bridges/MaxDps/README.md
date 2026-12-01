# Built-in MaxDps Bridge

Built-in Offhand bridge (`Bridges/MaxDps/Bridge.lua`) that keeps MaxDps's spell frame, custom rotations
window and profiler window on Offhand's game monitor. With Offhand, UIParent spans every monitor, so
their default spot (UIParent's centre) is on the seam between monitors. The bridge is inert (no frame,
hook, timer or global) unless MaxDps is loaded on the Forever client.

## What it does

- **Spell frame:** `MaxDpsSpellFrame`, default `CENTER -> UIParent CENTER 0,0` (`SpellFrame.lua`,
  factory `spellFrame.pos`). `MaxDps:UpdateSpellFrame` re-anchors it on every rotation update, so the
  bridge post-hooks that method and fits the frame right after each call.
- **Custom rotations window:** the StdUi window of the AceAddon module `Window` (`Modules/Window.lua`),
  `CENTER`.
- **Profiler window:** the StdUi window of the AceAddon module `Profiler` (`Modules/Profiler.lua`),
  `CENTER`.
- When Offhand is not spanned, moved frames go back to MaxDps's defaults.

## What it leaves alone

- Frames the player dragged, and a spell frame being dragged. MaxDps saves a dragged spell frame as
  offsets from UIParent's centre, which the bridge treats as the player's spot.
- The StdUi confirm dialog (placed by the StdUi library), the options panels (Settings canvas
  categories), the glow overlays on action buttons and the hidden scanning tooltips.

## Diagnostics

`/offhand diag` shows `MaxDpsAnchors=<moved>/<total> MaxDpsUpdateHook=<on|off>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against MaxDps (`## Interface-Forever: 16001`; the toc version is a packager token),
  github.com/kaminaris/MaxDps commit 5209f34, with the StdUi submodule at commit 80aa44b.
- Automated tests pass (tests/bridge-maxdps.lua). Live Forever QA is pending.
