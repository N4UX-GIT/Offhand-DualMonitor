# Built-in DBM Bridge

Built-in Offhand bridge (`Bridges/DBM/Bridge.lua`) that keeps Deadly Boss Mods' warnings, timer bars,
helper windows and screen flash on Offhand's game monitor. With Offhand, UIParent spans every monitor, so
DBM's default spots (UIParent's centre and top) are on the seam between monitors, and its timer bars
(UIParent's top-right) are on the far monitor. The bridge is inert (no frame, hook, timer or global) unless
`DBM-Core` is loaded on the Forever client. It also covers DBM's module packs (Dungeons, Delves, Challenges,
& Events; Forever and Vanilla; PvP Mods), which create no top-level frames of their own.

## What it does

- **Warnings:** `DBMWarning` (`CENTER 0,260`) and `DBMSpecialWarning` (`CENTER 0,75`), with their move mode anchors.
- **Timer bars:** DBT's two unnamed bar anchors, found through the live bars: small bars `TOPRIGHT -223,-260`, huge bars `CENTER 0,-120`. After `DBT:Rearrange` (profile change) they are refitted at once.
- **Saved bar spot:** DBT saves both anchors on every mouse-up on a bar, not only after a drag. While an anchor still sits where the bridge put it and the profile holds that moved spot, the saved spot is set back to DBT's default, both from a post-hook of `DBT:SavePosition` and on every refresh.
- **Frames:** `DBMInfoFrame` (`CENTER 75,-75`), `DBMRangeCheck` (`CENTER 50,-50`), `DBMRangeCheckRadar` (`CENTER 100,-100`), `DBMArrow` (`TOP 0,-150`).
- **Windows:** `DBMHyperLinks` (`TOP 0,-200`), `DBMUpdateReminder` and `DBMNotesEditor` (`TOP 0,-230`), `DBMRaidChecksFrame` (`CENTER 0,170`), `DBMBattleRezTimerFrame` (`CENTER 0,100`), `DBM_GUI_OptionsFrame` (`CENTER`), the mod options dialog `DBM_GUI_ModOptions` (`CENTER`, `DBM-GUI/modules/PanelPrototype.lua`).
- **Flash:** `DBMFlash` fills UIParent; it is fitted to the game rectangle while it still fills UIParent as DBM made it.
- When Offhand is not spanned, moved frames go back to DBM's defaults.

## What it leaves alone

- Frames the player dragged, frames anchored to another frame, nameplate icons and the LibDBIcon minimap button.
- The opt-in text timers and the "missing mods" zone popup (unnamed locals of `DBM-TextTimers.lua` and `AnnoyingPopup.lua`), the options import/export popup (`DBM-GUI.lua`), the debug log window drawn by LibExfiltrator (`/dbm debuglog`), and boss-module frames such as the Thaddius arrows of DBM - Forever and Vanilla.

## Diagnostics

`/offhand diag` shows `DBMAnchors=<moved>/<total> DBMBarAnchors=<0-2> DBMBarSaves=<n> DBMFlash=<game|->`: the
bridged frames currently moved, how many bar anchors are known, how many bar saves were kept at DBT's
default, and whether the flash is fitted.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Deadly Boss Mods 12.1.31, commit 7aadd679 (DBM-Core, DBM-StatusBarTimers, DBM-GUI; their tocs list interface 16001), github.com/DeadlyBossMods/DeadlyBossMods.
- Automated tests pass (tests/bridge-dbm.lua). Live Forever QA is pending.
