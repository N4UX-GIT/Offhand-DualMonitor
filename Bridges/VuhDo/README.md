# Built-in VuhDo Bridge

Built-in Offhand bridge (`Bridges/VuhDo/Bridge.lua`) that keeps VuhDo's windows, buff watch and own
tooltip on Offhand's game monitor. With Offhand, UIParent spans every monitor, so VuhDo's centred
windows open on the seam, the buff watch's top-left corner can be off the game monitor, and the
tooltip's standard spot is the far corner of the far monitor. The bridge is inert (no frame, hook,
timer or global) unless VuhDo is loaded on the Forever client. Each frame below moves to the same spot
of the game rectangle while it is at VuhDo's default; unspanned, moved frames go back.

## What it does

- **Options (VuhDoOptions):** `VuhDoNewOptionsTabbedFrame`, `VuhDoNewColorPicker`,
  `VuhDoLnfShareDialog`, `VuhDoLnfIconTextDialog`, all `CENTER -> UIParent CENTER 0,0`. Dialogs centred
  on the open options window follow it and are not touched.
- **Debug output window:** `VuhDoDebugOutputFrame` (VuhDo 3.225 and later), `CENTER`; the same window
  is `VuhDoProfilingFrame` in VuhDo 3.223 and earlier, and both names are handled. **Buff watch:** `VuhDoBuffWatchMainFrame`, default `TOPLEFT -> UIParent TOPLEFT 130,-130`
  (`VuhDoDefaults.lua`). It holds secure buttons, so it is only looked at out of combat.
- **Tooltip:** `VuhDoTooltip` at the standard position, `BOTTOMRIGHT -> UIParent BOTTOMRIGHT
  -CONTAINER_OFFSET_X - 13, CONTAINER_OFFSET_Y` (`VuhDoTooltip.lua`), offsets read from the live globals.

## What it leaves alone

- Frames the player dragged, and the tooltip at a custom position.
- The heal panels `Vd1` to `Vd10`: secure, left-anchored, and VuhDo writes their current anchor into
  the profile on every redraw, so a moved panel would be saved at a spot off a single screen.
- The `/vd reset` buff watch spot (`TOPLEFT 100,-100`), debug test frames, LibDBIcon, dropdowns.

## Diagnostics

`/offhand diag` shows `VuhDoAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against VuhDo 3.225 (Forever flavour files), github.com/vuhdo-io/VuhDo commit a405178
  (first written against 3.223, commit 950c550).
- Automated tests pass (tests/bridge-vuhdo.lua). Live Forever QA is pending.
