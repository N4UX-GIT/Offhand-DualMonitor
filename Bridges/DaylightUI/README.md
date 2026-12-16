# Built-in DaylightUI Bridge

Built-in Offhand bridge (`Bridges/DaylightUI/*.lua`) that keeps **DaylightUI**
on Offhand's Mainhand (game) monitor on Forever without requiring a second
addon folder, dependency, or separate SavedVariables file.

When DaylightUI is not installed or disabled, the bridge exits immediately on
load with zero frames, hooks, or slash commands. When DaylightUI is enabled,
`Offhand_Forever.toc`'s `## OptionalDeps: DaylightUI` guarantees DaylightUI
loads first, and the bridge activates automatically through `Offhand.API`
([docs/BRIDGES.md](../../docs/BRIDGES.md)).

`Init.lua` also registers DaylightUI facts on every client, even when DaylightUI
was not there when it loaded (facts only, no frame or hook; formerly in
Offhand's core): `PlayerSpellsFrame` and `ClassTrainerFrame` count as parked
on Forever while their parent is one of DaylightUI's live `Win.Followers`
holders (frame rule `parkedNativePanel`, reason `daylight-parked`), and
`DaylightUIBook` and `DaylightUINpc` join the panel placement diagnostics.

## What it does

- **Anchor area and mover defaults:** Creates `OffhandDaylightUIArea` over
  Offhand's game rectangle so DaylightUI default movers, windows, pop-ups, top
  banners, AFK screen, "Welcome back" text, and Unlock Mode's Lock button stay
  on the game monitor. Since DaylightUI 2.6.1 the zone title, level-up and
  reputation banners and the welcome line each sit in a holder registered as a
  mover (`DaylightUIZoneTitleHolder`, `DaylightUILevelUpHolder`,
  `DaylightUIRepBannerHolder`, `DaylightUIWelcomeHolder`), so they are placed
  through the mover defaults; the per-banner redirect (`DaylightUIZoneTitle`,
  `DaylightUILevelUp`, `DaylightUIRepBanner`) and the "Welcome back" redirect
  remain only for older versions. Mover defaults in both of DaylightUI's
  `Movers.DEFAULTS` forms (`{ x, y }` and 2.6's `{ at, ax, ay }`) are shifted
  onto the game rectangle. Positions dragged manually by the player are
  preserved.
- **Edit Mode layout:** Shifts DaylightUI's Edit Mode layout anchors onto the
  game rectangle when rebuilt. Prompts first with **"Apply and reload"** (or
  `/ohdaylight apply`). DaylightUI 2.2.1 (`EditMode.ImportLayout`) and
  2.2.3–2.8.5 (`EditMode.Replace`) have the current profile's layout replaced.
  DaylightUI 2.8.6+ refuses profile replacement by other addons
  (`Plugins.KeepsProfiles`), so the bridge adds a new profile instead
  (`Profiles.Create`, then `EditMode.Install` with the moved layout, e.g.
  "Main Offhand"), switches the character to it and leaves the current
  profile unchanged. Offhand reuses a saved copy for the same original and
  monitor setup when its layout still exists. A repeat on the aligned copy
  does nothing. If creation, layout installation or selection fails, Offhand
  stops without reloading or rewriting the original layout. DaylightUI may
  retain an unused copy after a partial failure.
- **Scenes, DataBar, loot rolls, and followers:** Fits DaylightUI's fishing and
  crafting scene, campfire and sleeping-bag scene, Last Light death scene
  (`DaylightUILastLight`: the shade, its fills, the pool of light, the return
  ring and the motes, repainted for the game rectangle after each of
  DaylightUI's frames), and InfoPanel DataBar to the game rectangle; anchors loot rolls to Offhand's Group Loot Rolls spot unless
  placed with DaylightUI's handle; prevents Offhand's placement from hiding
  any DaylightUI window that replaces a game window (vendor, trainer,
  mailbox, auction house and the others listed below).
- **World map & bags:** Stands DaylightUI's map mover aside while Offhand owns
  the compact world map, and keeps `DaylightUIBag` open on Offhand when
  pressing Escape. A bag already open on Offhand stays open when the auction
  house, mailbox or a merchant closes, including by Escape, and so does a bag
  the player opens on Offhand during the visit. A bag one of those windows
  opened itself still closes with it.
- **Learned addon windows:** Excludes `DaylightUI_*` HUD/mover modules from
  Offhand's generic addon window picker, pauses selection while DaylightUI's
  Unlock Mode is active, and allows `DaylightUIOptions` (`options/panel.lua`)
  with native fade-on-Escape preserved.

## Windows DaylightUI replaces or restyles

Written against DaylightUI 2.5.3. The profile path was checked against [2.8.6 source](https://github.com/dayightt/DaylightUI/tree/bb647527736ffe6e856f74b305f63212990946e7). The bridge covers
(`DaylightUI`, `DaylightUI_AuctionHouse`, `DaylightUI_Bags`,
`DaylightUI_Skins`, `DaylightUI_Quests`). A *parked* game window is reparented
under one of DaylightUI's holders (`Win.Followers.aside`: shown, alpha 0, scale
0.001; `Win.Followers.hidden`: a hidden frame at scale 1) while DaylightUI shows
its own window in its place. Two mechanisms keep these shown on Offhand:

- **parked report:** `Windows.lua` `IsParkedNativePanel` answers true for any
  frame whose parent is a `Win.Followers` holder or `DUI.Char.Follow.hidden`, so
  Offhand's Mainhand placement, auto-open, single-screen hide, gamepad
  placement and drag recording leave it alone (`Init.lua`'s frame rule repeats
  this for `PlayerSpellsFrame` and `ClassTrainerFrame` on Forever).
- **not a takeover:** `Scenes.lua` wraps `Win.Followers.Away` and `Home`, which
  every follower definition shares, so an aside-parked window Offhand restored
  to a saved workspace spot (an offset a thousand times larger under the
  holder) is not read as taken by another addon. Without it, DaylightUI closed
  its own window and no window showed at all.

| Window | Game frame(s) | DaylightUI mechanism | Covered by |
| --- | --- | --- | --- |
| Vendor (`DaylightUINpc`, shop page) | `MerchantFrame` | `Win.Follow` key `npc`, aside | parked report, not a takeover |
| Trainer (`DaylightUINpc`, train page) | `ClassTrainerFrame` | `Win.Follow` key `npc`, aside | parked report (+ `Init.lua` rule), not a takeover |
| NPC talk window (`DaylightUINpc`, or `DaylightUINpcScene` in the immersive look) | `GossipFrame`, `QuestFrame` | `Win.Follow` key `npc`, hidden | parked report; hidden holder never reads as a takeover |
| Mailbox (`DaylightUIMail`) | `MailFrame` | `Win.Follow` key `mail`, aside | parked report, not a takeover |
| Open letter (inbox page of `DaylightUIMail`) | `OpenMailFrame` | `Win.Follow` key `mail`, hidden | parked report; hidden holder |
| Auction house (`DaylightUIAuctionHouse`) | `AuctionHouseFrame` | `Win.Follow` key `auctionhouse`, aside | parked report, not a takeover |
| Inspect (`DaylightUIInspect`) | `InspectFrame` | `Win.Follow` key `inspect`, aside | parked report, not a takeover |
| Legacy (`DaylightUILegacy`) | `LegacySystemFrame` | `Win.Follow` key `legacy`, aside | parked report, not a takeover, reload persistence |
| Spellbook and talents (`DaylightUIBook`) | `PlayerSpellsFrame` | `Win.Follow` key `book`, aside | parked report (+ `Init.lua` rule), not a takeover, reload persistence |
| Professions (`DaylightUICraft`) | `ProfessionsFrame` | `Win.Follow` key `craft`, aside | parked report, not a takeover, reload persistence, Escape guard |
| Social (`DaylightUISocial`) | `SocialUIFrame` | `Win.Follow` key `social`, hidden | parked report; hidden holder; reload persistence |
| Guild (`DaylightUIGuild`, 2.6) | `CommunitiesFrame` | `Win.Follow` key `guild`, hidden | parked report; hidden holder; closed on single-screen recovery; no Escape protection and not reopened after a reload: DaylightUI never opens the game's guild window from addon code (opened or loaded that way, Guild Control runs tainted), and the bridge neither loads `Blizzard_Communities` nor shows `CommunitiesFrame` |
| Group finder (`DaylightUILfg`) | `LFGParentFrame` | `Win.Follow` key `lfg`, hidden | parked report; hidden holder; reload persistence |
| Character (`DaylightUICharacter`) | `CharacterFrame` | `DUI.Char.Follow.hidden` (own follower, no takeover check) | parked report, reload persistence |
| Bags (`DaylightUIBag`) | container frames | `DaylightUI_Bags` `OpenClose.hidden` | `Bags.lua` (Escape, reload persistence) |
| Bank (`DaylightUIBank`) | `BankFrame` | `DaylightUI_Bags` private hidden frame, or the aside holder until the first bank tab | aside case: parked report; the bank window does not follow `BankFrame`'s spot |
| Restyled game windows (collections, macros, achievements, encounter journal, and others; `CommunitiesFrame` is excluded from `WindowMove` forwarding to avoid Guild Control taint) | the game's own frames | `DaylightUI_Skins` packs restyle in place; `WindowMove` moves them | ordinary Offhand panels; `Windows.lua` forwards `WindowMove` drags and resets (except excluded frames) |
| Quest tracker | `ObjectiveTrackerFrame` | `DaylightUI_Quests` empties it (alpha 0) and draws its own | not a window; tracker spot follows the layout half |

Proven by `tests/bridge-daylightui-parked.lua` (each aside and hidden window
above with a follower definition) and `tests/bridge-daylightui-windows.lua`.

## Commands and storage

- `/ohdaylight` — shows the game rectangle, layout status, map owner, and loot roll position.
- `/ohdaylight apply` prompts to align DaylightUI with the game rectangle. On 2.8.6+ it creates or reuses a separate profile for this monitor setup.
- Stored inside `OffhandDB.bridges.DaylightUI` (account-wide), with one-time
  migration from legacy `DaylightOffhandDB.rect`. If the standalone
  `DaylightOffhand` addon is still enabled, the layout half stands down cleanly
  so offsets are never doubled.

## Origin and evidence

- Layout bridge originally authored by **Kintrok (`@DCtheGeek`)** as
  `DaylightOffhand` and submitted in PR #136; map and bag adapters moved from
  `Core/DaylightMapCompatibility.lua` and `Core/BagPersistence.lua`.
- Automated tests pass (`tests/bridges-contract.lua`,
  `tests/bridge-daylightui-layout.lua`, `tests/bridge-daylightui-map.lua`,
  `tests/bridge-daylightui-windows.lua`, `tests/bridge-daylightui-parked.lua`,
  `tests/learned-addon-windows.lua`, `tests/baganator-persistence.lua`).
  Live Forever QA with DaylightUI 2.2.3 is pending in this packaged form.
