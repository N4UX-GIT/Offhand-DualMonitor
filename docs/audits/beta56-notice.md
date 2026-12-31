# Beta 56 in-game update notice and Forever release checks

31 December 2026 · Windows Forever 1.60.1.71619 · Local packages only

This replaces the two active Forever checks from the [earlier rehearsal](beta56-release.md).
The build used revision `03621d82c843b5f31790b1faf59ba2fa37e1258d` on
`codex/beta56-release-prep`. The previous receipts are archived for
[backpacks](beta56-notice/forever-backpack-release-before-notice.json)
and [workspace restart](beta56-notice/forever-workspace-restart-before-notice.json).

| File | SHA-256 |
| --- | --- |
| Offhand-v2.1.5-beta.56.zip | `7bf7f3a060c0f4cbc78c7169bddaa81b8365bd3f59de8637012fc28c9ee66240` |
| Offhand-Complete-v2.1.5-beta.56.zip | `722d2f90d01fdc32f0f442e478405b5c33cdfbfcfe413faa487524ed1f4e99bc` |
| Offhand-Companion-v2.1.9-beta.11.zip | `67f65b0fdefff86a7aec3a1589dee36b9fe23e898bad71109bb05c36ad136eb1` |
| Offhand.exe | `0603d9d58b0e31a698e47c1b85f450a025824c6c038fd087039ff793df5f28aa` |

## Setup and notice

The session used right Mainhand, a 5120 × 1440 span, keyboard mode and Align
Gamepad Aim off. Both launches used the same portable Beta 11 executable.
The test profile had already seen a private Beta 56. After backup, the
previously seen release was set to Beta 55 to exercise the upgrade notice.
This isolates the notification from a full profile migration.

The [notice samples](beta56-notice/notice.csv) show the first page centered
at (3840, 720), the release link ending in `v2.1.5-beta.56`, dismissal
persisting across reload and the slash handler for `/offhand whatsnew`
reopening the first page. In-game captures cover setup, recovery, Forever
and Companion in English. The link was displayed without visiting the site.

## Backpack and workspace

- [Backpack samples](beta56-notice/bag.csv) show native combined bags in
  session 2. After enabling Baganator 879 with Syndicator 296, its single
  view opened before bag input at t1 in session 3 and stayed open through t10.
  B left the bag open with keep-open enabled. Invoking the close button
  closed it through session 4 t10. B restored the same rectangle.
- [Panel samples](beta56-notice/windows.csv) and [chat checkpoints](beta56-notice/chat.csv)
  cover OpenMap v0.8.19.2, its quest pane, the backpack, Character and
  two detached Blizzard test chats with Prat 3.9.117. Temporary local
  test text and a test control exercised the chat placement handler.
  Chattynator was disabled. No messages were sent.
- The six rectangles at session 4 exit matched t10 and exit in 5 through 7.
  The first two attempts to interrupt restoration finished as ordinary
  reloads. In session 8 a guarded second reload fired on update 1 at
  813 ms with restoration pending and all four panels still closed.
  Session 9 recovered all six rectangles at t10 and exit.
- After a full client exit and Battle.net relaunch the Companion automatically
  spanned before login. All six rectangles matched at t5 and t10 in session
  10 before panel input. After closing Character and the Mainhand chat,
  those two stayed closed in session 11 and the other four matched at t5 and t10.
- Across 11 UI loads the observer recorded no blocked or forbidden actions
  or Lua errors in 472 chat, 61 bag and 14 notice samples. The chat CSV
  retains checkpoints and omits intervening per-update samples.

Attended gameplay, controller input, physical chat dragging, other clients
and layouts, and website testing were outside this repeat. Signed Store
installation and upgrade remain open.

## Package checks and cleanup

Compared with the earlier rehearsal, only `UI/WhatsNew.lua` and the 11
locale files changed in each archive (305 entries in the addon, 312 in
Complete). The portable ZIP and EXE were byte identical.

The installed comparison with `--require-fresh-live`, `--package` and
`--require-unchanged-providers` passed for both active scopes before
restoration. The check found zero installed differences, 145 installed
providers with none requiring review, six manifests, 292 runtime Lua files
and 315 passing Lua suites. The 18 checker tests and the latest OpenMap
replays passed. The shared knowledge scan separately reports 71 historical
update alerts and 35 drift entries. These counts cover a different baseline.

The client and portable Companion closed. The temporary observer was
removed, the 35 test screenshots were moved out of the game folder, and
all 720 protected files matched the backup on two checks. The desktop
reservation was released.
