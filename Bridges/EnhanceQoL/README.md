# Built-in EnhanceQoL Bridge

Built-in Offhand bridge (`Bridges/EnhanceQoL/Bridge.lua`) that keeps Enhance QoL's
trackers, alerts and anchors on the game monitor instead of the seam or the far
monitor of the spanned UIParent. It is inert (no frame, hook, timer or global)
unless Enhance QoL is loaded on the Forever client.

## What it does

- **Aura anchors:** `EnhanceQoLCustomBuffFrameAnchor` / `...DebuffFrameAnchor` (`TOPRIGHT -260,-120` / `-260,-220`).
- **Trackers and alerts** (`CENTER`): `EQOL_ActionTrackerFrame` (`0,-200`), `EQOL_CombatText` (`0,120`),
  `EQOLGroupToolsHealerMana` (`-100,50`), `EQOLGroupToolsDeathAlert` (`0,200`), `EQOLGroupToolsNoTarget` (`0,25`),
  `EnhanceQoL_MouseCrosshairFrame` (`0,0`), `EnhanceQoLDurabilityWarningFrame` (`0,180`),
  `EQOLlowAmmoReminder` (`0,160`), `EQOLunspentTalentReminder` (`0,220`),
  `EQOL_ClassBuffReminderOutOfCombatFrame` (`0,140`, EnhanceQoLClassBuffReminder, shown when the
  reminder is split by combat).
- **Totem frame mover:** `EnhanceQoL.EditMode.frames.totemFrameMover.frame` (`CENTER 0,-160`), the
  unnamed anchor the totem bar is pinned to while the mover option is on.
- **Toast anchors:** `EnhanceQoL_LootToastAnchor` (`BOTTOM 0,240`), `EnhanceQoL_GroupLootAnchor`
  (`BOTTOM 0,300`), `EnhanceQoL_MajorFactionsRenownToastAnchor` (`TOP 0,-250`).
- **Feature folders:** `EQOLLootMethodWarning` (`CENTER 0,160`, EnhanceQoLDungeonRaid),
  `EQOLFlightTimerFrame` (`TOP 0,-180`, EnhanceQoLFlightTimer), `EQOLObjectiveTrackerPanel`
  (`TOPRIGHT -340,-240`, EnhanceQoLObjectiveTracker; a panel seeded from Blizzard's tracker position
  keeps that position) and its task banner `EnhanceQoL.ObjectiveTracker.taskBanner` (`TOP 0,-170`).
- **Windows:** `ReloadUIPopup` (`TOP 0,-200`), `EnhanceQoL.EditModeAnchors.ui.window` (`CENTER 300,0`).
- **Custom chat frame** (EnhanceQoLChatSocial): `EQOLChatSettings` (`CENTER`, fitted from a post-hook of
  `CreateChatSettings` before `OpenChatSettings` makes its anchor absolute), the copy window
  `EnhanceQoL.ChatFramePrototype.copyWindow` (`CENTER`), and each detached tab window
  (`BOTTOMLEFT` on UIParent `CENTER 24,24` until the tab has a saved place), added from a post-hook of
  `OpenDetachedTab`.
- Each moves to the same spot of the game rectangle while at that default, also
  right after `EditMode:ApplyLayout` puts it back.
- **AFK screen:** `EQOLAFKScreen` fills UIParent (`Core/AFKScreen.lua`) and lays itself out from its own
  size; while spanned it is anchored to the game rectangle instead, and gets UIParent back when not.

## What it leaves alone

- Frames dragged in Edit Mode or attached to another frame. Unit frames (their
  Edit Mode defaults are their saved settings), the other feature folders (not
  audited, apart from the frames above), and Edit Mode's point picking by thirds
  of UIParent.
- The Mover's keyring and battleground carriers Edit Mode proxies
  (`EnhanceQoLMover/Init.lua`): the Blizzard frames are placed from the stored
  layout, not from the proxies; needs a live client.
- The tooltip fixed-anchor preview (`EnhanceQoLTooltip/FixedAnchor.lua`): the
  tooltip is placed from saved values, not from the preview frame; needs a live
  client.

## Diagnostics

`/offhand diag` shows `EnhanceQoLAnchors=<moved>/<total> EnhanceQoLEditMode=<hooked|->
EnhanceQoLAFKScreen=<game|screen|other|-> EnhanceQoLFills=<fits>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Enhance QoL 13.34.2 (Forever flavour, release archive, `EnhanceQoL_Camelot.toc` and the
  feature folders' `_Camelot.toc`).
- Automated tests pass (tests/bridge-enhanceqol.lua). Live Forever QA is pending.
