# The Forever top 100 addons and Offhand

This is a survey of the 100 most popular addons with a WoW: Forever file on
CurseForge (its Forever-filtered listing sorted by popularity, read on
2026-11-30), what Offhand does for each, and what the survey shows is missing
from the core and the shared bridge helper.

Everything here comes from reading addon source and from automated tests on a
mock client. None of the new bridges has been run in a live Forever client.
The listing was read through a page summary, so the order of neighbouring ranks
may be slightly off; the set of addons is what matters here.

## 1. Status of each addon

Status words:

- **Existing**: a bridge shipped in Beta 45 or earlier. These were not re-audited.
- **New**: a bridge added by this work (`Bridges/<Name>/`, with a README that
  lists what it moves and what it leaves alone).
- **Library**: its windows come from a shared library covered by `Bridges/Ace3`
  or `Bridges/LibWindow`.
- **None needed**: the source was read and nothing lands on the seam or the far
  display (no top-level frames, or everything is parented to the map, the
  minimap, a Blizzard window or the cursor).
- **Data**: a data, sound or module pack with no frames, covered by its parent.
- **No source**: no trustworthy public source was found, so it was not analysed.
- **Unreachable**: it does have the problem, but its frames cannot be reached
  safely from outside.

| # | Addon | Status | Bridge or note |
| --- | --- | --- | --- |
| 1 | Questie | Existing | `Questie` |
| 2 | Auctionator | New | `Auctionator` (see the note in section 4) |
| 3 | QuestieDB | Data | part of Questie |
| 4 | DungeonJournal | Existing + New | `ForeverDungeonJournal`, now with `Anchors.lua` (20 windows) |
| 5 | Details! Damage Meter | Existing | `Details` (a popup rule only) |
| 6 | Deadly Boss Mods | New | `DBM` |
| 7 | RareScanner | Existing | `RareScanner` |
| 8 | Leatrix Plus | Existing | `Leatrix` |
| 9 | Bagnon | Existing | `Bagnon` |
| 10 | BagBrother | Data | part of Bagnon |
| 11 | Leatrix Maps | Existing | `Leatrix` |
| 12 | AtlasLoot Classic Forever | New | `AtlasLoot` |
| 13 | What's Training? | New | `WhatsTraining` |
| 14 | OpenMap | Existing | `OpenMap` |
| 15 | Baganator | Existing | `Baganator` |
| 16 | TomTom | No source | only a 2015 snapshot is public; the arrow was `CENTER 0,0` then |
| 17 | Syndicator | No source | described as a data addon for Baganator |
| 18 | DBM - Dungeons, Delves, Challenges & Events | Data | no frames; `DBM` |
| 19 | Plater Nameplates | New | `Plater`; its options are a DetailsFramework panel |
| 20 | RestedXP Guide | Existing | `RestedXP` |
| 21 | EllesmereUI | Existing | `EllesmereUI` |
| 22 | Pawn | New | `Pawn` |
| 23 | Spoken | New | `Spoken` |
| 24 | Layer-Swap | No source | |
| 25 | BigWigs | New | `BigWigs` |
| 26 | GearQuest Forever | New | `GearQuest` |
| 27 | Forever Loot Sparkles | None needed | |
| 28 | AtlasLootClassic Continued | New | `AtlasLoot` (same bridge as 12) |
| 29 | LittleWigs | Data | no frames; `BigWigs` |
| 30 | Attune | New | `Attune`; its main window is an AceGUI frame (`Ace3`) |
| 31 | GTFO | None needed | sound, vibration and chat alerts only |
| 32 | MinimapButtonButton | New | `MinimapButtonButton` |
| 33 | HandyNotes | New | `HandyNotes` |
| 34 | Platynator | Existing | `Platynator` |
| 35 | Simulationcraft | New | `Simulationcraft` |
| 36 | Scrap | None needed | its tutorial uses the CustomTutorials library (section 3) |
| 37 | Bartender4 | Existing | `Bartender4` |
| 38 | OneForAll - Forever | Existing | `OneForAll` |
| 39 | ALL THE THINGS | New | `AllTheThings` |
| 40 | GatherMate2 | None needed | pins are map canvas and minimap pins |
| 41 | Dialogue UI | Existing | `DialogueUI` |
| 42-45 | Spoken Audio: Quests (3) and Gossip | Data | `Spoken` |
| 46 | BugSack | Existing | `BugSack` |
| 47 | TradeSkillMaster | No source | closed source |
| 48 | DBM - Forever and Vanilla | Data | no frames; `DBM` |
| 49 | MoveAny | Existing | `MoveAny` |
| 50 | BugGrabber | None needed | no visible frame |
| 51 | Better Fishing | None needed | one hidden secure button |
| 52 | GatherMate2 Data Wowhead classic | Data | not read; GatherMate2 loads it as storage |
| 53 | Spoken Audio: Places | Data | `Spoken` |
| 54 | HealBot Continued | New | `HealBot` (options window only; see section 3) |
| 55 | SkillUp Forever | New | `SkillUpForever` |
| 56 | Threat Plates | New | `ThreatPlates` |
| 57 | BetterBlizzFrames | New | `BetterBlizzFrames` |
| 58 | Spoken Audio: Readables | Data | `Spoken` |
| 59 | Plumber | New | `Plumber` (the loot window) |
| 60 | LFG Forever | New | `LFGForever` |
| 61 | Decursive | New | `Decursive` |
| 62 | Enhance QoL | New | `EnhanceQoL` (partly audited) |
| 63 | Glowing Bars | New | `GlowingBars` |
| 64 | ForeverAuras | New | `ForeverAuras` |
| 65 | Shortest Path Forever | New | `ShortestPathForever` |
| 66 | ForeverCore | New | `ForeverCore` (partly audited) |
| 67 | Prat 3.0 | New | `Prat` |
| 68 | BlizzMove | Existing | `BlizzMove` |
| 69 | MaxDps Rotation Helper | New | `MaxDps` |
| 70 | Speedy AutoLoot | New | `SpeedyAutoLoot` |
| 71 | Forever Fishing | No source | |
| 72 | Nova Instance Tracker | New | `NovaInstanceTracker` |
| 73 | GatherLite | New | `GatherLite` |
| 74 | ThreatClassic2 | New | `ThreatClassic2` |
| 75 | Northern Sky Raid Tools | New | `NorthernSkyRaidTools` (dialogs and one display) |
| 76 | MapUtils | Existing | `MapUtils` |
| 77 | Mastercraft Forever | No source | |
| 78 | SilverDragon | New | `SilverDragon` |
| 79 | Forever Leveling BiS | New | `ForeverLevelingBiS` |
| 80 | Spoken: English | Data | `Spoken` |
| 81 | Titan Panel | Existing | `Titan` |
| 82 | WIM | New | `WIM` (history, filters and the expose border; see section 3) |
| 83 | Atlas | New | `Atlas` |
| 84 | RCLootCouncil | Library | every window is LibWindow, AceGUI or LibDialog |
| 85 | BetterBlizzPlates | New | `BetterBlizzPlates` |
| 86 | Polestar Guides | New | `Polestar` |
| 87 | SexyMap | Existing | `SexyMap` |
| 88 | Forever Quest Tint | None needed | |
| 89 | Lueur | No source | |
| 90 | Gargul | New | `Gargul` |
| 91 | Method Raid Tools | New | `MRT` |
| 92 | Chattynator | Existing | `Chattynator` |
| 93 | Talents Forever | No source | |
| 94 | MiniAuras | New | `MiniAuras` |
| 95 | VuhDo | New | `VuhDo` (not the heal panels; see section 3) |
| 96 | DBM - PvP Mods | Data | no frames; `DBM` |
| 97 | Cooldown Manager Centered | New | `CooldownManagerCentered` |
| 98 | FojjiCore | New | `FojjiCore` (partly audited) |
| 99 | BtWQuests | New | `BtWQuests` |
| 100 | Node Sight | Unreachable | six kinds of frame on the seam, all unnamed file locals |

Totals: 22 already had a bridge, 47 have a new one (46 bridge folders, one of
which serves two addons), 1 is covered by the library bridges only, 7 need
none, 14 are data or module packs, 8 have no public source and 1 cannot be
reached.

Three large suites were audited only in part because of their size: Enhance
QoL, ForeverCore and FojjiCore. Their bridges hold the windows that were
confirmed from source; each README lists the folders that were not read.

## 2. What the bridges do, in general

Almost every addon has at least one named window with a single anchor at the
centre, top or a right edge of `UIParent`. The shared fitter of
`Bridges/Shared/DefaultAnchors.lua` moves it to the same spot of the game
rectangle while it is still at the addon's own default, and leaves it alone
once the player has dragged it. About two thirds of the new bridges are only a
table of such spots. The others add one small piece of addon-specific logic,
which section 3 groups by kind.

## 3. What is missing from the core and the shared helper

Each item names what addons do, how often it came up, what was done per addon
in this work, and what one shared answer would look like. They are ordered by
how many addons they would help.

Status after the follow-up work on this branch:

| Item | State |
| --- | --- |
| 3.1 Tooltip and menu sides | Done, and smaller than first written: core already kept `GameTooltip` on the owner's monitor. Added in core: tooltips an addon creates after login are observed on their first `SetOwner`, and ordinary dropdown and context menus are pulled back when they spill out of the game rectangle while the pointer is on it (`spillOnly`). LibQTip tooltips and LibUIDropDownMenu lists get the same through two library bridges. Not covered: submenus, anything in combat, RareScanner's renamed LibQTip copy. |
| 3.2 Library windows | Ace3 and LibWindow done. DetailsFramework, LibDialog, CustomTutorials and StdUi open. |
| 3.3 Saved positions | Done in the shared helper: spot option `saved` and `fitter:KeepSaved`. Used by DBM, Attune, ALL THE THINGS, Simulationcraft and AtlasLoot. SilverDragon and LibWindow keep their own LibWindow repair. |
| 3.4 Full-screen frames | Done: `Shared.NewRectFitter`. Used by ForeverAuras, DBM, ThreatClassic2 and WIM. Textures on `UIParent` itself (BigWigs) and WIM's container stay open. |
| 3.5 Computed defaults, re-anchored frames | Done: spot options `default`, `delta` and `refit`. Used by ForeverAuras, GearQuest, Forever Leveling BiS and Glowing Bars. Plumber, Shortest Path Forever and Nova Instance Tracker shift a changing offset, which is a different rule, and stay hand-written. |
| 3.6 Unnamed frames | Open (core service not built; it costs every player load time). |
| 3.7 Absolute saved positions | Open on purpose. |
| 3.8 Addons moving Blizzard windows | Partly done. Core does not position the loot window, so Speedy AutoLoot's fixed spot is a spot in its bridge. Plumber's transmog window is placed from secure code and is left alone. BetterBlizzFrames' game menu needs a look in the live client. |
| 3.9 Snapping and guides | Open, cosmetic. |
| 3.10 Smaller points | Done: `Count()` has no side effect, `fitter:Watch` and `fitter:Add`, `bridge.addons` with `Bridges:ListForAddon` for Find Addon Windows, `Shared.HookOnce`. |

### 3.1 Tooltip, menu and side-panel sides chosen from the whole screen

Seen in: Attune, ALL THE THINGS, BtWQuests, Polestar, AtlasLoot, What's
Training?, DungeonJournal, GearQuest, Forever Leveling BiS, WIM, Method Raid
Tools, Northern Sky Raid Tools, GatherLite, SilverDragon, Plumber, ForeverAuras
and LibQTip and LibDBIcon generally.

These addons decide "left or right of the cursor" or "is there room on this
side" with `GetScreenWidth() / 2`, `UIParent:GetCenter()`, `UIParent:GetRight()`
or thirds of the width. Under a span the answer is wrong for half of the game
display, and a tooltip near the game display's inner edge opens onto the next
display. The logic sits in local functions, so a bridge can only correct it
where a post-hook point happens to exist (done for Attune, as the Questie
bridge already did).

A core answer: after a tooltip or menu is shown, check its rectangle against
the game rectangle and flip its anchor side when it crosses the inner edge.
Core already fits tooltips (`PopupBounds`); the missing part is doing this for
tooltips an addon anchored itself and for addon menus.

### 3.2 Windows from shared libraries

Seen in: AceGUI and AceConfigDialog (Atlas, both AtlasLoots, Prat, HandyNotes,
Attune, Threat Plates, RCLootCouncil, Gargul, SilverDragon, BigWigs),
LibWindow-1.1 (RCLootCouncil, SilverDragon), DetailsFramework panels (Plater,
Northern Sky Raid Tools, Details), LibDialog-1.0 (RCLootCouncil, RareScanner),
LibQTip (SilverDragon, Decursive), CustomTutorials-2.1 (Scrap, Bagnon), StdUi
(MaxDps), WilduSettingsLib (Cooldown Manager Centered).

Done here: `Bridges/Ace3` and `Bridges/LibWindow`. Still open: DetailsFramework
simple panels, LibDialog (its dialogs open at `TOP 0,-135`, like StaticPopups),
CustomTutorials (frames named `CustomTutorials<n>` at `CENTER`), StdUi dialogs.
One bridge per library would cover every addon that embeds it, including ones
outside this list.

### 3.3 Addons that save the fitted spot as the player's own

Seen in: DBM (timer bars), Simulationcraft, AtlasLoot, Attune, ALL THE THINGS,
SilverDragon and every LibWindow user, VuhDo panels, WIM.

Many addons save `GetPoint()` or `GetLeft()/GetTop()` on every mouse-up, hide
or logout, not only after a drag. Once a bridge has moved a window, that save
records the moved spot. It then no longer equals the default, so the bridge
stops following a layout change, and when the window is no longer spanned the
saved spot can be off screen.

Done per addon where a save function could be post-hooked (DBM, Attune, ALL
THE THINGS, SilverDragon, and LibWindow as a library). Not done for
Simulationcraft and AtlasLoot. A shared helper would take the fitter, a way to
read and write the addon's saved point, and do the write-back whenever the
fitter still holds the frame; `Bridges/MobInfo2` and the bridges above are five
variations of the same idea.

### 3.4 Full-screen frames

Seen in: ForeverAuras (the parent of every aura), WIM (expose border and the
window container), DBM and ThreatClassic2 (flash), BigWigs (flash drawn on
`UIParent` itself), SilverDragon (flash), Northern Sky Raid Tools (the HUD
parent), Gargul (ledger), click catchers in GearQuest, Spoken, Plumber,
FojjiCore and ForeverCore.

A frame with `SetAllPoints(UIParent)` covers every display. Four bridges fit
such a frame to the game rectangle with the same forty lines (own-anchors
check, write only on change, wait for combat on protected frames, restore when
not spanned). That should be one shared function, for example
`Shared.NewRectFitter(frames)`. Two cases need more than that: a texture
created directly on `UIParent` (BigWigs) has no frame to fit, and a container
that an addon resizes to `UIParent` on every frame (WIM) undoes the fit.

For ForeverAuras the fit moves every screen-anchored aura onto the game
display, which is the point, but a player who already compensated by hand will
see those auras shift. A setting to turn that one behaviour off would need
bridge settings in the options window.

### 3.5 Defaults computed at run time, and frames re-anchored on every update

Seen in: ForeverAuras options (`GetScreenWidth() / 2`), GearQuest toast
(`UIParent:GetHeight() * 0.20`), Forever Leveling BiS (offsets divided by a
scale setting), VuhDo tooltip (Blizzard's default tooltip corner), Plumber loot
window, Shortest Path Forever arrow and compass, Glowing Bars messages, Nova
Instance Tracker reminder, MaxDps spell frame.

The fitter matches a fixed default. Each of these bridges recomputes the spot
with the addon's own formula or post-hooks `SetPoint` on one frame. Two fitter
options would replace that code: a spot whose offsets come from a function,
and a spot that watches `SetPoint` on its frame and refits at once.

### 3.6 Frames with no name

Seen in: Node Sight (everything), BigWigs (all six anchors), Threat Plates,
MiniAuras displays, Plumber settings, Method Raid Tools popups, DBM text timers,
Forever Leveling BiS prompts.

Three bridges search `UIParent`'s children once, by shape. That is fragile and
cannot run often. Two better answers: ask the authors to name their frames (a
short note to Node Sight's author would make a six-spot bridge possible), and a
core service that records the unnamed children of `UIParent` created while one
addon loads, so a bridge can ask "frames that addon X created" instead of
walking everything.

### 3.7 Positions stored as absolute screen coordinates or percentages

Seen in: HealBot heal frames (percent of the screen), VuhDo panels, WIM message
windows, Prat's free edit box, Decursive's first-run spots, Method Raid Tools
and Northern Sky Raid Tools HUD elements.

These are correct only when the game display is the leftmost one. A bridge
cannot translate them without rewriting the addon's saved data, and doing so
breaks the unspanned case. Left alone throughout, except Decursive's first-run
values, which are recognisable and repaired. This needs either the addon to ask
Offhand for the game rectangle (`Offhand.API.GetGameRect()` already exists and
is public; it is not advertised to addon authors) or a core translation layer
at save and restore time.

### 3.8 Addons that move Blizzard's own windows

Seen in: Speedy AutoLoot (re-anchors `LootFrame` to `TOPLEFT 20,-125` of
`UIParent` on every loot), BetterBlizzFrames (re-anchors `GameMenuFrame`),
Plumber (opens `TransmogFrame` at `CENTER -480,0` from secure code).

Core owns these windows, so the bridges leave them alone. Core should check
them after the addon has acted (after `LOOT_OPENED` for the loot window).

### 3.9 Snapping and guides

Seen in: Spoken, ForeverCore, FojjiCore, Enhance QoL, ForeverAuras mover.

Drag-snapping to the centre and edges of the whole screen, and guide lines
across it. Cosmetic; nothing done.

### 3.10 Smaller points for the shared helper and the scanner

- `fitter:Count()` forgets a held frame as a side effect of a diagnostics call
  while the frame is temporarily placed elsewhere.
- A bridge that adds spots at run time has to call a full `Refresh` to get the
  show hook installed; a `fitter:Watch(label)` would be cleaner.
- Find Addon Windows looks a bridge up by the addon's folder name, so a bridge
  whose id differs from the folder (`DBM`, `Prat`, `ThreatPlates`, `GearQuest`,
  `AtlasLoot`, `ForeverDungeonJournalAnchors`) does not list its windows as
  covered. `Shared.Register` could record the folder for the scanner.
- Two bridges hooking the same library function must not both re-hook whenever
  the field changes, or they re-hook each other forever. `Bridges/LibWindow`
  re-hooks only when the library's version changed. A shared "hook once"
  helper would make that rule hard to get wrong.

## 4. Sources and cautions

- Sources were the installed Forever copy where there was one (Pawn), the
  author's public repository, or the released Forever or Classic package.
  Each README names the version or commit that was read. Addons change, and a
  renamed frame or a changed default makes a spot silently stop matching; it
  cannot make a bridge move the wrong thing, because a frame is only moved
  while it sits exactly on the recorded default.
- Auctionator's package carries a notice asking AI agents not to use it as a
  reference. Its bridge contains no Auctionator code, only four frame names
  and their default anchor offsets, and it is a separate commit so it can be
  dropped on its own.
- Four bridges write into another addon's saved data, only to put that addon's
  own default back while the bridge holds the window: `DBM`, `Attune`,
  `AllTheThings` and `SilverDragon` (and `LibWindow` for its users).
  `Decursive` rewrites that addon's two first-run positions.
- For AtlasLoot (both), Attune and BtWQuests there is no public repository, so
  the released Forever packages were read instead.

## 5. Addons reported by users

Read on 2026-12-01 from the project's Discord: every thread of the bug-report
forum (63 reports, 2026-10-05 to 2026-11-29) and of the addon compatibility
forum (11 threads). This is a different measure from the ranking above: it
shows which addons people actually run beside Offhand and complain about. The
addon poll there had a single response, so it gives no ranking of its own.

### 5.1 Reports against addons that have a bridge

| Addon | Reported | What the code does now |
|---|---|---|
| EllesmereUI | "Center on Screen" in Unlock Mode centres on the whole span | Fixed on this branch: the action lands on Mainhand's centre |
| EllesmereUI | A DataBar re-centres on Mainhand when another window opens | Fixed on this branch: DataBars bars are treated as the addon's own HUD |
| EllesmereUI | Target frame empty on one character; minimap keeps moving | Maintainer reports fixed (Beta 45 and earlier); not confirmed by the reporters |
| Dialogue UI | Window and tooltips reach the upper monitor on stacked displays | Window handled since Beta 46; tooltip, clipboard, quest-complete flyout, group alert and book vignette fixed on this branch |
| Waypoint UI | Quest info crosses stacked displays | The quest card stays readable at the Mainhand edge. The marker tracks its target, and the off-screen arrow and default navigation overlay stay on Mainhand. |
| DaylightUI | Vendor window and mailbox invisible while spanned | Handled since Beta 40 for every window DaylightUI replaces; tests and the full window list added on this branch |
| Questie | Tracker leaves the Offhand monitor or closes with the game menu | Tracker is marked as Questie's own; maintainer reports fixed in Beta 45 |
| Questie, ItemRack | Options window and slot flyouts sized from the whole span | Handled by `Bridges/Questie/Options.lua` and `Bridges/ItemRack` |
| RestedXP | Guide window missing or jumping; Escape closes it | Handled by the frame rules in `Bridges/RestedXP` |
| Leveldon, DonMap | Window and arrow close on Escape and reset at vendors | Handled by `Bridges/DonCore` since Beta 36 |
| MoveAny, OpenMap | Map keys dead, map closes, map does not follow the zone | Maintainer reports fixed; Offhand yields map ownership |
| Titan Panel, ProcDoc, ForeverXPBar, ForeverPlus, WIM, SexyMap, TipTac, MapUtils, Baganator, BetterBags | Various, all tagged fixed or resolved by the reporter | Bridges exist; nothing open |

### 5.2 Addons with no bridge

| Addon | Seen | Verdict |
|---|---|---|
| Masque (with Clique) | A screen-wide glitch that goes away with Masque disabled | Source read: Masque creates no windows and does no screen arithmetic, so there is nothing for a bridge to move. Cause unknown. |
| Better Forever Chat | Floating text, chat buttons changing sides | No source available. The reporter reproduced it on the Blizzard chat frame, so it is probably a core matter. |
| DeModal | Listed by the maintainer as a known conflict | Not read. Core already refers to it by name. |
| FishFry, Druid HUD, Levelator, XP Percent Reforged, DonData | In the one poll response | Not read; nothing reported against them. |
| InFlight, ShamanPower, AutoGear, GSE, Naowh Forever | In diagnostics of unrelated reports | Not read; nothing reported against them. |

Layer-Swap, TomTom, TradeSkillMaster and GatherMate2 also appear in these
threads; their status is in the table of section 1.

### 5.3 Open reports that are core matters

Inspecting another player's talents shows the player's own when the talent
window is on Offhand; a HUD laid out wrongly until a reload; windows shifting
left in combat; a viewport offset after a Companion update at 150% Windows
scaling; high GPU use after setup. None names an addon.
