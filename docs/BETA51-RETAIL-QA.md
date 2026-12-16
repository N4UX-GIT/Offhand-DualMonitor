# Beta 51 on Retail | 16 December 2026

**Display switching passed after setup. The public ZIP failed single-screen
bag placement. A local correction passed the live retest.** The correction
is outside the [original Beta 51 archive](BETA51-QA.md).

## Tested configuration

Windows, enUS, Retail 12.1.7 build 71423, interface 120107, keyboard and mouse,
one level 58 monk in the Stormwind Embassy, out of combat. Existing Beta 24
settings, Blizzard combined backpack and separate reagent bag, OpenMap and
Chattynator. Used the running Companion 2.1.9-beta.7 and a separate temporary
QA addon to sample visible frame rectangles, Edit Mode and blocked actions.
The original installed test files and ZIP passed the compatibility comparison
against the Beta 51 checkout at b33fddd8. ZIP SHA-256
`e9cdc786d0014bb38c96e04ea8e5a06b99bc28fa4ee25555a4980f426b1b0c63`.

## Original package

1. Logged in at 2114 × 1353. The existing layout was 7 with four custom
   layouts. Used **Span WoW Now** for 1440 × 2560 portrait left and
   2560 × 1440 primary right. Reloaded to read the new geometry. The old HUD
   left the minimap outside the game area until **Create Mainhand HUD Layout**
   and a reload. The game then occupied the right display, with the map,
   character sheet, chat and bags on the left. Some saved panel positions
   overlapped. No manual rearrangement was attempted.
2. Opened Offhand settings through its slash handler. Retail used native
   layout 6 (Offhand) and the Default profile. The Forever layout library
   was inactive. **Restore Window** selected Modern (1) and closed the
   workspace panels. Dismissed the setup reminder and tested B, C and M.
3. Spanned again with the same geometry without reloading. Layout 6 returned
   with no increase in layout count. The two measurements below matched to
   0.1 UI units at 07:56:41 and 08:00:02. Toggled the map and reloaded.
   The reagent bag was visible after reload. Its bounds were not sampled
   on the original warm switch.

| Frame | Spanned left, bottom, width, height in UIParent units |
| --- | --- |
| WorldFrame | 1097.1, 4.6, 1950.5, 1097.1 |
| MainActionBar | 1791.4, 49.6, 562.0, 45.0 |
| Minimap | 2837.1, 795.7, 198.0, 198.0 |
| WorldMapFrame | 196.8, 542.4, 817.6, 538.4 |
| CharacterFrame | 99.8, 863.0, 540.0, 424.0 |
| ContainerFrameCombinedBags | 636.0, 544.0, 430.0, 557.0 |

## Bag reproduction and retest

With workspace positions for both bags, restore one window and press B.
Repeated on reopen and after reload. At 08:02:25 both bags were anchored
to UIParent bottom right at (-32, 140). The entire 178 × 346 reagent bag
covered slots on the 430 × 557 backpack. Disabling Offhand for this character
and reloading also disabled the dependent QA addon. B then opened the two
bags side by side. The shared fallback also exists in the Beta 50 source.

Changed only the Retail native bag fallback in `Core/CanvasPanelPlacement.lua`
in the live test installation. Re-enabled Offhand and reloaded. At 08:08:35
the backpack opened at (1434.9, 85) and the reagent bag at (1245.9, 85).
Spanning with the bags open restored the table above and the reagent bag at
(12.2, 1560.5) at 08:09:06. Restoring selected Modern, closed the panels and
returned the centered bar and minimap. B at 08:10:09 reproduced the corrected
single-window coordinates without a reload. The reagent bag's bottom right
was 11 units left of the backpack's bottom left.

## Checks and limits

* The regression in `tests/party-editmode-and-void-rescue.lua` failed before
  the change and passed afterward. The patched installed comparison passed
  all 281 Lua suites. All 18 checker tests and the Retail transient audit passed.
  A fresh Forever workspace restart run is required for the edited file
  before release. The original Forever receipts remain unchanged.
* BugGrabber and FrameXML showed missing ElvUI and the dependent MerathilisUI
  warning, also present with Offhand disabled. No new Offhand Lua error or
  observed blocked/forbidden action. No taint log was available.
* Closed Retail, removed the QA helper and restored the previous addon,
  Offhand SavedVariables and character addon selection. WoW saved its native
  Edit Mode data with Modern selected. No native cache rollback was attempted.
* No coverage here for fresh installs, manual Edit Mode edits, other characters,
  ElvUI, combat, controllers, merchants or the separate readable-item report.
