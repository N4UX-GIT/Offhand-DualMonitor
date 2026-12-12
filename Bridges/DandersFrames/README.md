# Built-in DandersFrames Bridge

DandersFrames opens alerts, settings and dialogs on the centre of UIParent. The bridge places
their default anchors on the game monitor. The Options companion can load after Offhand.
DandersMover's settings and legend have a separate bridge.

## What it does

- **Alerts:** `DandersFramesPersonalTargetedSpells` (record `0,-150` moved against the growth
  direction, read from `DandersFrames:GetPersonalTargetedDB()`), `DandersFramesTargetedListContainer`
  (`0,-10`, set on every render pass), `DFCastHistoryFrame` and `DFNicknameConflictPopup` (`CENTER`).
- **DandersUI:** `DFPopupFrame` (re-centred on every show) and `DFColorPickerTest` (centred on its
  first open of a session).
- **Options companion:** `DandersFramesGUI` (`CENTER` unless a position is stored),
  `DandersFramesTestPanel` (`CENTER 300,0`), `DFClickCastingImportPopup`, `DFMacroEditorDialog`,
  `DFIconPickerDialog`, `DFImportMacroDialog`, `DFQuickMacroDialog` (`CENTER 0,50`), `DFADBuffPopup`,
  `DFURLPopup`, `DFNicknamePicker`.
- **Unnamed click-cast popups**, reached through `DandersFrames.ClickCast.conflictPopup` and
  `.blizzardWarningPopup` (a new frame on every call). `ShowClickCastConflictPopup` and
  `ShowBlizzardClickCastWarning` are post-hooked once they exist, so each popup is fitted as it
  opens.
- Unspanned, every frame the bridge moved goes back to the addon's default.

## Group frame placement

DandersFrames owns its party and raid frames and their test previews. In v6.2.0 the raid
container uses `SecureFrameTemplate` in `Frames/Init.lua`. The mover stores the original
record plus a visual drag delta in `DandersMover/Session.lua`. Keeping the four containers
at their native positions preserves the first drag and aligns the previews with the real frames.
Use the addon's mover to place the party or raid group on Mainhand.

## What it leaves alone

- The pinned sets (`DandersPinned*Container`, off by default; anchored by their growth corner and
  possibly glued to the frames) and the Unit Frames module (`DandersFrames_UnitFrames`, off by
  default; its frames are DandersMover records solved against each other).
- Full-screen input and click catchers (`DFKeybindCapture`, the picker overlays, the permanent
  mover's closer): they must cover every monitor. Dialogs centred on the settings window, the pet
  group container, permanent mover handles, tooltips, `DFHovercastButton`, `ColorPickerFrame`,
  LibDBIcon and the `/df debug` tools.
- **Settings window scale slider.** On release the window is re-anchored to `CENTER` of UIParent at
  its current place and that is saved (`DandersFrames_Options/GUI/Panel.lua` `ApplyGUIScale`,
  `SaveWindowPos`). Used while the bridge holds the window, the Mainhand spot becomes the stored
  position, which the bridge then leaves alone (it no longer follows the game rectangle or goes
  back when unspanned). `/df resetgui` returns it to the default.
- `DFColorPickerTest` remembers, for the rest of the session, the spot it was closed at
  (`DandersUI/ColorPicker.lua`), so after its first fitted open it reopens there and is left alone.
- `DandersFrames.ToggleGUI` is not hooked: until the Options companion loads it is a stub with an
  identity loop guard (`GUI/LoadOptions.lua`), which a hook would defeat. The settings window and
  dialogs are fitted by the next refresh after their first open (up to half a second), then as they
  show.
- For the two targeted displays a DandersMover session draws the proxy from the record, so while
  the bridge holds them the proxy shows at the seam and the frame on Mainhand.
- Nothing is written to the addon's saved variables.

## Diagnostics

`/offhand diag` shows `DandersFramesAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/DanderBot/DandersFrames commit f8caabf (v6.3.0-alpha.1, the development
  head, one package for retail and Forever). Read from source and not run in a live client.
- The installed v6.2.0 sources confirm group creation and the permanent handle's drag logic in
  `Frames/Init.lua` and `Frames/Position.lua`. Mock tests cover unchanged positions and untouched
  hooks on the four containers. Live Forever QA is pending.
