# Offhand Layouts for Retail and Forever

Upgrading leaves Blizzard layouts in place. The library starts empty for a character
who has never used it. Opening Edit Mode or logging in does not start an import.

## First setup

On Retail, use a keyboard and mouse. Save your Blizzard HUD on one screen
and begin the guide before spanning. When prompted, span WoW, confirm
placement and choose **Create Mainhand HUD Layout**. If both exports are
available and the library is empty, Offhand saves and links **One screen**
and **Two screens**. Linking these copies needs no extra Blizzard slots.

Creating the Mainhand layout still needs room in Blizzard Edit Mode. The
first **Apply** also needs one free character slot for a shared working
layout. After resizing, confirm **Apply** and reload if asked before you
move frames. Check the active copy before saving. If you already have a
library or started with the window spanned, use the manual options below.

## Copy existing layouts

Choose **Edit Mode > Layout > Offhand Layouts > Import Blizzard layouts**. Review
the number of new copies and accept or cancel. Import works even with all five
character slots occupied. It leaves the active HUD and the Blizzard slots unchanged.

Offhand copies compatible custom account and character layouts for the current
input style. It skips presets, its own working slot, invalid exports and duplicate
exports for the same setup. A name collision adds a suffix such as ` (2)`.
If the source changes before confirmation, start the import again.
Copies use the display and HUD addon settings present at import time. Blizzard
layouts made for a different screen arrangement may need adjustment after applying.

## Save or switch one layout

Open Edit Mode, open the layout dropdown, then choose **Offhand Layouts > Save as new**.
This copies the saved Blizzard HUD for this character. Save or revert any pending edits first.
The menu also offers **Manage layouts** to rename or delete a copy. None of these actions
creates, renames or deletes a Blizzard layout.

To use a copy, choose its name, close Edit Mode and confirm **Apply**. Saving edits
before closing cancels that selection. Accept the reload prompt after the working layout
changes. Save edits to the active working layout in Edit Mode to update the selected copy.
Make another copy first if you want to keep the original.

## Switching between one screen and two

**Choose the matching HUD before moving anything in Edit Mode.** Companion changes
the size and position of the game window. Check the selected layout after each change.
Saving changes to the same Blizzard layout at both sizes edits the same set of anchors.

For a setup using ordinary Blizzard layouts, keep a separate named layout for each
window size. Export the current layout first. After **Restore Window**, select or
create your single-screen layout before editing. After **Span WoW Now**, select
the spanned layout again. If Forever offers **Use Modern** and **Restore Saved
Layout**, those buttons can take you to the built-in preset and back. Choosing
another layout manually can cancel the return prompt.

### Link two Offhand copies

1. While spanned, use **Offhand Layouts > Save as new** to copy your saved HUD.
   Give it a name such as **Two screens**.
2. Open **Offhand Layouts > Manage layouts > Two screens > Link to spanned screens**.
   Choose **Keep current panel preset** or a compatible preset from **Panel layouts**.
   Confirm the link. Linking only records your choice.
3. Use **Restore Window**. Select a suitable Blizzard layout for one screen before
   changing any anchors. Save a separate Offhand copy named **One screen** and
   repeat step 2 using **Link to one screen**. Importing everything at one window
   size records that size for every imported copy.
4. Select **One screen** in **Offhand Layouts**, close Edit Mode and confirm
   **Apply**. Accept the reload prompt if shown. Now reopen Edit Mode to make changes.
5. During play, use **Span WoW Now** or **Restore Window** and wait for the window
   to settle. Confirm **Apply** in WoW to switch to the matching copy and its
   optional panel preset. Accept the reload prompt if shown. Cancel leaves the
   current HUD selected. Check the active copy before editing.

Offhand offers a switch when you change display modes. At login, it can also
offer a matching linked copy if WoW lost the working slot or restored a layout
for the other display mode. Offhand waits for **Apply** before changing the HUD.
If you miss the prompt, select the matching copy manually as in step 4.
If you span the window while the single-screen offer is open, wait for the
prompt to show your spanned copy before clicking **Apply**.
If it's unavailable, check window size, input style, HUD addons and the active
Offhand settings profile. If a preset disappeared, link another or choose
**Remove display link** under the copy in **Manage layouts**.

Each character can link one copy per display mode and input style. Linking a new
copy replaces that choice. A link only applies inside the Offhand settings profile
used to create it. Choose a preset for both modes if you want two different sets
of panel rules. Keeping the current preset leaves whichever preset is active in use.

DefaultUI++ and ElvUI keep their own profiles. A bar placed for two screens
can sit outside the smaller window. An ElvUI minimap anchored for a tall
desktop can appear halfway down a single screen. If that happens, set up
a separate one-screen profile in that addon and switch it when changing screens.
Offhand leaves those profiles alone. For [DefaultUI++](DPP-UPDATES.md#switching-back-to-one-screen),
type `/dpp`, open **Profiles → Current profile** and choose the original
one-screen profile or the fitted two-screen copy.

If WoW returns to a Blizzard layout after a restart, check **Offhand Layouts**
before editing. Your named copies can survive even if **Offhand Library**
disappears. Select the copy for your current screen setup, close Edit Mode
and confirm **Apply** to recreate the working slot when space is available.

While the linked one-screen copy is active, eligible panels dragged through
Offhand remember their single-screen positions on reopen. These positions stay
separate from spanned coordinates. Native bags, chat and third-party frames have
their own placement rules. A link does not take over their drag handlers.

If you saved changes to the shared slot at the wrong size, preserve them before
switching. Export the changed layout and give the working layout a different
name in Blizzard Edit Mode. Offhand can recreate its slot if space is available.

Without a saved single-screen position, a reopened workspace panel can still
appear in the middle of the restored window while Offhand keeps its second-screen
position for later.

## Storage and recovery

- Named copies live in the character's OffhandLayoutDB in SavedVariables. They have no
  five-copy limit. Back up the character's Offhand.lua before resetting settings or moving
  machines. Companion 2.1.9-beta.7 can include several characters' files in one
  recovery snapshot. Offhand keeps the library WoW loaded for the character.
  If the character data is missing, Offhand can use a fresh recovery copy only
  when its character ID matches. Keep a separate backup for each character.
- Blizzard still needs an active layout. The first application uses one character slot
  per input style, shared by subsequent selections. At capacity you can keep saving copies.
  Free a character slot yourself before the first application. Account slots stay untouched.
- If Blizzard drops the working row, open **Offhand Layouts**. Choose **Restore missing
  slot** when the last saved copy matches the current setup, or select another compatible
  copy. Close Edit Mode and confirm **Apply** to recreate the slot when space is available.
  If the row changed unexpectedly, back it up and rename it in Blizzard
  Edit Mode before trying again. Offhand checks the character, type, name and last saved
  export before replacing a row. Deleting a library copy leaves the native row in place.
- Use the same display configuration, input style and HUD owners as when saving.
  This stores Blizzard's exported systems. It doesn't switch ElvUI or DefaultUI++ profiles.
  Existing setup layouts and workspace profiles remain separate.

## Candidate checks

Run `lua tests/edit-mode-library.lua` for the simulated menu, bulk import, duplicate
and name handling, stale confirmations, working slot recovery, capacity, conflicting rows,
failed writes, reactivation and character isolation. On Forever, verify the real dropdown,
saved copies after reload, explicit application and reuse of one slot, Save and Revert,
a full relog, spec and input changes, contention with HUD addons and combat transitions.
Check the original account and character layouts and Lua errors after testing.
The [Forever Edit Mode manager](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_EditMode/Shared/EditModeManager.lua)
defines the menu tag and save events. These source checks alone cannot confirm live behavior.

### Forever-20 import and recovery checks

On Forever 1.60.1.71427, compare the native layouts and active selection before
and after cancelling and accepting an import. Repeat after reload and check that
no duplicate copies appear. With a missing working slot, cancel recovery once,
then accept it and check the selected export. The earlier Forever-19 observations
below predate the bulk import and recovery menu.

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

### Switching and character relog on the same build

A temporary addon outside the ZIP used the library's create and load actions and compared
Blizzard's active export with the Edit Mode manager, the working slot and both named copies.
The test used the same druid and addon configuration as above.

1. Created **Original HUD** and **Alternate HUD** from the same layout. Loading Alternate
   HUD created **Offhand Library** in the fifth character slot (ID 9). Both copies
   matched the active export after Reload UI.
2. Edited Tracked Bars in Blizzard Edit Mode, including changing icon padding from 5 to 6.
   Clicked **Save**. Only Alternate HUD matched the new export. The dropdown marked it
   active. Chose **Original HUD** in the submenu, closed Edit Mode, clicked **Apply**
   and reloaded. Only Original HUD matched. Loading Alternate HUD again reused ID 9.
3. Logged out to character selection and returned. Both named copies survived, but the
   native working layout disappeared and the original character layout was active.
   Selecting Alternate HUD again through the helper recreated ID 9. Its edited export
   matched the manager and the active layout after Reload UI.
4. Reselected the original character layout (ID 5) and exited normally. The account cache
   was byte-identical. The character cache retained its original header and four layouts
   followed by the recreated row. Both copies remained in the character's Offhand.lua.
   Removed the helper and restored the addon list and incidental settings changes.
   BugGrabber retained 107 entries with unchanged messages, counts and times.

**Relog limitation.** At 14:08:24 EditMode.log recorded a 13,501-byte character save
containing the edited copy. At 14:09:00 AccountData.log requested a type 14 download
with server time 1797334469 and local time 1797339768. At 14:09:02 the client loaded
10,636 bytes without the library row. The earlier [Forever trials](BETA51-QA.md)
also showed older server data. The cause remains unknown. Reapply the named copy
under **Edit Mode > Layout > Offhand Layouts** if this happens.

The separate Mainhand setup reminder appeared on reload with the working row selected.
The saved Mainhand designation still pointed to the original layout. This single-window
test did not validate placement on a spanned display. Revert, spec and input changes,
combat transitions and other HUD owners still need live checks.

The [backpack and workspace restart checks](BETA51-QA.md#forever-19-backpack-and-restart)
passed on the same ZIP. At 14:19:13 the first launch requested another type 14
download (server time 1797334469, local time 1797340141). WoW loaded 10,636 bytes,
dropping the recreated fifth layout. At 14:28:27 the next launch loaded from disk
with both timestamps at 1797340755. Both named Offhand copies survived.
