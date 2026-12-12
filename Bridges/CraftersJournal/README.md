# Built-in Crafter's Journal Bridge

Built-in Offhand bridge (`Bridges/CraftersJournal/Bridge.lua`) for **Crafter's Journal**. Its
`/cj` window, options, What's New, help, dialogs, investment windows and route assistant
banner open on UIParent's centre or top, which with Offhand is the seam between monitors. The
bridge moves them to the game monitor. It is inert (no frame, hook or timer) unless Crafter's
Journal (folder `CraftersJournal`) is loaded on the Forever client.

## What it does

- `CraftersJournalMainFrame` (`CENTER 0,0`). The addon puts it back on `CENTER` when its
  first tab leaves the screen (`ES:KeepTabsOnScreen`), so the bridge post-hooks its
  `SetPoint` and moves it again at once.
- `CraftersJournalOptionsFrame` (`CENTER 0,0`), `CraftersJournalWhatsNew` and
  `CraftersJournalAssistantHelp` (`CENTER 0,40`), `CraftersJournalExportDialog`,
  `CraftersJournalReportDialog` and `CraftersJournalPostConfirm` (`CENTER 0,120`),
  `CraftersJournalInvestEntry` and `CraftersJournalInvestCraft` (`CENTER 0,60`).
- The route assistant banner (`TOP 0,-140` until the player drags it). It has no global
  name; the bridge asks the addon's test accessor `CraftersJournal.Assistant.Frame()` for it,
  inside `pcall`, and does nothing while the accessor is missing, errors or returns no frame.
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.

## What it leaves alone

- A dragged window, a main window resized with the corner grip, and a banner restored from a
  dragged spot (`CraftersJournalDB.assistant.left/top`).
- The panels on the auction house, craft window and merchant window; the secure use-item
  and row mark buttons; the tab drag ghost; the minimap button.
- The Farm panels: only the developer's copy (with the unpackaged `DevTools.lua`) creates them.
- One side choice made against the whole spanned width: `ES:KeepTabsOnScreen` compares with
  `GetScreenWidth`, so it never fires for tabs that hang over the seam.

## Diagnostics

`/offhand diag` shows `CraftersJournalAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against github.com/brunobasas/CraftersJournal commit eb9a114c (toc version
  `@project-version@`, repository head), a Forever-only toc (`## Interface: 16001`). Read from
  source only; not run in a live client.
- `CraftersJournal.Assistant.Frame` is marked in the source as a test accessor; if a later
  release drops it, the banner is no longer reached and stays where the addon puts it.
- Automated tests pass (tests/bridge-craftersjournal.lua). Live Forever QA is pending.
