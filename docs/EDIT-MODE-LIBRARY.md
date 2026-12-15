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
