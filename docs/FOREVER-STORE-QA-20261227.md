# Windows Companion Beta 10 and Forever QA, December 27, 2026

The [follow-up on store-next-qa3](FOREVER-STORE-QA3-20261227.md) covers both fixes and the completed private MSIX upgrade. The observations below describe the earlier build.

This private run used Forever 1.60.1.71619, Companion 2.1.9-beta.10 from
78108c04 and the matching Offhand 2.1.5-beta.55 addon with the viewport
fix in store-next-qa2. The executable was unchanged across all tests.
The original store-next-qa addon failed profile selection and is superseded.
There was no submission or publication.

| Tested file | SHA-256 |
| --- | --- |
| Offhand.exe | 7d98a3931e902fdde25f598009440fc2599c4a530ce26cb543e59db2cb4fc4b1 |
| Offhand-v2.1.5-beta.55-store-next-qa2.zip | 5c4ed03dee6ec555b8bf4959a4390b7d3418a6e085ea96e46223042def2706c1 |

## Test setup

Two 2560 × 1440 landscape displays at 100%, with Mainhand on the right.
A third portrait monitor was excluded. A temporary copy of the current
settings kept the original addon and account data separate from testing.
A separate QA addon logged physical pixel bounds from the bottom left,
compared the installed profile ID with the active addon layout and recorded
blocked or forbidden actions. Manual diagnostic controls ran out of combat.
Character placement used the addon's placement API. Group Finder had a
temporary saved position. Actual panel toggles used the keyboard. Baganator
was enabled for the character with the native bag open. Its close test
invoked the visible close button. No blocked or forbidden actions were
recorded. BugGrabber had 117 message entries before and after.

## Forever release checks

The [backpack check](../tests/compatibility/forever-backpack-release-store-next-qa2.json)
passed handoff, keep-open, explicit close, reload and reopening. The
[restart check](../tests/compatibility/forever-workspace-restart-store-next-qa2.json)
passed with OpenMap 0.8.19.2 (widenForLog off), Baganator 878, Syndicator
296, Chattynator 250 and the native Character panel. EllesmereUI was off.
The same positions returned twice, first after reselection and then
automatically. At 16:06:20, 16:08:45 and 16:15:52 Group Finder was closed.

| Window | Left | Bottom | Width | Height |
| --- | ---: | ---: | ---: | ---: |
| Map | 23 | 25 | 1946 | 1385 |
| Backpack | 1969 | 682 | 572 | 735 |
| Character | 131 | 654 | 828 | 635 |
| Detached chat | 1877 | 22 | 656 | 659 |
| Group Finder when open | 1116 | 587 | 601 | 702 |

## How the window was closed matters

- With Auto-span off, the picker selected PID 39216 after PID 5192 exited.
  It waited for a manual span. This was a full restart with an interval
  for replacing the addon. A separate quick restart from spanned PID 20252
  selected PID 50744 without input. The dashboard showed Auto-span off
  and the game stayed windowed beyond the configured 15-second delay.
- With Auto-span on, Restore Window followed by exit and quick relaunch
  left the picker showing closed PID 39216. PID 9272 was available in the
  picker. Selecting it at 16:08:06 triggered a span at 16:08:23. Restore
  Window explicitly clears the Forever watcher in Companion.
- With Auto-span on and PID 9272 still spanned at exit, Companion verified
  the new Forever launch at 16:15:09. It selected PID 20252, prepared the
  automatic span at 16:15:25 and reported stable graphics at 16:15:33.
  No manual picker or span input was used.

## Profile selection and open issues

The first live run on the original ZIP stayed on Default. The standard
two-display metrics omitted the schema needed by SyncCompanion. The Lua
test now passes real viewport metrics into the profile code and failed
before the fix. With the corrected ZIP, the saved active ID matched the
standard plan, the aim-aligned plan and the return to the standard plan.

The per-profile Off and On overrides produced 5120 × 1440 and 7680 × 1440
respectively. The Companion default stayed off. Only the padded geometry
and profile association were tested. Physical controller aiming, combat,
an actual graphics driver reset and other monitor pairs remain untested.

Switching the live span from standard to aligned and reloading left
OpenMap closed. The detached Chattynator window shifted from x=1877
to x=3157, on Mainhand. After returning to standard and reloading at
16:23:06, chat returned to x=1877 and the map remained closed. Pressing
M at 16:23:21 restored its original bounds. Investigate this transition
before promoting the combined release. The fixed-layout restart checks
do not cover profile transitions. The cause of the chat shift has not
been isolated to a particular addon.

## Automated checks and restoration

All 298 Lua suites, 18 compatibility checker tests and reviewed OpenMap
provider replays passed. The fresh-live check used the actual Forever
installation and the corrected private ZIP before rollback. The shared
knowledge query supplied no build-specific declaration for the diagnostic
binding and reload functions. The run used observations from the actual
71619 client. No combat or protected-action guarantee follows from this test.

The original addon and settings directories were restored after the client
exited. File hash comparisons covered 300 addon files and 661 files in WTF.
The private diagnostic addon was removed and both portable preferences
paths were checked.

## Windows upgrade scope

A test harness under the installed Beta 9 package identity used a separate
settings file and loaded the exact Beta 9 and combined Beta 10 executables.
It verified a single upgrade notice, profile data, Unicode, unknown keys,
locked writes, retries and Store update routing across the first and second
Beta 10 launches. Simulated availability produced a visible three-second
highlight. The timer stopped when hidden, resumed on show and cleared for
both up-to-date and unavailable results. This run used the installed package
identity without replacing the installed app. Microsoft Store delivery and
a real update offer remain untested.

The executable test completed 32 baseline checks, 36 first-launch checks
and 31 relaunch checks with synthetic preferences. The private MSIX for
2.1.910.0 contains the same app payload as the production-identity build.
Its manifest differs only in package name and publisher. The administrative
prompt for the separate deployment rehearsal was canceled before the
installer ran. Windows still reported the original Store-signed 2.1.909.0
and no validation package. The original Beta 9 dashboard was reopened.

Hold promotion for the profile-switch findings and the outstanding MSIX
upgrade. There was no Store flight or release draft update.
