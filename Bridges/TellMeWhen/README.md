# Built-in TellMeWhen Bridge

Built-in Offhand bridge (`Bridges/TellMeWhen/Bridge.lua`) for **TellMeWhen**. Its icon groups,
its cursor dummy and its notices and small windows open on UIParent's centre or top, which with
Offhand is the seam between monitors. The bridge moves them to the game monitor. It is inert (no
frame, hook or timer) unless TellMeWhen (folder `TellMeWhen`; options in the load-on-demand
folder `TellMeWhen_Options`) is loaded on the Forever client.

**Untested in game.** This bridge was written from TellMeWhen's source and has only run against
Offhand's mock client. The parts most at risk:

- The icon group handling. It rests on TellMeWhen re-anchoring every group from its stored
  point on each lock toggle, and on the icon editor being the frame `TellMeWhen_IconEditor` (or
  `TMW.IE`) opened through `TMW.IE:Load`. If either is wrong on the live client, a group could
  stay on the game monitor while the icons are unlocked, and a scale change or resize made then
  would store the moved spot as the player's own (see below).
- A group's first fit after login is worked out before TellMeWhen sets the group's scale, so it
  can sit at the wrong offset for up to half a second until the next refresh.
- The cursor dummy and the options windows are plain spots and the least at risk.

## What it does

- `TMW_CursorAnchor` (the pink "TMW" cursor dummy while unlocked, `CENTER 0,100`),
  `TellMeWhen_ConfigWarning` (`TOP 0,-60`), `TellMeWhen_NoGroupsWarning` (`TOP 0,-180`),
  `TellMeWhen_DBRestoredNofication` and `TellMeWhen_CpuProfileDialog` (`CENTER 0,50`),
  `TellMeWhen_ChangelogStandalone` and `TellMeWhen_ColorPicker` (`CENTER 0,0`).
- Icon groups `TellMeWhen_Group<n>` (profile groups) and `TellMeWhen_GlobalGroup<n>` (global
  groups), learned as TellMeWhen creates them. A fresh profile has one group at `CENTER 0,0`,
  exactly on the seam, and every new group starts there.
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.

### Icon groups: held only while locked

TellMeWhen measures a group and stores what it measures as the group's position after a drag,
a resize, a scale change and an edit of the anchor fields in the group settings. On a group the
bridge moved, that would store the game monitor spot as the player's own, and with Offhand off
the group would then sit off centre. None of those can happen while TellMeWhen is locked and its
icon editor is closed, so the bridge holds a group only then:

- Locked, editor closed: a group still at TellMeWhen's untouched default (stored point
  `CENTER` of `UIParent` at `0,0`) is moved to the centre of the game monitor, at once each
  time TellMeWhen anchors it again.
- Unlocked (configuration mode), or the icon editor open: every group goes back to the spot
  TellMeWhen stored, on the seam for a default group. What TellMeWhen then measures and stores
  is the group's real position. Opening the editor brings the groups back at once.
- Never in combat: a group may hold protected icons. A group anchored again in combat waits for
  the first refresh after it.

The cost: in configuration mode the groups are shown where TellMeWhen really keeps them, which
for an untouched group is the seam. Drag a group once to place it for good; the bridge then
leaves it alone.

## What it leaves alone

- A group the player placed (dragged, resized off its default, given other anchor fields, or
  anchored to another frame or the cursor), and the cursor dummy after a drag.
- The icon editor `TellMeWhen_IconEditor`, `TellMeWhen_GUIDConflictResolveDialog` and
  `TellMeWhen_ConfirmImportedLuaDialog`: each has two anchors (`CENTER` and `TOP 0,-60` of
  UIParent) and the shared helper fits only one-anchor frames. No existing bridge has a fit for
  such a pair to follow, so they still open across the seam.
- The Screen Flash animation: one texture TellMeWhen creates on UIParent itself, filling every
  monitor. It is opt-in per icon event.
- The Screen Shake animation caches WorldFrame's anchors on its first play of a session and
  puts exactly those back after every later shake. If the Offhand geometry changes after the
  first shake, the next shake restores the old world frame anchors until Offhand's next layout
  pass. Opt-in per icon event; not changed.
- TellMeWhen's own drop-down lists, kept inside the whole spanned screen
  (`Options/TMWUIDropDownMenu.lua`): near the game monitor's right edge a submenu opens onto the
  next monitor.
- The edge case of combat configuration: with "allow configuration in combat" on, an editor
  opened in combat while the icons are locked does not bring a held group back until combat
  ends.
- Frames that hang off a group or the editor; tooltips on their owners.

## Diagnostics

`/offhand diag` shows `TellMeWhenAnchors=<moved>/<total> TellMeWhenGroups=<moved>/<known>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/ascott18/TellMeWhen commit 3132f1a (toc version 12.1.7,
  Interface 16001). Not run in a live client.
- Automated tests pass (tests/bridge-tellmewhen.lua). Live Forever QA is pending.
