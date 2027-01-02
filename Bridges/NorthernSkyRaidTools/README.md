# Built-in Northern Sky Raid Tools Bridge

Built-in Offhand bridge (`Bridges/NorthernSkyRaidTools/Bridge.lua`) that keeps a few of Northern Sky
Raid Tools' own frames on Offhand's game monitor. With Offhand, UIParent spans every monitor, so their
spots on UIParent's centre are on the seam between monitors. The bridge is inert (no frame, hook,
timer or global) unless Northern Sky Raid Tools is loaded on the Forever client.

## What it does

- **Pace comparison display:** `NSRTPaceComparisonFrame`, factory spot `CENTER -400,400`.
- **Timeline popups:** `NSRTReminderDialogPopup`, `NSRTRenameNotePopup` and `NSRTDeleteNotePopup` at
  `CENTER 0,0`, re-anchored by the addon on every open and moved again as they show.
- **Layout editor panel:** `NSRTEditModeHUD` (`NorthernSkyRaidTools_UI/UI/EditMode.lua`) at `TOP 0,-60`.
- **Main window:** `NSUI` (`NorthernSkyRaidTools_Kit/Window.lua`) at `CENTER 0,0`; its position is not
  saved.
- **Export/import text boxes:** `NSRTTextBox_AuraSoundsExport`, `NSRTTextBox_AuraSoundsImport`,
  `NSRTTextBox_AlertsExport`, `NSRTTextBox_AlertsImport`, `NSRTTextBox_AuraGlowExport`,
  `NSRTTextBox_AuraGlowImport`, `NSRTTextBox_AuraTrackingExport`, `NSRTTextBox_AuraTrackingImport`,
  `NSRTTextBox_PaceExport` and `NSRTTextBox_PaceImport` (`NorthernSkyRaidTools_Kit/Components.lua`)
  at `CENTER 0,0`.
- **Dialogs:** `NSRTDialog_Input_NewEncounterGroup`, `NSRTDialog_Input_AuraGlowNewGroup`,
  `NSRTDialog_Input_AuraTrackNewGroup`, `NSRTDialog_Input_AuraTrackRenameGroup` and
  `NSRTDialog_ResetAllAuraSounds` (`NorthernSkyRaidTools_Kit/Components.lua`) at `CENTER 0,0`.
- **"Options could not load" prompts:** `NSRTDialog_NSRT_UI_MISSING` and `NSRTDialog_NSRT_UI_DISABLED`
  (`NorthernSkyRaidTools.lua` `NSI:ShowAddonPrompt`) at `CENTER 0,0`, set again on every show and
  moved again as they show. Only one of the two can open on Forever.
- **Boss preview status bar:** the bar shown while a boss preview plays
  (`NorthernSkyRaidTools_UI/UI/EncounterAlerts.lua` `CreateBossPreviewStatus`, `TOP 0,-18`). It has no
  global name and is made on the first preview, so the bridge post-hooks `NSI:StartEncounterPreview`
  (`NorthernSkyRaidTools_UI/UI/EncounterAlerts/Preview.lua`) and on the next frame looks once among
  UIParent's children for an unnamed 356x76 frame at that spot. The search never runs from a tick
  and stops once the bar is found.
- Each moves to the same spot of the game rectangle while at that default; back when unspanned.

## What it leaves alone

- Dragged frames, the timeline and other DetailsFramework panels.
- `NSI.NSRTFrame`, an invisible `SetAllPoints(UIParent)` frame that the break timer, interrupt
  display and encounter alerts anchor to: NSRT saves those from `GetPoint()` after a drag, so moving
  the parent would shift them on the next load.
- The reminder texts, icons, bars and their movers (placed from profile settings and stacked at run
  time), the `NorthernSkyRaidTools_Kit/Components.lua` dialogs whose names are built from setting
  keys, the click-away overlays and the minimap button.
- The layout editor's full-screen dim and grid (`UI/EditMode.lua:158-200`): locals whose lines are
  anchored straight to UIParent; cosmetic and only shown while editing.
- The LootCouncil folders: their tocs do not load on Forever.

## Diagnostics

`/offhand diag` shows `NorthernSkyRaidToolsAnchors=<moved>/<total>
NorthernSkyRaidToolsPreviewBar=<found or ->`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/Reloe/NorthernSkyRaidTools commit effc42b (the `NorthernSkyRaidTools`,
  `_Kit` and `_UI` tocs include 16001): `PaceComparison.lua`, `Profiles.lua`, `Reminders.lua`,
  `NorthernSkyRaidTools.lua`, `NorthernSkyRaidTools_UI/Timeline.lua`,
  `NorthernSkyRaidTools_UI/UI/EncounterAlerts.lua`, `NorthernSkyRaidTools_UI/UI/EncounterAlerts/Preview.lua`,
  `NorthernSkyRaidTools_UI/UI/EditMode.lua`, `NorthernSkyRaidTools_UI/UI/MainWindow.lua`,
  `NorthernSkyRaidTools_Kit/Window.lua`, `NorthernSkyRaidTools_Kit/Components.lua`.
- Automated tests pass (tests/bridge-northernskyraidtools.lua). Live Forever QA is pending, also for
  the boss preview bar (whether a preview plays with Forever boss data was not checked).
