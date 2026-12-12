# Beta 50 and Windows Companion Beta 7 review

12 December 2026 · Forever 1.60.1.71346 · Local preparation only

## Full merge for review

The local release branch includes the changes since Beta 49 for the addon
and Windows Companion. It contains the current main revision `2558d804`
and the original heads of PRs #184 through #190, including the follow-up
fixes for provider ownership, popups and placement. The macOS and Linux
development branches are separate.

**Awaiting live verification and release approval.** The addon built from
`3d9a01e3` contains 285 files. The [earlier run](#earlier-279-file-candidate)
used a different ZIP. That run cannot establish the results of the
backpack and full restart checks on this one. Both were flagged when
comparing the new ZIP with the Forever 71346 installation. The six
additional integrations, the guide and its translations change the
package. Five of these integrations have earlier isolated window checks.
Auctioneer has no live result. See the [provider review](FOREVER-INDIVIDUAL-BRIDGES-20261212.md).

The archive passed verification against the merged source. The Complete
bundle carries the identical addon and the portable and Store packages
contain the same executable. All 275 Lua suites, 32 Python tests, 11
locale checks, four OpenMap replays and website checks passed. The five
guide pages were checked in all eleven languages with the narrow layout
simulation. Check the guide in Forever with `/offhand whatsnew` during the
next live pass. No remote changes, tags or publication.

| Candidate file | SHA-256 |
| --- | --- |
| Addon ZIP | `5770f5ed650d9aca8b12712deaee56ecfd16843e71cdbe705621f559bc826d17` |
| Complete ZIP | `79d5466411dcb341d8207b4a5da88e810cb928ff776478a10de626ae091a91e4` |

The [Windows hashes](#local-package-checksums-for-9e17c9b5) are unchanged.
See the [staging instructions](BETA50-STAGING.md) before promotion.

## Earlier 279-file candidate

**The earlier replacement ZIP passed both live release checks.** The
[individual bridge retests](FOREVER-INDIVIDUAL-BRIDGES-20261212.md) on the
rebuilt addon from `9e17c9b5` passed for Guidelime, Narcissus and the four
providers affected by the optional dependency limit. The new Complete
bundle includes the same 279 addon files. The Companion executable and
portable ZIP are unchanged. Keep the old `c7a755d8` addon ZIP and its
matching bundle out of distribution. Nothing has been published.

The [keyboard backpack checks and full client restart](COMPATIBILITY.md#december-12-replacement-beta-50)
used the new ZIP and portable Beta 7. After the manual in-world span,
the map, expanded quest pane, chat and backpack returned to Offhand.
Character stayed closed until opened with C. All five measured positions
matched their pre-exit samples. The [release procedure](BETA50-STAGING.md)
requires both records to match the reviewed files.

## Earlier VSync recovery candidate

The separate `dist/beta50-vsync-recovery-bags/Offhand-v2.1.5-beta.50.zip`
has SHA-256 `1636c92b83466736d20b5c3c85d6799a1f76b52e5bddaddb850d081e7a817e2f`.
It includes the menu correction in `Core/HUDTransientFrames.lua` and
`Core/MenuPlacement.lua` plus the temporary backpack anchor correction
in `Core/CanvasPanelPlacement.lua` and `Core/BagPersistence.lua`. All other
archive entries match the original. The installed Forever addon matched this
test build at the time. See the [window recovery investigation](PERFORMANCE-FOREVER-RENDERING-20261211.md#in-game-recovery-on-december-12)
for the separate window, menu and re-span observations.
The full 268 Lua suites and 24 Python tests passed on the combined code.
The player confirmed that the backpack returned to the original Offhand
position in both VSync directions. The preceding menu build passed menu,
backpack and map access in the smaller window in both directions.
The original addon ZIP and complete bundle remain unchanged.

The earlier `858ed5fb` ZIP had the same 278 payload files as the VSync
test archive. Standalone **Restore Window** and the **Microsoft Store
upgrade** were skipped by request. The separate provider pass excluded
Auctionator.

## Earlier Gamepad backpack tests

**All three [earlier backpack checks](../tests/compatibility/forever-backpack-beta50-c6810174.json) passed live on `c6810174`.** On Forever 1.60.1.71346 in native Gamepad UI, the player enabled Baganator 872 through chat with the Blizzard combined backpack open on Offhand. The outgoing character record contained the native position (676.6043, 643.6680) in workspace coordinates. The player confirmed automatic Baganator reopening on Offhand without bag input. With keep-open enabled, keyboard B kept the backpack open. Closing via the radial menu survived reload and keyboard B reopened it on Offhand. The saved BugGrabber log through session 1620 contained no new errors during these checks. The previous [Beta 48 receipt](../tests/compatibility/forever-backpack-beta48-pass6.json) remains available.

The player reported two failures on `ed6ba8f5` (ZIP `354b59afe2c0ea74d829a4d2cc5683cd967545de7ce6066a75793f9d2a81b6fc`). Gamepad B left a merchant open with Blizzard bags. An enabled, visible Baganator 872 backpack did not reopen after reload. The Game Menu closed the stock bag before the provider switch, leaving that handoff untested. The keep-open keyboard setting was already on.

On `86364f07`, Lua simulations cover passive Baganator restore, explicit close, keyboard bag keys, visible stock bag handoff and Gamepad Back routing. The native merchant close button is [hidden in Gamepad UI](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua#L1322-L1329). Verify the hardware action in Forever with an empty cursor and just the stock combined bag and merchant visible. The first reload loads the new capture logic. Use a second reload for the open-backpack test.

**Passed live on `86364f07`** (ZIP `92110dbfb771a89e99458a57b285ae3e47fe10f56a78eb259aa5ca663b23dce2`). With Gamepad UI and keep-open enabled, the player confirmed that keyboard B kept Baganator open, the open backpack returned on Offhand after reload and the stick still controlled the character. Baganator had no X, so the player closed it through the radial menu. It stayed closed on reload and keyboard B reopened it. The merchant check passed with the Blizzard bag. The Game Menu closed the stock bag before switching providers. A saved native position alone does not establish a successful handoff.

**Focus twice then LT on the Blizzard combined backpack.** The player reported overlapping prompts below the bag. [Blizzard's search footer](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua#L3386-L3428) shares the bag footer's anchor. [Jump hints](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_SharedXMLBase/FocusEffectTemplates.xml#L22-L55) extend 12 units below the frame. Simulations on `c6810174` cover separate rows, mixed scales, clearance for hints and a bottom-docked bag. The player confirmed separated prompts live on this ZIP. B to leave search was not separately confirmed. Bindings and item layout are unchanged.

## Closed investigations

- **Baganator 872 combat recovery.** On the earlier `795d35aa` candidate the player confirmed that bags reopened on Offhand and movement stayed with the character after every tested combat cycle. Baganator still closes during combat in Gamepad UI. The new build retains that code. Manual focus, close and item use remain ordinary regression checks. [Evidence](COMPATIBILITY.md#december-12-controller-world-targeting-on-forever)
- **Warmane build 12340.** The user confirmed the final-build smoke test was already performed. This closes the requested check. The earlier reporter acceptance covers setup and both bar replacements on private builds. [Evidence and limits](WOTLK-335A-TESTING.md)

## Earlier 279-file promotion checks

1. **OpenMap and restart.** OpenMap 0.8.18 and all four reviewed replays
   passed. The earlier run covered map resizing, pane toggling, reopening
   and a full restart. The replacement ZIP passed the full restart on
   Forever with the existing OpenMap 0.8.18 installation.
2. **Addon.** Archive verification and the installed compatibility check
   passed on Forever 71346. The backpack and restart receipts both
   match the new ZIP and packaged executable.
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
   The previous staging folders are superseded. Remote review and publication remain pending.
5. **Integration.** Local merge `53c61b53` includes `origin/main` at
   `2558d804`. CI and CodeQL use main's branch filters. Both guides retain
   Beta 50's placement labels. Website integrity passed for 10 pages
   and 575 references. The replacement runtime includes the merged README
   and the bridge corrections. It supersedes pre-merge source `5d0c0c60`.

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
  Social Diary and Whisper Messenger registration in live retests. Guidelime held the saved guide and arrow
  positions on reopen. The Narcissus character view fit on Mainhand.
  Deliberate drags, active cinematic letterboxing and combat scenarios
  remain open. The other six bridges from PR #188 were separate in that build.
- **Incoming combat text passed the local in-combat check on `605b14e1`.** Both scroll fields were secure after a heal and the player reported normal sizing. BugGrabber session 1626 showed no increase from the 72 failures through session 1623. The private `beta50-combattext2` ZIP verified against all 278 files of that revision. Its runtime matches the local test, with QA markers in the six archived manifests. See the [remaining layout and scroll checks](COMPATIBILITY.md#december-10-incoming-combat-text-on-forever). Archive verification confirmed the same combat text runtime in the final ZIP. The in-combat observation belongs to the test build.
- The custom-workspace taskbar report remains deferred pending reporter diagnostics.
- Automated checks passed for 269 Lua suites, 32 Python tests, all 11 locale catalogs and four reviewed OpenMap replays. Companion checks covered seven aim layouts, recovery, preferences, dashboard scaling, custom auto-span, workspace regions, layout documents, rollback on both architectures, portable and Store-context persistence, update routing and the interaction boundary. The complete ZIP includes updated Beta 50 notes. Recheck availability at publication.

## Local package checksums for 9e17c9b5

| Artifact | SHA-256 |
| --- | --- |
| Addon ZIP | `57a2f6c7e5cc57f23f0c64731da4f8f4790c571c7ce909f4d0c3a049727c5786` |
| Complete ZIP | `b414a03a54f3f0ab1e8ce8fa6f5f6efa02ed885c0cded26c34c5c8838dab1e40` |
| Portable ZIP | `cdf8169702ba206e3b2701faa7c4ae1dab23edcbbdf43d2a4e70d65c7ff6b8ef` |
| Companion EXE | `26a1ba8c49717ef2e9591a1ef1af57b716fb1656f97aae4f0fcb55f340643614` |
| Earlier unsigned MSIX test build | `649bc43c333fe5b3ef438bc99cb7980f7b51e599a8e2a1a0b38cc20e392ecff9` |
