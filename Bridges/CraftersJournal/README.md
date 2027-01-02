# Built-in Crafter's Journal Bridge

Built-in Offhand bridge (`Bridges/CraftersJournal/Bridge.lua`) for **Crafter's Journal**. Its
`/cj` window, options, What's New, help, dialogs, investment and mail sales windows, route
assistant banner and farm panels open on UIParent's centre, top or right edge, which with
Offhand is the seam between monitors or the far monitor. The bridge moves them to the game
monitor. It is inert (no frame, hook or timer) unless Crafter's Journal (folder
`CraftersJournal`) is loaded on the Forever client.

## What it does

- `CraftersJournalMainFrame` (`CENTER 0,0`). The addon puts it back on `CENTER` when its
  first tab leaves the screen (`ES:KeepTabsOnScreen`), so the bridge post-hooks its
  `SetPoint` and moves it again at once.
- `CraftersJournalOptionsFrame` (`CENTER 0,0`), `CraftersJournalWhatsNew` and
  `CraftersJournalAssistantHelp` (`CENTER 0,40`), `CraftersJournalExportDialog`,
  `CraftersJournalReportDialog` and `CraftersJournalPostConfirm` (`CENTER 0,120`),
  `CraftersJournalInvestEntry` and `CraftersJournalInvestCraft` (`CENTER 0,60`),
  `CraftersJournalInvestMail` (`CENTER 0,80`; opens by itself when mail sales are unresolved).
- The route assistant banner (`TOP 0,-140` until the player drags it). It has no global
  name; the bridge asks the addon's test accessor `CraftersJournal.Assistant.Frame()` for it,
  inside `pcall`, and does nothing while the accessor is missing, errors or returns no frame.
- The farm session panel (`RIGHT -120,60`) and farm mini bar (`RIGHT -120,160`) of the
  load-on-demand module `CraftersJournal_Farming`. Both are unnamed; the bridge asks
  `CraftersJournal.FarmUI.Panel()` and `CraftersJournal.FarmUI.Mini()` for them, inside
  `pcall`. The addon anchors the panel again each time it opens it (`FarmUI.ShowPanel`), so
  the bridge post-hooks the panel's `SetPoint` and moves it again at once.
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A dragged window, a main window resized with the corner grip, a banner restored from a
  dragged spot (`CraftersJournalDB.assistant.left/top`), and a farm panel or mini bar at a
  dragged spot or placed by its top-right corner after folding or unfolding.
- The panels on the auction house, craft window and merchant window; the secure use-item
  and row mark buttons; the tab and gold drag ghosts; the minimap button.
- One side choice made against the whole spanned width: `ES:KeepTabsOnScreen` compares with
  `GetScreenWidth`, so it never fires for tabs that hang over the seam.

## Diagnostics

`/offhand diag` shows `CraftersJournalAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/brunobasas/CraftersJournal 0.81.0 (commit e7b17270, toc version
  `@project-version@`), Forever-only tocs (`## Interface: 16001`) for `CraftersJournal` and
  `CraftersJournal_Farming`. Read from source only; not run in a live client.
- Folding or unfolding the farm panel saves its place by the top-right corner in screen
  coordinates; a panel the bridge had moved then stays on the game monitor as a saved place
  and no longer follows a layout change.
- `CraftersJournal.Assistant.Frame` is marked in the source as a test accessor; if a later
  release drops it, the banner is no longer reached and stays where the addon puts it.
- Automated tests pass (tests/bridge-craftersjournal.lua). Live Forever QA is pending.
