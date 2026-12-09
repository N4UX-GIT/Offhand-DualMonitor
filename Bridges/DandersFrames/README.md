# Built-in DandersFrames Bridge

> **Untested in game.** This bridge was written from the addon's source and has only run against
> the mock client of `tests/bridge-dandersframes.lua`; nobody has tried it in a live Forever
> client. Most at risk: the party and raid containers (the post-hook on a secure frame's own
> `SetPoint`, whether the party container reports itself protected, and the computed defaults
> under raid auto layouts and Anchor To: Main Group), and the first-move jump described under
> "Known limitation" below.

Built-in Offhand bridge (`Bridges/DandersFrames/Bridge.lua`) for **DandersFrames**. Its party and
raid frames sit on UIParent's vertical centre line on a fresh install, and its alerts, settings
window and dialogs open on UIParent's centre, which with Offhand is the seam between monitors. The
bridge moves them to the game monitor. It is inert (no frame, hook or timer) unless DandersFrames
(folder `DandersFrames`) is loaded on the Forever client. The load-on-demand Options companion
(`DandersFrames_Options`) is listed as covered too; its windows appear later and are picked up by
the next refresh. DandersMover's session chrome has its own bridge (`Bridges/DandersMover`), since
DandersMover is also installed on its own.

## What it does

- **Party and raid containers.** `DandersFramesContainer` (record `{ CENTER, 0, -325 }`) and
  `DandersRaidFramesContainer` (record `{ CENTER, -6.67, -25 }` plus
  `DandersFrames:GetRaidContainerOffset()`, 0,0 with shipped settings) are anchored
  `CENTER -> UIParent CENTER` at the record divided by the container's scale
  (`Frames/Position.lua` `UpdateContainerPosition` / `UpdateRaidContainerPosition`,
  `Core/Config.lua`). While a container sits at that computed default it moves to the same spot of
  the game rectangle, in its own scaled units.
  - The addon puts them back at the record on every layout, profile and roster pass. They are
    protected (secure headers inside), so the shared helper installs no hook on them; the bridge
    post-hooks each container's own `SetPoint` (through `Shared.HookOnce`) and fits it again at
    once. The fitter's own `SetPoint` is ignored by that hook, so it cannot recurse.
  - **Never in combat.** Both containers are only looked at out of combat (their spot's `get`
    returns nothing during combat lockdown, as the VuhDo and Decursive bridges do for their secure
    frames), whether the frame reports itself protected or not. The first refresh after combat
    catches up.
- **Options test containers** `DandersTestPartyContainer` and `DandersTestRaidContainer` (same
  computed spots, not secure, refitted at once when re-anchored).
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

## Known limitation: the first move of a held container jumps back

Both of the addon's movers (DandersMover, `DandersMover/Session.lua`, and the permanent handle,
`Frames/Position.lua`) save a container's new position as "record at drag start + visual
movement". While this bridge holds a container on Mainhand, the record is still the shipped
default at the seam, so the first move the player makes lands the container at "default +
movement" measured from the seam: it jumps back by the Mainhand shift. That record is no longer
the default, so the bridge leaves it alone from then on, and the container stays where the player
drops it next. The bridge does not avoid this by writing the addon's saved position
(`DandersFramesDB_v2`, `DandersFrames_SetPosition`): it never writes there.

## What it leaves alone

- A container, alert or window the player moved; raid auto layouts that set their own
  `raidAnchorX/Y`. Two raid paths (`Frames/Init.lua` at creation and when a raid starts, and the
  combat fallback in `Core.lua`) place the raid container without `GetRaidContainerOffset()`; with
  a non-zero offset those placements do not match the default and wait for the addon's next
  `UpdateRaidContainerPosition`.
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
- Automated tests pass (tests/bridge-dandersframes.lua). Live Forever QA is pending.
