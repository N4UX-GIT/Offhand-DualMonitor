# Beta 50 and Windows Companion Beta 7 review

12 December 2026 · Forever 1.60.1.71346 · Local preparation only

**Hold both releases pending sign-off.** The original addon ZIP matches
`f9e7a934` across 278 files. The complete ZIP contains identical addon
files and current release notes. Only the combat text change from `605b14e1`
and the changelog differ from the previous addon ZIP. The reviewed portable
archive and executable retain their original hashes.

**Passed live on the original ZIP.** The [three keyboard backpack checks](COMPATIBILITY.md#december-12-beta-50-keyboard-backpack-pass)
passed on Forever 71346. The user skipped a repeat of the Gamepad pass.
The [post-login restart](COMPATIBILITY.md#december-12-beta-50-workspace-restart)
passed on the packaged Companion. The backpack tests used the earlier local Beta 7.

## VSync recovery candidate

The separate `dist/beta50-vsync-recovery-bags/Offhand-v2.1.5-beta.50.zip`
has SHA-256 `1636c92b83466736d20b5c3c85d6799a1f76b52e5bddaddb850d081e7a817e2f`.
It includes the menu correction in `Core/HUDTransientFrames.lua` and
`Core/MenuPlacement.lua` plus the temporary backpack anchor correction
in `Core/CanvasPanelPlacement.lua` and `Core/BagPersistence.lua`. All other
archive entries match the original. The installed Forever addon matches this
test build. See the [window recovery investigation](PERFORMANCE-FOREVER-RENDERING-20261211.md#in-game-recovery-on-december-12)
for the separate window, menu and re-span observations.
The full 268 Lua suites and 24 Python tests passed on the combined code.
The player confirmed that the backpack returned to the original Offhand
position in both VSync directions. The preceding menu build passed menu,
backpack and map access in the smaller window in both directions.
The original addon ZIP and complete bundle remain unchanged.

The strict check requires the three keyboard backpack cases on the new
ZIP and a new workspace restart because runtime sources changed. Keep the
existing receipts with the original ZIP. Standalone **Restore Window**
and the **Microsoft Store upgrade** are skipped by request. Individual
downloaded addon tests are deferred to a separate thread.

## Earlier Gamepad backpack tests

**All three [earlier backpack checks](../tests/compatibility/forever-backpack-beta50-c6810174.json) passed live on `c6810174`.** On Forever 1.60.1.71346 in native Gamepad UI, the player enabled Baganator 872 through chat with the Blizzard combined backpack open on Offhand. The outgoing character record contained the native position (676.6043, 643.6680) in workspace coordinates. The player confirmed automatic Baganator reopening on Offhand without bag input. With keep-open enabled, keyboard B kept the backpack open. Closing via the radial menu survived reload and keyboard B reopened it on Offhand. The saved BugGrabber log through session 1620 contained no new errors during these checks. The previous [Beta 48 receipt](../tests/compatibility/forever-backpack-beta48-pass6.json) remains available.

The player reported two failures on `ed6ba8f5` (ZIP `354b59afe2c0ea74d829a4d2cc5683cd967545de7ce6066a75793f9d2a81b6fc`). Gamepad B left a merchant open with Blizzard bags. An enabled, visible Baganator 872 backpack did not reopen after reload. The Game Menu closed the stock bag before the provider switch, leaving that handoff untested. The keep-open keyboard setting was already on.

On `86364f07`, Lua simulations cover passive Baganator restore, explicit close, keyboard bag keys, visible stock bag handoff and Gamepad Back routing. The native merchant close button is [hidden in Gamepad UI](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua#L1322-L1329). Verify the hardware action in Forever with an empty cursor and just the stock combined bag and merchant visible. The first reload loads the new capture logic. Use a second reload for the open-backpack test.

**Passed live on `86364f07`** (ZIP `92110dbfb771a89e99458a57b285ae3e47fe10f56a78eb259aa5ca663b23dce2`). With Gamepad UI and keep-open enabled, the player confirmed that keyboard B kept Baganator open, the open backpack returned on Offhand after reload and the stick still controlled the character. Baganator had no X, so the player closed it through the radial menu. It stayed closed on reload and keyboard B reopened it. The merchant check passed with the Blizzard bag. The Game Menu closed the stock bag before switching providers. A saved native position alone does not establish a successful handoff.

**Focus twice then LT on the Blizzard combined backpack.** The player reported overlapping prompts below the bag. [Blizzard's search footer](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua#L3386-L3428) shares the bag footer's anchor. [Jump hints](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_SharedXMLBase/FocusEffectTemplates.xml#L22-L55) extend 12 units below the frame. Simulations on `c6810174` cover separate rows, mixed scales, clearance for hints and a bottom-docked bag. The player confirmed separated prompts live on this ZIP. B to leave search was not separately confirmed. Bindings and item layout are unchanged.

## Closed investigations

- **Baganator 872 combat recovery.** On the earlier `795d35aa` candidate the player confirmed that bags reopened on Offhand and movement stayed with the character after every tested combat cycle. Baganator still closes during combat in Gamepad UI. The new build retains that code. Manual focus, close and item use remain ordinary regression checks. [Evidence](COMPATIBILITY.md#december-12-controller-world-targeting-on-forever)
- **Warmane build 12340.** The reporter accepted setup and both bar replacements on private builds. Carry the changes forward and smoke-test the final pair. [Evidence and limits](WOTLK-335A-TESTING.md)

## Promotion checks

1. **OpenMap and restart.** OpenMap 0.8.18 matched the published Forever
   ZIP. The map and expanded quest pane, backpack, chat, Character position
   and closed panels matched before exit and after a manual span in-world.
   The player verified quest pane toggling, resizing and reopening. All
   four provider replays and the latest-version check passed.
   **Quick relaunch missed Auto-span.** The picker kept the closed client.
   Selecting the running client and clicking **Span WoW Now** recovered
   the workspace. **Clean launch passed** on the packaged EXE after the
   picker returned to **Waiting for a WoW window…**. The game spanned at
   character selection, and the in-world workspace retained its layout.
2. **Original addon ZIP.** Archive verification and the installed
   `--require-fresh-live` check passed on Forever 71346. Both live records
   reference the tested ZIP. A changed ZIP requires new package-specific
   checks. Recheck the affected live scenarios if runtime sources change.
3. **Companion.** The portable ZIP, standalone executable, complete bundle and unsigned test MSIX 2.1.907.0 all contain the same 2.1.9.7 EXE, SHA-256 `ac6e91e1fdf4da634d54f3266f47d4ded7ec5568b2f47233e6015783ac8f1444`. MSIX structure, identity and executable parity passed. The previous local Beta 7 process used a different build of the same version. All 45 differing bytes were in the PE timestamp, module ID and its generated type name. A fixture passed 25 portable and 47 installed-package persistence checks using the existing 2.1.905.0 Store identity. Cold Auto-span passed. Check VSync recovery in both directions and remembered aim with the final packaged pair. [Companion preparation](COMPANION-NEXT-RELEASE-PREPARATION.md)
   The [rapid-relaunch fix](COMPANION-NEXT-RELEASE-PREPARATION.md#forever-restarts-on-december-12)
   is in a separate test EXE. The live retry spanned automatically after
   Companion observed a short gap. Overlapping shutdown passed with
   fixture windows and remains unconfirmed in Forever. Before promoting
   this change, rebuild and reverify the Companion, bundle and MSIX.
4. **Distribution.** The changelog and bundle notes include the healing fix.
   All 11 catalogs contain the Beta 50 setup page and locale checks passed.
   The [US Store catalog](https://displaycatalog.mp.microsoft.com/v7.0/products/9PL4PW84Q90W?market=US&languages=en-us)
   listed 2.1.905.0 on December 12. The [published downloads](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases)
   were still Beta 49 and Beta 6. Keep those links until the replacement
   assets exist and their hashes match. At `f9e7a934` the legacy build
   explicitly excludes both `v2.1.5-beta.50` and `v2.1.9-beta.7`. None of
   the five dedicated release jobs targets either tag. The earlier
   Companion source revision `d5d72756` and main at `2558d804` lack both
   exclusions. The Companion source tree is identical at `d5d72756` and
   `f9e7a934`. Recheck the workflow if choosing another tag target.
5. **Integration.** A trial merge with `main` at `2558d804` found conflicts
   in CI, CodeQL, the in-game setup guide and the manual spanning guide.
   A local preview retained the current main branch filters and Beta 50
   placement labels. The three proposed release-link updates passed the
   10-page website test with 575 local references. No merge or deployment
   took place. Main adds a contributor section to the packaged README.
   Verify against the exact release revision. If the ZIP changes, repeat
   its package-specific checks.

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

- Run the [priority Forever bridge checks](COMPATIBILITY.md#december-10-beta-50-preparation-on-forever).
  The December 12 installation contains Total RP 3 3.5.7, DungeonsForever
  2.2.50, Grid2 4.1.17 and OpenXP 2.0.16. Check popup reuse, minimap
  positioning, saved layouts and combat controls respectively. Spot-check
  the remaining new windows. PR #188 stays separate on `codex/pr188-installed-audit`.
- **Incoming combat text passed the local in-combat check on `605b14e1`.** Both scroll fields were secure after a heal and the player reported normal sizing. BugGrabber session 1626 showed no increase from the 72 failures through session 1623. The private `beta50-combattext2` ZIP verified against all 278 files of that revision. Its runtime matches the local test, with QA markers in the six archived manifests. See the [remaining layout and scroll checks](COMPATIBILITY.md#december-10-incoming-combat-text-on-forever). Archive verification confirmed the same combat text runtime in the final ZIP. The in-combat observation belongs to the test build.
- The custom-workspace taskbar report remains deferred pending reporter diagnostics.
- Automated checks passed for 268 Lua suites, 24 Python tests, all 11 locale catalogs and four reviewed OpenMap replays. Companion checks covered seven aim layouts, recovery, preferences, dashboard scaling, custom auto-span, workspace regions, layout documents, rollback on both architectures, portable and Store-context persistence, update routing and the interaction boundary. The complete ZIP includes updated Beta 50 notes. Recheck availability at publication.

## Local package checksums

| Artifact | SHA-256 |
| --- | --- |
| Addon ZIP | `f27ab162b4caf1bb6c0322bc559676e0d000c1a37b6a04fa1c87a0984a725727` |
| Complete ZIP | `be679b53a07c651e33e157446ddbb2b74adba41907ee2badd651906ef1807f59` |
| Portable ZIP | `3e98bc87ef39aacb1673e9808f609620a31bea6422fa0ac449344d3370cc78dd` |
| Unsigned MSIX test build | `84d3f54264af3646df307abf5fd73b340ade17db581fff5c0c9471fd4332a3d9` |
