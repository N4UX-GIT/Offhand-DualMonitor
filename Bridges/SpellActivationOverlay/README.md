# Built-in SpellActivationOverlay Bridge

Built-in Offhand bridge (`Bridges/SpellActivationOverlay/Bridge.lua`) for
**SpellActivationOverlay**. It draws its spell alerts around one box on UIParent's centre,
which with Offhand is the seam between monitors, so the left and right alerts land on two
monitors. The bridge moves the box to the centre of the game monitor. It is inert (no frame,
hook or timer) unless SpellActivationOverlay (folder `SpellActivationOverlay`) is loaded on the
Forever client.

## What it does

- `SpellActivationOverlayContainerFrame` (`CENTER 0,0`, from the addon's XML; never anchored
  again in Lua, not draggable, nothing saved).
- It moves to the centre of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned. Every
  alert is anchored to it and follows.
- On Forever the box can hold `AuraContainer` frames driven by `RegisterStateDriver`. If those
  make it protected, the bridge does not move it in combat and installs no hook on it; the next
  refresh out of combat moves it. Whether it is protected on Forever needs a live check: if it
  is and the box is first fitted in combat (a reload in combat), the alerts stay on the seam
  until combat ends.

## What it leaves alone

- The overlays, the aura containers and glowing action buttons (children of the box or of the
  buttons), the options page, and the developer debug text box.

## Diagnostics

`/offhand diag` shows `SpellActivationOverlayAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/ennvina/spellactivationoverlay commit 8a7759a
  (SpellActivationOverlay 3.1.4, one toc with Interface 16001). Not run in a live client.
- Automated tests pass (tests/bridge-spellactivationoverlay.lua). Live Forever QA is pending.
