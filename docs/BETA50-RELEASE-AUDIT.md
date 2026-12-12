# Beta 50 and Windows Companion Beta 7 review

12 December 2026 · Forever 1.60.1.71346 · Local preparation only

**Hold the addon and Complete bundle.** The [individual bridge pass](FOREVER-INDIVIDUAL-BRIDGES-20261212.md)
found four missing registrations and a separate Guidelime placement issue.
The current package passed the narrower backpack and restart checks. The addon ZIP
matches all 278 files at `858ed5fb`. The standalone Companion includes
the rapid-relaunch fix. The complete bundle contains the same addon and
executable plus the updated release notes. Files are under
`dist/beta50-beta7-858ed5fb/`. The [release procedure](BETA50-STAGING.md)
uses the same binaries in two local folders under `dist/beta50-companion7-release/`.
Nothing has been published.

The [keyboard backpack pass](COMPATIBILITY.md#december-12-beta-50-keyboard-backpack-pass)
and [workspace restart](COMPATIBILITY.md#december-12-beta-50-workspace-restart)
both match the current package and installed Forever sources.
The provider switch left a small visual offset after reopening the bag.
Its saved position was unchanged and the restart reproduced the pre-exit
layout. The original `f9e7a934` receipts remain available for comparison.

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

The new addon ZIP has the same 278 payload files as that VSync test
archive. Both current live records use the new ZIP hash. Standalone **Restore Window**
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
- **Warmane build 12340.** The user confirmed the final-build smoke test was already performed. This closes the requested check. The earlier reporter acceptance covers setup and both bar replacements on private builds. [Evidence and limits](WOTLK-335A-TESTING.md)

## Promotion checks

1. **OpenMap and restart passed.** The manual span after the Windows
   restart restored the open map, quest pane, backpack and chat with
   Character and Collections closed. C reopened Character in place. The
   earlier run covered map resizing, pane toggling and reopening. OpenMap
   0.8.18 and all four provider replays passed.
2. **Addon passed.** Archive verification and the installed
   `--require-fresh-live` check passed on Forever 71346. Both live records
   reference the tested ZIP. A changed ZIP requires new package-specific
   checks. Recheck affected live scenarios if runtime sources change.
3. **Companion.** The portable ZIP, standalone executable, complete bundle
   and unsigned test MSIX 2.1.907.0 contain the same 2.1.9.7 executable.
   MSIX structure, identity and executable parity passed. The packaged
   assembly remembered aim on and off in isolated preference tests.
   The original Beta 7 missed a quick relaunch. The [updated executable](COMPANION-NEXT-RELEASE-PREPARATION.md#forever-restarts-on-december-12)
   spanned automatically on the live retry after observing a short gap.
   Process overlap and ambiguous clients were tested with fixtures.
   A true overlapping shutdown remains unconfirmed in Forever.
4. **Distribution.** The changelog and bundle notes include the healing fix.
   All 11 catalogs contain the Beta 50 setup page and locale checks passed.
   The [US Store catalog](https://displaycatalog.mp.microsoft.com/v7.0/products/9PL4PW84Q90W?market=US&languages=en-us)
   listed 2.1.905.0 on December 12. The [published downloads](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases)
   were still Beta 49 and Beta 6. Keep those links until the replacement
   assets exist and their hashes match. The legacy build excludes both tags.
   The [manual workflow](../.github/workflows/beta50-review.yml) checks
   the selected release and can verify an existing draft with read access.
   Both packages were staged locally. Remote review and publication remain pending.
5. **Integration.** Local merge `53c61b53` includes `origin/main` at
   `2558d804`. CI and CodeQL use main's current branch filters. Both guides
   retain Beta 50's placement labels. Website integrity passed for 10 pages
   and 575 references. The separately rebuilt merge ZIP verified against
   that merge. After line-ending normalization, only the contributor section
   in README changed the packaged content. The proposed release source
   `5d0c0c60` includes the tested addon, both receipts and the bundle notes.
   A different ZIP requires new package-specific checks.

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

- The [December 12 bridge checks](FOREVER-INDIVIDUAL-BRIDGES-20261212.md)
  covered 17 providers. The split manifest restored Total RP 3, OpenXP,
  Social Diary and Whisper Messenger registration in live retests. Check
  Guidelime on the replacement build, then refresh package-bound evidence.
  Deliberate drags and combat scenarios remain open. PR #188 stays separate.
- **Incoming combat text passed the local in-combat check on `605b14e1`.** Both scroll fields were secure after a heal and the player reported normal sizing. BugGrabber session 1626 showed no increase from the 72 failures through session 1623. The private `beta50-combattext2` ZIP verified against all 278 files of that revision. Its runtime matches the local test, with QA markers in the six archived manifests. See the [remaining layout and scroll checks](COMPATIBILITY.md#december-10-incoming-combat-text-on-forever). Archive verification confirmed the same combat text runtime in the final ZIP. The in-combat observation belongs to the test build.
- The custom-workspace taskbar report remains deferred pending reporter diagnostics.
- Automated checks passed for 268 Lua suites, 24 Python tests, all 11 locale catalogs and four reviewed OpenMap replays. Companion checks covered seven aim layouts, recovery, preferences, dashboard scaling, custom auto-span, workspace regions, layout documents, rollback on both architectures, portable and Store-context persistence, update routing and the interaction boundary. The complete ZIP includes updated Beta 50 notes. Recheck availability at publication.

## Local package checksums for 858ed5fb

| Artifact | SHA-256 |
| --- | --- |
| Addon ZIP | `c7a755d8a17e1c278794f54091725308649f313a00f94dbd77f946f457236580` |
| Complete ZIP | `009656b631921861bcb88a1b442c1e879f35f96246f9ff8a19aa8abdd10f3af3` |
| Portable ZIP | `cdf8169702ba206e3b2701faa7c4ae1dab23edcbbdf43d2a4e70d65c7ff6b8ef` |
| Companion EXE | `26a1ba8c49717ef2e9591a1ef1af57b716fb1656f97aae4f0fcb55f340643614` |
| Unsigned MSIX test build | `649bc43c333fe5b3ef438bc99cb7980f7b51e599a8e2a1a0b38cc20e392ecff9` |
