# Built-in GatherLite Bridge

Built-in Offhand bridge (`Bridges/GatherLite/Bridge.lua`) for **GatherLite**.
GatherLite opens its window and HUDs at UIParent's centre or top middle, which
with Offhand is the seam between monitors, and its world-map pins pile up as
hidden children of UIParent once the map lets them go. The bridge is inert (no
frame, hook or timer) unless GatherLite is loaded on the Forever client.

## What it does

- **Window and HUDs:** `GatherLiteWindow` (`CENTER 0,0`), the compass bar
  `GatherLiteHUD` (`TOP -> UIParent TOP 0,0`) and the round HUD
  `GatherLiteCircularHUD` (`CENTER 0,0`) move to the same spot of the game
  rectangle while at GatherLite's default.
- **World-map pins:** pins GatherLite hands to HereBeDragons for the world map
  (ref `GatherLite`, and the fishing plugin's) go under the holder frame
  `OffhandGatherLitePins`, and back there whenever they return to UIParent.

## What it leaves alone

- A HUD the player dragged in move mode (saved from UIParent's centre and top).
- The full-width compass bar option (sized to the whole UIParent), the window
  scale cap and tooltip and reminder sides taken from UIParent's size.
- The options (AceConfigDialog), the LibDBIcon button and a StaticPopup.

## Diagnostics

`/offhand diag` shows `GatherLiteAnchors=<moved>/<total> GatherLitePins=<taken>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against GatherLite commit b22e5a7 (github.com/Wuild/GatherLite, Forever
  only, interface 16001).
- Automated tests pass (tests/bridge-gatherlite.lua). Live Forever QA is pending.
