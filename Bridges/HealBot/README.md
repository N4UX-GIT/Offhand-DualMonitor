# Built-in HealBot Continued Bridge

Built-in Offhand bridge (`Bridges/HealBot/Bridge.lua`) that keeps HealBot's options window on Offhand's
game monitor. With Offhand, UIParent spans every monitor, so the window's default spot (UIParent's
centre) is on the seam between monitors. The bridge is inert (no frame, hook, timer or global) unless
HealBot is loaded on the Forever client.

## What it does

- **Options window:** `HealBot_Options`, default `CENTER -> UIParent CENTER 0,0` (`HealBot_Options.xml`).
  Moved to the centre of the game rectangle, also as it shows.
- When Offhand is not spanned, a moved window goes back to HealBot's default.

## What it leaves alone

- A window the player dragged.
- The heal frames `f1_HealBot_Action` to `f10_HealBot_Action`: secure frames whose spot HealBot saves
  as a percentage of the whole screen width and height (`HealBot_Action.lua`), so the saved spot itself
  changes with the span.
- The Forever party join holder `HealBotForeverJoinPanelparty`/`raid` (secure 1x1; its rows hang off
  the heal frames).
- The off-screen snap in `HealBot_TogglePanel` and the debug frames (whole-screen math), the
  HealBot_Tips tooltip (a separate addon folder), StaticPopups and LibDBIcon.

## Diagnostics

`/offhand diag` shows `HealBotAnchors=<moved>/<total>`: the bridged frames currently moved out of how
many the bridge knows.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against HealBot 26.11.27 (`HealBot_Vanilla.toc`, interface 11509 and 16001),
  github.com/davidmarshall15/Healbot commit 303d9b9.
- Automated tests pass (tests/bridge-healbot.lua). Live Forever QA is pending.
