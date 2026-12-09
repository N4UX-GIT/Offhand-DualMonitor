# Built-in Whisper Messenger Bridge

Built-in Offhand bridge (`Bridges/WhisperMessenger/Bridge.lua`) for **Whisper Messenger**. Its
floating button, its messenger window and two dialogs open on UIParent's centre, which with
Offhand is the seam between monitors. The bridge moves them to the game monitor. It is inert (no
frame, hook or timer) unless Whisper Messenger (folder `WhisperMessenger`) is loaded on the
Forever client.

## What it does

- `WhisperMessengerToggleIcon` (floating button, `CENTER 0,0` until the player drags it). In the
  default compact layout the window opens on it and the incoming whisper preview hangs off it,
  so both follow it onto the game monitor.
- `WhisperMessengerWindow` (`CENTER 0,0` until saved), and in the compact layout its "reset
  position" spot (`TOPLEFT` on UIParent's centre at `-180,320`), through a second fitter so each
  spot is remembered on its own.
- `WhisperMessengerExportPanel` (`CENTER 0,0`) and `WhisperMessengerTwoFieldDialog`
  (`CENTER 0,120`).
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.
- The classic window (compact layout off) stores its current anchor on a resize, a contacts
  pane resize and a rail collapse, not only after a drag, in `WhisperMessengerCharacterDB.window`
  (or `WhisperMessengerDB.sharedWindow` with "share position" on). While the bridge still holds
  the window and the stored offsets are exactly the ones it gave, it writes the default `0,0`
  back, so the moved spot is not kept as the player's.

## What it leaves alone

- A button or window the player dragged, and the spot the addon saved for it.
- The compact window's saved spot: it is stored from the window's edges, absolute, and cannot
  be told apart from a spot the player chose.
- The button while it rides on the open window (anchored to the window; it goes back to the
  spot it had before).
- Menus and pickers (opened beside their control), StaticPopup prompts, the detached preview
  card holder (unnamed, an option), the invisible secure helper buttons and the minimap button.

## Diagnostics

`/offhand diag` shows `WhisperMessengerAnchors=<moved>/<total> WhisperMessengerResets=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/F0rty-Tw0/WhisperMessenger commit 51b139b1 (version
  v2.2.1, `## Interface-Forever: 16001`). Not run in a live client.
- Automated tests pass (tests/bridge-whispermessenger.lua). Live Forever QA is pending.
