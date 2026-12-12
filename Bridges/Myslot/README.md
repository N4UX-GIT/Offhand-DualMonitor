# Built-in Myslot Bridge

Built-in Offhand bridge (`Bridges/Myslot/Bridge.lua`) for **Myslot**. Its import/export window
opens on UIParent's centre, which with Offhand is the seam between monitors. The bridge moves it to
the game monitor. It is inert (no frame, hook or timer) unless Myslot (folder `Myslot`) is loaded
on the Forever client.

## What it does

- The main window (`gui.lua`, `CENTER 0,0`, movable, position not saved). It has no global name;
  the bridge reaches it as `LibStub("Myslot-5.0").MainFrame`, which Myslot publishes once it has
  loaded. Until then, or without LibStub, the bridge finds nothing and tries again on the next
  refresh.
- It moves to the centre of the game rectangle while still at Myslot's default (or where the
  bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A dragged window.
- Three windows that no global or LibStub path reaches, so they still open on the seam: Myslot's
  own confirmation and input dialog (`gui.lua`, `TOP 0,-135`, used instead of StaticPopup), the
  import progress bar (`gui.lua`, `CENTER`) and the Gamepad UI options window (`options.lua`,
  `CENTER`).
- The options page in the Settings panel, the drop-down menu and the LibDBIcon minimap button.

## Diagnostics

`/offhand diag` shows `MyslotAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/tg123/myslot commit 5a0b01b (toc version
  `@project-version@`, one `Myslot.toc` listing Interface 16001). Not run in a live client.
- Automated tests pass (tests/bridge-myslot.lua). Live Forever QA is pending.
