# First map on QA10i R2

**Follow-up.** See [R4 live results and remaining checks](first-map-qa10i-r4.md). The checklist below describes R2 at the time it was tested.

31 December 2026 · Private verification only · WoW Forever 1.60.1.71619

The follow-up branch `codex/first-map-qa10i` starts at QA10i `0a9711f1`. The first pass used `57e9ec5f`. The corrected candidate is **`49a942ee`**. The installed QA10i baseline and the original checkout are unchanged.

## What to expect

- On a fresh Windows Companion setup, check the split after reloading. **Confirm & open map** saves a position on Offhand and continues to the HUD step. **Confirm & set up HUD** keeps the previous flow. Alignment, scale, backup and HUD choices remain available.
- The shortcut needs an eligible compact map. A saved position, another active workspace preset, an unsupported owner or a reserved input state can prevent the offer. The add-on rechecks the current profile, provider, geometry and bounds before reporting success. If placement fails, finish setup and check Map settings. A successful first map keeps the scanner and window placement actions.
- On a local standard pair with a selected game screen, checking a third recognizable display opens a draft. Cancel preserves the pair. Save validates a plan before writing it. Spanning still requires the usual action. **Advanced → Workspace layout → Multiple workspaces** supports a full game display and up to three separate workspace displays with the paired build. It is distinct from the flexible single-monitor editor.
- Setup shows advice for a confirmed mixed HDR/SDR plan using the existing Windows mode reading. It cannot measure game brightness. Companion leaves HDR settings alone.
- The EllesmereUI bridge retains the backup advice and prompts a Mainhand check for bars, unit frames and the tracker. It does not import or change the player's profile automatically.
- The optional website example covers side-by-side screens, a narrower screen above or below a wide one, portrait, three screens and a single ultrawide. It never reads the visitor's desktop. The flexible editor still needs 480 × 600 pixels per workspace inside the WoW window. Letterbox bars generated outside that window are unavailable.

## What was observed

**Real hardware.** Two 2560 × 1440 landscape HDR screens and a 1440 × 2560 portrait SDR screen, all at 100% scaling. Both runs used empty Offhand account and character settings on the existing QA character, with other third-party add-ons disabled. No permanent HUD layout was created.

- [x] The first build warned when switching from an HDR pair to HDR plus SDR and cleared the warning after switching back. We did not span the mixed pair or change system color settings.
- [x] The first three-display draft placed both rectangles at their monitors' top-left corners. Its backing surface exceeded the existing limit. R2 starts new areas nearer the game. On the same hardware the editor validated two 800 × 1080 areas, offset by 1760 horizontally on the left and 1120 vertically on the right. Cancel preserved the original two checked displays. No three-screen span was applied.
- [x] On both builds the backup page appeared and **Use Companion** led to placement. A manual span made a 5120 × 1440 surface. Before the first reload the guide chose the provisional right screen. The header arrows moved it to the selected left Mainhand. The new topology became available on reload and the guide centered on Mainhand.
- [x] Both runs opened the Blizzard map and quest log on the right before the HUD decision. The entire title bar was visible. The HUD wizard stayed on the left. **Finish Without HUD Layout** required explicit confirmation.
- [x] R2 removed obsolete instructions to drag an already placed map. The completion dialog confirmed the saved map and **Find Addon Windows** opened the scanner. **Window placement** and **Done** remained available. After another reload the HUD reminder appeared. Choosing **Later** and reopening the map returned it to the right. SavedVariables contained setup completion, a map position and the HUD reminder. The test covered manual reopening. It did not establish automatic opening at login.
- [x] Restore Window returned both tests to the original 1920 × 1080 client area. No visible Lua error appeared in these flows. Both test clients and private Companions were closed. The original Store Companion was reopened and Battle.net left open. The 715 protected files matched their original hashes and all six temporary captures were removed.
- [x] The shared reservation stayed with this thread through both runs. The second client launch used the held reservation without repeating the gate scan immediately beforehand. Ownership was rechecked during cleanup and then released.

## Local checks on R2

- [x] Compatibility passed for six manifests, 292 runtime Lua files and 315 Lua suites. The 18 checker tests and the full 112-test Python run passed. These are overlapping counts.
- [x] The bridge audit, ten reviewed OpenMap replay cases through 0.8.19.2, and the installed package comparison passed. Provider source comparison covered 145 installed providers. Only the stock map was exercised live for this change.
- [x] 24 Companion test scripts passed, plus Production, Retail and Forever graphics recovery variants. The four-monitor test includes role order, cancellation isolation, a closer draft and rejection of a manually enlarged surface. Lua accepted the generated schema 2 and 3 layouts.
- [x] Website integrity passed for ten pages and 595 local references. Playwright covered 12 desktop and narrow viewport runs of five layouts with keyboard swaps, animation endpoints and reduced motion, nine emulated touch tours and 50 page-width checks.
- [x] The private package matched all 305 add-on files at the tested revision. Standalone, portable and complete inventories and all four checksums passed. See `dist/paired-first-map-qa10i-r2/checksums-sha256.txt`.

## Still open before promotion

- [ ] Rerun both **forever-backpack-release** and **forever-workspace-restart** with this exact source and package. Earlier live receipts do not apply. Require fresh live evidence before release.
- [ ] Test actual EllesmereUI and OpenMap setups. Verify backup, HUD selection, profile preservation, the target map's title bar, the scanner and a restart. Hand-check stock HUD creation and reload as well.
- [ ] Apply a three- and four-display layout on suitable hardware. Check the default workspace, boundaries, swapped screens, disconnected display recovery, portrait and unequal stacked configurations, Windows scaling, frame rate and mixed HDR appearance.
- [ ] Repeat the [attended and distribution checks](../BETA56-READINESS.md#attend-these-checks-before-sign-off), including combat, controller, merchant, bank, item interactions and physical drag tests. The private companion remains 2.1.9-beta.10 while public manifests specify beta.9. Keep this site and these binaries private.

## Evidence basis

Local source, the shared WoW knowledge status and setup search, the Forever 1.60.1.71619 EllesmereUI bridge query, and the shared 31 December Offhand / Twinmap note guided this check. The older setup-position note describes a different client build. The current observations above and the live add-on source take precedence. The [Reddit discussion](https://www.reddit.com/r/wowforever/comments/1yuamk7/praise_for_offhand_addon/) supplies usability reports. It provides no comparative completion rate.
