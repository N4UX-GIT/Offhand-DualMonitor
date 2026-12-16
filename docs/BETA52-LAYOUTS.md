# Offhand Layouts private test

The public Beta 51 wizard already creates the Mainhand HUD when the player
chooses **Create Mainhand HUD Layout**. Its optional library is Forever only.
The private `layouts52-03` package uses the Beta 51 version for testing.
It adds the library to Retail keyboard and mouse and tests automatic pairing
on Retail and Forever.

## Expected behavior

1. Begin with a clean, saved Blizzard HUD on one screen. The first-run guide
   captures its export before calibration, even while the viewport is disabled.
   It retains that first measurement across placement pages and UI reloads.
2. Span the game and confirm placement. Choose **Create Mainhand HUD Layout**.
   After successful wizard creation, check **Edit Mode → Layout → Offhand Layouts**
   for **One screen** and **Two screens**. Each copy is linked to the corresponding
   display mode for this character, input style and Offhand settings profile.
   Pairing itself uses no additional Blizzard slot.
3. Restore the window. Confirm **Apply** and reload if prompted. The first
   library load needs a free character slot. Save a distinctive HUD edit.
   Span again, confirm the other copy and check that edit stayed on one screen.
   Repeat with a reload immediately after each resize. Check the working slot
   is reused and the original Blizzard layouts remain available.
4. Check cancellation and a full character slot list. Verify no native slot
   is overwritten. Repeat on an existing profile with manual links, and with
   setup skipped or started already spanned. No automatic migration is expected.

Automatic pairing requires both validated exports and an empty library.
An ambiguous Companion window measurement can prevent capture. Existing
setups retain the manual save and link controls. The library does not switch
third-party addon profiles.

## Evidence on 16 December 2026

- The local knowledge project lacked a build-pinned API result. The
  [Retail 12.1.7 Edit Mode source](https://github.com/Gethe/wow-ui-source/blob/12.1.7/Interface/AddOns/Blizzard_EditMode/Shared/EditModeManager.lua#L1018-L1020)
  places presets ahead of the custom rows. The library reads the Retail preset
  count at runtime. Forever retains its existing three-preset check.
- During a partial live test on Retail 12.1.7.71423, Companion Beta 7,
  the initial private build skipped capture because the viewport was disabled.
  After a local correction the staged export persisted through reload.
  Retail reported three presets, four custom layouts and active ID 1.
  The requested 4000 × 2560 span reported 2100 × 1339 and a topology
  mismatch. Placement did not complete. The original installation and saved
  settings were restored. The final capture guards were added after this run.
- On Retail 12.1.7.71423 with Companion Beta 7 and `layouts52-02`, the
  first-run guide captured Modern at 2114 × 1353. A local QA helper invoked
  the guide and wizard controls in game. With a stable 4000 × 2560 span,
  the wizard created an account layout and linked **One screen** and
  **Two screens** without consuming a character slot. The active export
  matched **Two screens** after reload. The wizard recorded a partial fit
  with 13 systems skipped. Visual placement still needs review.
- **Restore Window** offered **One screen** again after a reload. Clicking
  **Apply** used one character slot and the resulting export matched the
  original Modern HUD. A second warning about the old span competed with
  the offer. Candidate `layouts52-03` suppresses that warning for an active
  or offered single-screen link. The active case passed live after reload.
  The pending offer case still needs a repeat on this build.
- Repeated attempts to span again briefly reported 4000 × 2560 in Companion
  before Retail returned to 2114 × 1353. Companion reported that the span
  did not remain valid. Offhand retained **One screen**. The reverse switch,
  slot reuse and independent edits still need a stable second span.
- After backing up both test exports, the QA helper selected Modern and
  removed only the two matching test rows. The other four custom exports
  were unchanged. Reload confirmed Modern and zero character slots in use.
  The previous addon and saved settings were restored and the helper removed.
- Candidate `layouts52-03` matched the temporary Retail installation and
  passed 281 Lua suites and 18 checker tests. ZIP SHA-256
  `1F850B7E36E5AED7A5A081C4417F2D714C8BDF0A049614B58F89312874835176`.
  Simulations do not establish live combat or protected UI behavior.
- Before release, run the steps above on both clients with the actual candidate.
  Repeat the [Forever release pass](COMPATIBILITY.md#forever-release-pass),
  including backpack and workspace restart checks. Existing receipts refer
  to older code and a different ZIP.
