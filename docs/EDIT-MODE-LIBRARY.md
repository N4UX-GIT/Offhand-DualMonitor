# Offhand Layouts for Forever

Open Edit Mode, open the layout dropdown, then choose **Offhand Layouts > Save as new**.
This copies the saved Blizzard HUD for this character. Save or revert any pending edits first.
The menu also offers **Manage layouts** to rename or delete a copy. None of these actions
creates, renames or deletes a Blizzard layout.

To use a copy, choose its name, close Edit Mode and confirm **Apply**. Saving edits
before closing cancels that selection. Accept the reload prompt after the working layout
changes. Save edits to the active working layout in Edit Mode to update the selected copy.
Make another copy first if you want to keep the original.

## Storage and recovery

- Named copies live in the character's OffhandLayoutDB in SavedVariables. They have no
  five-copy limit. Back up the character's Offhand.lua before resetting settings or moving
  machines. The Companion recovery snapshot excludes this library.
- Blizzard still needs an active layout. The first application uses one character slot
  per input style, shared by subsequent selections. At capacity you can keep saving copies.
  Free a character slot yourself before the first application. Account slots stay untouched.
- If Blizzard drops the working row, select a saved copy again to recreate it when space
  is available. If the row changed unexpectedly, back it up and rename it in Blizzard
  Edit Mode before trying again. Offhand checks the character, type, name and last saved
  export before replacing a row. Deleting a library copy leaves the native row in place.
- Use the same display configuration, input style and HUD owners as when saving.
  This stores Blizzard's exported systems. It doesn't switch ElvUI or DefaultUI++ profiles.
  Existing setup layouts and workspace profiles remain separate.

## Candidate checks

Run `lua tests/edit-mode-library.lua` for the simulated menu, capacity, conflicting rows,
failed writes, reactivation and character isolation. On Forever, verify the real dropdown,
saved copies after reload, explicit application and reuse of one slot, Save and Revert,
a full relog, spec and input changes, contention with HUD addons and combat transitions.
Check the original account and character layouts and Lua errors after testing.
The [Forever Edit Mode manager](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_EditMode/Shared/EditModeManager.lua)
defines the menu tag and save events. These source checks alone cannot confirm live behavior.

### Forever 1.60.1.71427 live check on 15 December 2026

The private Beta 51 candidate `forever-19` matched commit `c8bb7b04`. Its ZIP SHA-256 was
`6bbf92c3402c5e46bf500c1e42e431f768ea5320943dc3106c24080583cb041b`.
The installed copy retained the local Companion topology and Forever recovery files.
The test used a druid in a single window with keyboard and mouse, DefaultUI++ 0.8.2
enabled and ElvUI and DaylightUI disabled.

1. Kept the current HUD in the span recovery prompt. Opened Edit Mode and used
   **Layout > Offhand Layouts > Save as new**. Named a copy and clicked **Create**.
2. Closed Edit Mode and ran `/reload`. The submenu showed the copy and **Manage layouts**.
   The same four character layouts and one account layout remained, with the original selected.
3. Selected the copy and closed Edit Mode. The working-slot confirmation appeared.
   Clicked **Cancel** and exited the test client normally. The saved export was present
   with an empty slot table. Both native Edit Mode caches matched their pretest hashes.
   BugGrabber message, count and timestamp fields showed no differences. Restored the
   pretest addon settings, including the previous character file, and checked their hashes.

Native application, slot reuse and saving edits back to a copy still need live testing.
The separate backpack and workspace restart checks require new runs on this ZIP.
