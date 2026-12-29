# Forever QA9v • OpenMap and HUD editors

29–30 December 2026. Forever 1.60.1.71619, Moonweaver, Silverpine Forest. Two 2560 × 1440 displays, right Mainhand, 5120 × 1440 game window, keyboard, Align Gamepad Aim off. Companion 2.1.9-beta.10. The normal configuration had 22 enabled entries including Blizzard modules. A temporary observer recorded events, map coordinates, editor handles and frame rectangles in each run.

The candidate is Offhand 2.1.5-beta.56 `forever-qa9v`, based on the Grid2 commit `1e03b8f2`. Comparing the two 302-file packages after normalizing line endings and the candidate tag gives seven changed Lua files. All Grid2 code is included. QA9v ZIP SHA-256 is `111be9e4c507f3c244869c3e134853076c1668c1ff776415a7bbdbb4d29d7737`.

## OpenMap 0.8.19.2

[Recorded map events](qa9v-openmap.csv) use seconds since PLAYER_LOGIN, independent for each session. The preference was player-centered. Each pair used a new process followed by a UI reload without moving the character. The disabled control issued C_Map.OpenWorldMap after the same early entry delay because Offhand normally supplies the automatic open. A second open after the zone arrived controlled for timing.

| Configuration | Fresh open | Zone available | Zoom at 8 s | Reload open | Reload zoom |
| --- | ---: | ---: | ---: | ---: | ---: |
| QA9t Grid2 | 3.352 s | 4.884 s | 1.26956 | 1.718 s | 10.64013 |
| Offhand disabled, matched call | 2.774 s | 4.048 s | 1.26956 | 1.554 s | 10.64013 |
| QA9u | 3.897 s | 3.897 s | 10.64013 | 1.744 s | 10.64013 |
| QA9v | 3.972 s | 3.972 s | 10.64013 | 1.671 s | 10.64013 |

On cold login Forever initially gave C_Map.GetBestMapForUnit the continent 1415. OpenMap chose its wide view on first open and still showed 947 when sampled at 8 s. With Offhand disabled, closing and reopening at 19.193 s produced Silverpine 1421 at 10.64013. Reload already had the zone at login. QA9v deferred the automatic open until the zone event and both samples matched the player's world coordinates. The initial map surface still filled in as textures arrived.

Offhand now waits only for an automatic cold workspace restore when OpenMap requests player, inzone or zoom and zone data is coarse or missing. It gives up waiting after three seconds. It rechecks ownership, profile, open intent, combat and display state. Earlier opens and session changes cancel the pending work. No extra refocus is applied after a manual open. The other preferences, controller, instance and timeout paths were outside this live comparison.

## Modern, the repair prompt and loot

With Grid2 and the normal set, Blizzard selected Modern (preset 1). Closing the unmodified editor reproduced the warning. The loss-of-control selection was centered at the seam, x=2560. The saved character copies had an older UI scale, with a 4266.7 × 1200 coordinate space versus the current 3901 × 1097.1 on the same pixels. The stale guard refuses to rebuild such a copy. The screenshot supplied the stale message. We avoided accepting the old repair on the live character.

QA9v fits the untouched loss-of-control anchor at runtime. Its center measured x=3840. The warning did not recur after exit. A specific repair request can no longer rebuild an unrelated copy for this system. The geometry safety check and the separate setup notice for a character still using Modern remain in place. There was no automatic switch to a preferred copy.

The Items preview already appeared on Mainhand at x=3694 (left edge). On a real open, [Forever's LootFrame code](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/LootFrame.lua#L236-L255) can reapply the native system anchor. Modern stored TOPLEFT (16, −116) on UIParent. QA9v checks for that exact untouched anchor on LOOT_OPENED and keeps the fit through a HUD refresh. Cursor, combat, custom positions and other owners are guarded. The live character had cursor loot off. We verified the editor and exercised real-open logic in Lua tests only. No in-world loot interaction was performed.

## Editors

[Per-element bounds](qa9v-hud.csv) use physical pixels measured from the lower left. Mainhand covers x=2560–5120, y=0–1440. The classification allows 2 px of rounding. Counts include visible handles with positive effective alpha, excluding sampled live frames and invisible selectors. Boxes establish placement, not absence of overlap, drag behavior or control ownership. The suite runs loaded one suite at a time with its modules, retaining other normal addons except the competing bag, chat, map and tracker replacements. Formwise remained active.

| QA9v configuration | Suite editor | Blizzard Edit Mode |
| --- | --- | --- |
| Normal set, Modern | — | 40/40 in bounds |
| DaylightUI 3.4, temporary DPS/Tank Mainhand copy | 54/54 Unlock handles | 21/22. The chat selection extends about 24 px left and below the screen |
| DefaultUI++ 0.8.8, Modern | 54/54 Move Frames handles, one unlabeled | 8/9. Possess Bar preview at x=1811 on the workspace |
| EllesmereUI 10.2.7, Modern | 30/30 Unlock handles | 22/22 visible selectors |

- DaylightUI used a visible timer container without a rectangle and a hidden Talking Head parked at the top left. Both unsaved handles now center at x≈3840, before and after profile creation. Saved positions remain authoritative. The chat window itself fits. Blizzard pads the selection around its hidden native child. We left that border alone.
- Forever blocked a timer-triggered reload after DaylightUI added a profile. QA9v displayed a fresh reload confirmation with zero blocked actions. We took the manual reload route in the live test. The prompt's acceptance path passed in the Lua replay.
- DefaultUI++ inherited the DaylightUI copy on one earlier switch, giving 56 handles. We reselected Modern and repeated the measurement. Its player frame was on Mainhand, but Formwise 1.7.0 followed the hidden stock player on the workspace (x=1973). The Possess preview followed the hidden native action bar. Both also appeared on the workspace with Offhand disabled (x=2024 and x=1875 respectively, at the client's different UI scale). We left these independent anchors and custom settings alone.
- EllesmereUI parked a transparent buff viewer at (−10000, 10000). Its native selection stayed visible and clickable at x=0. The exact 10.2.7 module pair now uses the provider's inert-selection helper. Alpha measured zero on the same box. The opening logo and toolbar briefly appeared at the seam. The logo faded and the toolbar settled on Mainhand.

## Validation and cleanup

The installed-package comparison passed for six manifests, 290 runtime Lua files and 310 Lua suites. All 18 checker tests and 10 OpenMap provider replays passed. The compatibility checker still lists 40 provider review advisories and requests new backpack and workspace restart release runs against the changed ZIP. The previous receipts were left intact. This pass covers one monitor orientation and layout configuration. No release was published.

The temporary DaylightUI row synced back after local restoration. A cleanup guard stopped an attempt while the suite had reselected the test layout. With DaylightUI inactive and Modern selected we removed just the extra row after matching the full list. We verified the six original names and both cache files before restoring the backup. The temporary observer and its bindings were removed, 102 private diagnostic screenshots were archived outside the game, all 412 tracked settings and 22 enabled entries were restored, and 299 static installed files matched the QA9v ZIP. The remaining three files hold local Companion state.
