# Built-in Dungeons Forever Bridge

Built-in Offhand bridge (`Bridges/DungeonsForever/Bridge.lua`) for **Dungeons Forever**. Its
handbook, settings, map and tool windows open on UIParent's centre or top, which with Offhand is
the seam between monitors, and its zone orb and mini map default to the left edge and top-left
corner of the whole screen. The bridge moves them to the game monitor. It is inert (no frame,
hook or timer) unless Dungeons Forever (folder `DungeonsForever`) is loaded on the Forever client.
Windows of the load-on-demand modules `DungeonsForeverClass`, `DungeonsForeverExplore`,
`DungeonsForeverProf` and `DungeonsForeverSpell` are looked up by name on every refresh, so they
are picked up whenever those modules load.

## What it does

- `DungeonsForever_MainFrame`, `DungeonsForeverSettingsFrame`, `DungeonsForeverMapWindow`,
  `DFBagCleanupPanel`, `DFZoneHintListPanel`, `DFInstLogPanel`, `DFBossLootPanel` (its fallback
  spot) and the class copy box `DF_NS.ClassCombatUI.copy` (`CENTER 0,0`); `DFBagCleanupConfirm`,
  the gamepad warning card (first child of `DungeonsForeverGamepadWarn`) and
  `DungeonsForeverSpellRankFrame` (`CENTER 0,40`); `DungeonsForeverFeeForm` and
  `DungeonsForeverBudgetForm` (`CENTER 0,60`); `DFProfFollowHUD` (`CENTER 340,60`);
  `DFExploreRouteTracker` (`TOP 0,-140`); `DungeonsForeverSpellRankCard` (`TOP 0,-180`);
  `DungeonsForeverMapMiniShell` (`TOPLEFT 20,-20`); `DFZoneOrb` (`LEFT 12,0`);
  `DungeonsForeverScrollAbbrFrame` (`CENTER 0,40`).
- The detached boss tracker window (`CENTER 280,0`, placed once per session unless a dragged
  spot is saved). It has no global name; the bridge post-hooks `DF_NS.ZoneOrb.SetBossWin` and,
  once the addon reports the window on, takes it from `DF_NS.ZoneOrb.EnsureBossWin()`.
- The handbook, settings window, blacklist and abbreviation window are built inside their
  public openers (`DF_NS.Open`, `DF_NS.SettingsWindow.Open`, `DF_NS.ZoneHintList.Open`,
  `DF_NS.ScrollAbbrUI.Open`); the bridge post-hooks those and fits the new window at once. The
  settings button opens the abbreviation window through a file-local function, so from there its
  first show is fitted by the next refresh.
- Each moves to the same spot of the game rectangle while still at the addon's default (or where
  the bridge last put it), and goes back to the default when Offhand is not spanned.
- The mini map, bag cleanup, blacklist, boss loot panel and spell rank card are anchored again by
  the addon each time they open or refresh; the bridge fits them again at once.
- Right-clicking to close the mini map or left-clicking to restore the main map keeps its default
  placement available on the next display layout. Dragging the mini map still saves the chosen position.
- The zone orb is a secure button: the bridge adds no hook to it and moves it only out of combat
  (on the next refresh after combat ends).

## What it leaves alone

- A dragged window, including positions the addon restores from its saved variables (all saved on
  a drag stop, the mini map on a click, the boss tracker in `bossWinPos`).
- The gamepad warning's dim layer `DungeonsForeverGamepadWarn` and the invisible click catchers
  that fill UIParent: covering every monitor is what they are for.
- Everything that hangs off the orb, its panel, the handbook, the world map, the spell book or a
  button; the chip calibration tool (held in a local); the minimap and world map buttons.
- The `DF_RELOAD_REQUIRED` and `DF_RESET_ALL_CONFIRM` StaticPopups, which the addon re-centres on
  UIParent after `StaticPopup_Show`: they are Blizzard frames, and no hook is added to them.
- Side choices made against the whole spanned width (boss loot panel, orb options, food menu,
  quick dungeon popup, spell compare tooltip). Near the game monitor's right edge they open onto
  the next monitor.

## Diagnostics

`/offhand diag` shows `DungeonsForeverAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source, not run in a live client: github.com/ayuanbro/DungeonsForever commit 66f56b5
  (DungeonsForever 2.3.13, DungeonsForeverSearch 2.2.0, DungeonsForeverClass 2.0.3,
  DungeonsForeverExplore 2.0.3, DungeonsForeverProf 2.0.4, DungeonsForeverSpell 2.3.12).
  DungeonsForeverSearch loads with the core and has no window of its own on UIParent.
- If the boss tracker is turned on before the bridge's first refresh installs its hook, it stays
  at `CENTER 280,0` until it is turned off and on again (not expected: the addon loads first).
- Automated tests pass (tests/bridge-dungeonsforever.lua). Live Forever QA is pending.
- Mini map save and restore checked against the installed Dungeons Forever 2.2.42
  `Core/MapWindow.lua` and `Core/MapUI.lua`.
