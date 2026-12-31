# Website Review 7 – detached chat during map restore

31 December 2026 · Private Windows run · Forever 1.60.1 build 71619

Tested Offhand 2.1.5 Beta 56 `desk-review7-fix3` with portable Companion
2.1.9 Beta 11. The [previous run](review7-forever.md) used `desk-review7-fix1`.

- Addon ZIP SHA-256 `0376790f6ee7f48e6e1556868cfac1d154e4ef297fef2d2327789379aad03001`
- Companion SHA-256 `0603d9d58b0e31a698e47c1b85f450a025824c6c038fd087039ff793df5f28aa`
- Right Mainhand, 5120 × 1440 across two of three displays, keyboard, Align Gamepad Aim off.
- OpenMap v0.8.19.2, Baganator 879, Syndicator 296, Background Studio artwork,
  Prat 3.9.117 toggled for comparison, Chattynator disabled. Two previously empty
  Blizzard chat slots served as detached panes. The temporary observer used the
  native drag-stop path and local test lines. No messages were sent.

## What was visible

With the map closed, chat geometry changed early during loading, but the first
visible test lines were already at the saved positions. This held with both
addons, Prat alone, Offhand alone and neither (both2/3, prat5, oh8, native6).
Prat's timestamps account for a different horizontal text origin. Geometry
events alone would have misidentified this as visible movement.

On reload with map restore, the west test line was visible at its saved position
for about 65–85 ms before the map covered it. The east line stayed visible.
This happened with Prat on and off (six11–13) and with Character closed
(map14/15). The scroll area reported visible before its tiles painted
(layer16/17). The first backing trial hid the line, but an empty tab still
showed through in fix2 with and without Prat (37–39). The tab draws above the
chat body. Empty-pane controls were repeated with neither addon and Prat alone
(43/44). Run 42 had a temporary observer error with Offhand disabled and was
excluded. The observer was corrected before the repeat.

## Change and verification

On Forever, OpenMap opts into a temporary, mouse-disabled matte behind the
opaque map interior during the existing two-update Background Studio hold.
It draws above the observed chat body and tab levels and below map tiles.
The scroll area must be fully inside the workspace. The backing clears on
geometry change, close, loss of eligibility or expiry. It does not move chat,
change its alpha or write anchors. Transparent, maximized, partly contained
and unknown map configurations skip this treatment.

| Final ZIP test | Observation |
| --- | --- |
| Empty tabs, 47 | Inspected 213 changed crops. No west tab showed through. East remained visible. |
| Local text, 48–50 | Prat on, off, on. Of 2,464 samples, 1,742 fell in the measurement interval (631 + 556 + 555). Zero west text hits in that interval. East appeared at (3577,561) with timestamps and (3509,561) without. No west tab flash in the reviewed crops. |
| Boundary control, 54 | A lower test stripe remained visible up to x=26 beside the scroll edge at x=26.6. The higher 158 px stripe remained visible across it. |
| Closed pane, 55 | No east text returned after explicit close. |

**Fresh login is different.** In fresh53 the west line was visible in its saved
position from 16154.6 to 16624.7 ms and gone by 16642.2 ms, about 0.49 s.
The map was still closed during the wait. The earlier fresh24 showed similar
timing. Offhand waits for zone information on the fresh-login reopen path.
The fix leaves chat readable until a map is present. The exact contribution
of zone readiness to that interval was not measured.

[Optical samples](review7-forever/fix3-pixels.csv) use top-left span pixels and
time since capture start. A text hit required at least 50 matching colored
pixels over a span wider than 72 px. The first four seconds were excluded from
hit counts to avoid pre-reload text. Captures have independent clocks.
Median intervals for 48–50 were 16.3–16.5 ms. Sampling can miss shorter
events. Tab inspection was separate from this text detector.

## Release checks on the same ZIP

- [Workspace restart](../../tests/compatibility/forever-workspace-restart.json)
  matched the map, quest panel, bag, Character and both detached panes to
  0.1 physical px on normal reloads, after interrupting session 51 on the
  first update with three panels still closed, and after exiting in 52 and
  restarting through Battle.net with automatic span in 53. Closing Character
  and east chat in 54 left both closed at 5 and 10 seconds in 55. The remaining
  four retained their rectangles.
- [Backpack](../../tests/compatibility/forever-backpack-release.json)
  passed the closed guard, native combined to Baganator handoff, keep-open
  bag key, explicit close, closed reload and normal reopen in 56–58.
  The reopened rectangle was (1963.7, 687.9, 572.3, 735.0).
- The observer recorded zero Lua errors and zero blocked or forbidden events
  in the final sessions 46–58. See [windows](review7-forever/fix3-windows.csv),
  [chat](review7-forever/fix3-chat.csv) and [bag](review7-forever/fix3-bag.csv).
  Frame records use bottom-left x, y, width, height and effective alpha.
  A dash means no visible rectangle. In the chat CSV, `11` means Offhand and
  Prat were enabled and `10` means only Offhand of the two. W indicates
  workspace and M indicates Mainhand. The CSV retains event samples and
  omits per-update rows from the 813 chat observations.

The installed ZIP passed the compatibility check with fresh live records and
unchanged providers (145 installed, zero requiring review). All 315 Lua
suites, 18 checker tests and 10 reviewed OpenMap replays passed. After exit,
the temporary observer was removed and QA10i, the 22 addon selections,
original chat slots, profiles, layouts, artwork and Companion settings were
restored. Two comparisons matched all 720 protected files. The desktop
reservation was released.

This pass does not establish physical chat dragging, guild traffic, combat,
controller input, other display arrangements or other clients. See the
[release checklist](../BETA56-READINESS.md).
