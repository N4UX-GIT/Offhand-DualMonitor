# Offhand Companion for Linux: changes

Offhand and the Offhand Companion are designed and made by N4UX (https://www.offhandwow.com/); Linux version by
Abysmal Kabal. Each release's section below is also its release notes.

## 0.9.0

- Lighter on the system: the watcher's check every 2 seconds now uses one connection to the display server instead
  of five (about 14 ms down to 6 ms), and the app window's own timer about a third of what it was with WoW running.
- The activity log stays small: past 1 MB the older lines move to `companion.log.1`, so it never uses more than
  about 2 MB. Before, it could grow without limit.
- Updates are only downloaded over https.
- Addon updates keep the two newest backups of the old addon by date (from v2.1.10 on, sorting by name could
  have removed the newest one).
- New checks: the watcher spans WoW again after it is closed and reopened (on two window managers), and the
  tests no longer touch your own Companion settings or log.

## 0.8.11

- An Offhand addon update or reinstall, by any method (CurseForge, WowUp, Wago, a zip copied by hand), no longer
  stops auto-span with "The topology changed outside Companion". A layout someone else wrote still stops it.

## 0.8.10

- Span review, diagnostics, and guidance for WoW replacing its window (Offhand Beta 6).

## 0.8.9

- Project Ascension (Conquest of Azeroth): its client is recognised.
