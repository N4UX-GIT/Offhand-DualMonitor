# Beta 50 and Windows Companion Beta 7 review

12 December 2026 · Forever 1.60.1.71346 · Local preparation only

**Hold both releases pending sign-off.** Addon `86364f07` is installed from `Offhand-v2.1.5-beta.50.zip`, SHA-256 `92110dbfb771a89e99458a57b285ae3e47fe10f56a78eb259aa5ca663b23dce2`. All 278 archive files verified. The five changed Lua files matched the previous installed ZIP before replacement. Generated topology, coverage and Forever state were preserved.

## Backpack retest

The player reported two failures on `ed6ba8f5` (ZIP `354b59afe2c0ea74d829a4d2cc5683cd967545de7ce6066a75793f9d2a81b6fc`). Gamepad B left a merchant open with Blizzard bags. An enabled, visible Baganator 872 backpack did not reopen after reload. The Game Menu closed the stock bag before the provider switch, leaving that handoff untested. The keep-open keyboard setting was already on.

On `86364f07`, Lua simulations cover passive Baganator restore, explicit close, keyboard bag keys, visible stock bag handoff and Gamepad Back routing. The native merchant close button is [hidden in Gamepad UI](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua#L1322-L1329). Verify the hardware action in Forever with an empty cursor and just the stock combined bag and merchant visible. The first reload loads the new capture logic. Use a second reload for the open-backpack test.

**Passed live on the installed ZIP.** With Gamepad UI and keep-open enabled, the player confirmed that keyboard B kept Baganator open, the open backpack returned on Offhand after reload and the stick still controlled the character.

## Closed investigations

- **Baganator 872 combat recovery.** On the earlier `795d35aa` candidate the player confirmed that bags reopened on Offhand and movement stayed with the character after every tested combat cycle. Baganator still closes during combat in Gamepad UI. The new build retains that code. Manual focus, close and item use remain ordinary regression checks. [Evidence](COMPATIBILITY.md#december-12-controller-world-targeting-on-forever)
- **Warmane build 12340.** The reporter accepted setup and both bar replacements on private builds. Carry the changes forward and smoke-test the final pair. [Evidence and limits](WOTLK-335A-TESTING.md)

## Promotion checks

1. **OpenMap and restart.** Installed 0.8.18, last live record 0.8.16, latest Forever release 0.8.18. [Upstream changes](https://github.com/openmap-world/openmap/compare/v0.8.17...v0.8.18) introduce API 7 and normalize saved and resized window positions against UIParent. Body width remains separate from the quest pane. All four reviewed provider replays passed. Use 0.8.18 for a new in-game check of window size, quest pane, resize, close/reopen and full restart. Do not substitute replay results for the live record.
2. **Final addon ZIP.** Run the [Forever release pass](COMPATIBILITY.md#forever-release-pass) against the actual proposed artifact. Check Blizzard-to-Baganator handoff, keep-open key, explicit close and reload, then quit, relaunch and re-span with map, character panel, backpack and detached chat. Check closed windows too. Both active receipts still refer to 71139. Re-run the archive verifier, provider check with `--check-latest` and compatibility check with `--require-fresh-live` on the tested installation.
3. **Companion.** The portable ZIP, standalone executable, complete bundle and unsigned test MSIX 2.1.907.0 all contain the same 2.1.9.7 EXE, SHA-256 `ac6e91e1fdf4da634d54f3266f47d4ded7ec5568b2f47233e6015783ac8f1444`. MSIX structure, identity and executable parity passed. The existing local Beta 7 process used a different build of the same version. All 45 differing bytes were in the PE timestamp, module ID and its generated type name. A fixture passed 25 portable and 47 installed-package persistence checks using the existing 2.1.905.0 Store identity. An actual upgrade, cold auto-span, restore, VSync in both directions and remembered aim still need checks with the packaged pair. [Companion preparation](COMPANION-NEXT-RELEASE-PREPARATION.md)
4. **Release details.** Confirm localized What's New text, Store availability and version separately from the paired version, finalize changelog, website links and checksums. The legacy tag job now excludes both upcoming tags locally. Ensure those exclusions reach both tag revisions before tagging. Review the distribution branches and exact artifacts before publication.

## Gamepad UI positioning pass

| Surface | Evidence and next check |
| --- | --- |
| Items window and Loot / Loot All / Close | On `beta50-gamepad-ui` the player confirmed the centered list and footer, with a brief jump from [Blizzard's cursor placement](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/LootFrame.lua#L254-L275). **Passed live on `beta50-gamepad-ui2`.** The player confirmed the flicker was gone after the correction moved to the first update. Check long lists, selection, close, auto-loot, Edit Mode and blocked actions. |
| Persistent input hints | The player confirmed Mainhand placement on the first candidate. Recheck the five-unit inset in both focus and world modes after the shared anchor change. |
| Standalone LB/RB on Offhand | The player reproduced these only while chat input was open, including outside combat. [Blizzard's chat dock](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua#L2097-L2117) supplies previous and next tab hints. Chattynator 248 hides the original tabs in Core/Overrides.lua lines 153–157. Leave chat bindings and focus intact. |
| Action-bar editor | [The editor and its preview](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_GamepadActionBars/ActionBarEditFrame.xml#L105-L155) use independent UIParent anchors. The second candidate translates the default center and bottom +25 to Mainhand outside combat. Instructions keep the native +75 offset. Simulation covered padded, ordinary and mirrored spans, scale, ownership and restoration. **Passed live on `beta50-gamepad-ui2`.** The player confirmed Edit Action Bars worked as intended on Mainhand. The subsequent live Spellbook check covered the spell tooltip and canceling the binding preview. No slot assignment was requested. |
| In-game Store | **Passed live on `beta50-gamepad-ui3`.** On a 4000×2560 span the original window straddled Offhand and the gap above Mainhand. [The catalog](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_CatalogShop/Blizzard_CatalogShop.lua#L74-L76) uses the full window center. Offhand translates its stock anchor and reserves space for the footer. The player confirmed centered placement and B to close. No purchase or checkout interaction. |
| Merchant and quest panels | The player confirmed placement and Back. Closing a merchant focused the previously passive backpack. **Passed live on `beta50-gamepad-ui4`** after using [Blizzard's return to character control](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_GamepadSharedUtility/FrameControlsManager.lua#L500-L538) with a merchant and a single pre-existing Offhand backpack. A separate replay of FrameHidden with stub focus handlers covered both passive and deliberate UI focus. |
| Main radial, Character, map, settings and social panels | Check individually and stacked, including Back, focus swaps, saved positions, clipping and restore. Keep intentional Offhand positions. |
| Reticle, ping and navigation | Original full-display alignment passed physical testing. The saved Secondary Area passed geometry checks only. Repeat NPC hover, two cooldown-separated pings and a hold there. HUD navigation follows the selected control, flyouts follow buttons and soft cursor positions are dynamic. Leave these anchors alone. |

## Other sign-off items

- Run the [priority Forever bridge checks](COMPATIBILITY.md#december-10-beta-50-preparation-on-forever) for Total RP 3, DungeonsForever, Grid2 and OpenXP. Spot-check the remaining new windows. PR #188 stays separate on `codex/pr188-installed-audit`.
- **Combat text needs separate investigation.** Before the bag update, BugGrabber session 1606 recorded 70 occurrences of a secret-number comparison in [CombatText.lua line 364](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_CombatText/Shared/CombatText.lua#L351-L370) with execution tainted by Offhand. The stack was unavailable. Review the writes to Blizzard's scroll coordinates in `Core/HUDTransientFrames.lua` and repeat the [incoming healing check](COMPATIBILITY.md#december-10-incoming-combat-text-on-forever) in and out of combat. The custom-workspace taskbar report remains deferred pending reporter diagnostics.
- Automated checks passed for 268 Lua suites, 24 Python tests, all 11 locale catalogs and four reviewed OpenMap replays. Companion checks covered seven aim layouts, recovery, preferences, dashboard scaling, custom auto-span, workspace regions, layout documents, rollback on both architectures, portable and Store-context persistence, update routing and the interaction boundary. The complete ZIP includes updated Beta 50 notes. The published download link and public Store version still need confirmation at release.

## Local package checksums

| Artifact | SHA-256 |
| --- | --- |
| Complete ZIP | `cd51b9240b062052fd69a953cea758c39fecd44340c9e3f1dd07482f6ad7fab4` |
| Portable ZIP | `3e98bc87ef39aacb1673e9808f609620a31bea6422fa0ac449344d3370cc78dd` |
| Unsigned MSIX test build | `84d3f54264af3646df307abf5fd73b340ade17db581fff5c0c9471fd4332a3d9` |
