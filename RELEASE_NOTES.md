# Offhand 2.1.5 Beta 51

## Separate layouts for one and two screens on Forever

Open **Edit Mode > Layout > Offhand Layouts** and choose **Save as new** for each setup. In **Manage layouts**, link each copy to one screen or spanned screens. You can include a panel preset for your windows.

After **Restore Window** or **Span WoW Now**, wait for the window to settle, choose **Apply** in WoW and reload if prompted. Check which copy is active before moving frames. If you miss the prompt, select the copy in Offhand Layouts and close Edit Mode.

Existing Blizzard layouts stay in place. **Import Blizzard layouts** is optional and works with all five character slots full. Applying the first copy requires a free character slot. Offhand reuses one working slot per input style. Back up your layouts first. DefaultUI++ and ElvUI keep their own profiles. See the [Forever layout guide](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/main/docs/EDIT-MODE-LIBRARY.md).

## Other changes

- On Forever, use HUD preview in Offhand's recovery settings to review DefaultUI++ or ElvUI frame positions before creating a profile. Switching Offhand layouts leaves those addons' profiles selected.
- Closing the backpack on Forever cancels pending attempts to reopen it. Offhand waits until combat ends before retrying a delayed restore.
- On Retail, the reagent bag now opens beside the combined backpack after you return to one screen.
- Forever keeps your character's layout library when reading Companion recovery data. Offhand also checks for workspace shifts after reloads and instance transitions.
- OpenMap 0.8.19 supports both quest log width settings. Auto Fit can refit a widened quest log. Use `/offhand recovermap` to bring the window back to Mainhand.
- On Forever with DaylightUI 2.8.6, **Apply and reload** creates or reuses a separate profile aligned to Mainhand. Thanks to Kintrok for [PR #211](https://github.com/N4UX-GIT/Offhand-DualMonitor/pull/211).
- Offhand checks more window moves before saving them. Use `/offhand diag addons` to review conflicts and failed placements.
- To investigate timeouts or a missing merchant window, run `/offhand diag dungeon capture` before a pull or `/offhand diag merchant capture` before opening the vendor. Repeat the command without `capture` before reloading to see the results.

## Downloads

Choose the addon ZIP for a regular update or the Complete ZIP for the addon and portable Windows Companion. Windows Companion remains at [2.1.9 Beta 7](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.7). If you already have it, update only the addon.
