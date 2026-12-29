# Built-in Attune Bridge

Built-in Offhand bridge (`Bridges/Attune/Bridge.lua`) for **Attune**. Attune puts its
next-steps window in UIParent's top right corner and its sync progress box at UIParent's
bottom centre, which with Offhand are the far monitor and the seam between monitors. The
bridge moves them to the same spots of the game monitor. It is inert (no frame, hook or
timer) unless Attune is loaded on the Forever client.

## What it does

- **Next-steps window:** `Attune_NextFrame` (`TOPRIGHT -40,-220`) moves to the game
  rectangle's top right corner while it still sits at Attune's default. Attune saves its
  anchor at logout, after a drag and after a resize (`Attune_NextFrameSave`); while the
  bridge holds the window, Attune's default offsets are saved, so the next login follows
  the current game monitor.
- **Lost tracker recovery:** When Attune opens or refreshes the tracker or the bridge
  refreshes, Offhand checks the shown tracker's bounds against Mainhand and every
  active workspace. If the tracker still matches its saved anchor and no part overlaps
  any display, Offhand restores the Mainhand default and asks Attune to save it.
  Recovery waits during combat, while unspanned or when workspace geometry is missing.
- **Sync progress box:** `Attune_SyncProgress_Frame` (`BOTTOM 0,150`) moves to the game
  rectangle's bottom centre.
- **Next-steps tooltips:** Attune picks their side from half of `UIParent:GetWidth()`
  (`Attune_NextFrameTip`); on the game monitor its own middle decides instead.

## What it leaves alone

- Hidden trackers, dragged trackers even partly visible on any display, library windows (AceGUI `Frame` main window and raid
  planner, AceConfigDialog options, LibDBIcon, StaticPopups); the quest reward panel's
  slide and the main window's size cap, both checked against `UIParent:GetWidth()`.

## Diagnostics

`AttuneAnchors=<moved>/<total>`, `AttuneSaves=<saves kept>`, `AttuneTooltips=<corrected>`, `AttuneRescues=<lost trackers restored>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek). Read against Attune 16001-47
  (`Attune-Forever-v16001-47.zip` from CurseForge, interface 16001): `Attune.lua`.
- Automated coverage in `tests/bridge-attune.lua` includes mixed-height and mirrored spans.

### Live Forever check before the Beta 56 port, 28 December 2026

Forever 1.60.1.71619, Attune 16001-47, Companion 2.1.9-beta.10, two 2560 × 1440
displays with Mainhand on the right. Tested the checkout bridge with SHA-256
`B4EEAB6D94F5AD49318A5D48645735D07BC2FC4973679D3FA6ADF7F67EF5084B`.
Beta 56 uses guarded placement and save calls added after this test. The temporary candidate replaced zones-border-layout-qa5 for this run only.

- A temporary QA addon placed the real tracker at the Offhand centre. A title-bar
  drag left Attune's native LEFT anchor at (850.24, 0). The visible centre stayed
  at (975.24, 548.57) in UIParent units across UI reload. A separate Attune refresh
  at the Offhand centre recorded zero rescues. The open map could obscure the tracker.
- Twice the probe disabled screen clamping and saved a fully offscreen centre
  at (-500, 548.57). The bridge restored the Mainhand centre of the tracker to
  (3735.95, 787.14) and saved TOPRIGHT (-40, -220). The first recovery survived
  reload. On the repeated check AttuneRescues went from zero to one.
- Full-span screenshots, probe observations and Attune's saved anchor agreed.
  No Attune or probe errors appeared in BugGrabber. The original addon and
  test settings were restored. This check did not exercise a physical
  mixed-height gap, combat, or a cold login with a lost tracker.
