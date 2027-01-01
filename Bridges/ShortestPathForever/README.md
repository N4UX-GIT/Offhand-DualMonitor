# Built-in Shortest Path Forever Bridge

Built-in Offhand bridge (`Bridges/ShortestPathForever/Bridge.lua`) for **Shortest Path
Forever**. SPF opens two windows at UIParent's centre and draws its destination pin on a
ring round UIParent's centre, which with Offhand is the seam between monitors rather than
the character. The bridge moves them to the game monitor. It is inert (no frame, hook or
timer) unless SPF is loaded on the Forever client.

## What it does

- **Windows:** `ShortestPathForeverFarming` and `ShortestPathForeverJourneyStops`
  (`CENTER 0,0`) move to the middle of the game rectangle while they still sit at SPF's
  default.
- **Destination pin:** SPF sets `ShortestPathForeverDestinationPin` at `CENTER` of
  UIParent plus a ring offset whenever the heading changes. A hook on the pin's
  `SetPoint` shifts each such offset to the game rectangle's centre; a geometry change
  re-places the pin from SPF's last offsets.
- **Alert banner:** the boat, zeppelin, tram and "discover flight master" warnings show on
  SPF's own unnamed 800x100 MessageFrame at `TOP 0,-182` (`UI/Alert.lua` `ShowBanner`,
  the stock raid warning's spot), made on the first alert. SPF calls `FlashClientIcon()`
  right after it; the bridge post-hooks that function and looks for the banner among
  UIParent's children from that hook only, never from a tick, until found. The banner then
  moves to the top centre of the game rectangle while it is still at SPF's spot, and
  follows Offhand's popup redirect setting like the stock raid warning.

## What it leaves alone

- Windows the player dragged, and pin anchors of any other form.
- The travel arrow and the compass: their stock place is worked out from
  `UIParent:GetWidth()` and the quest tracker in `Mover.Stock`, a function of SPF's
  private namespace, so it stays centred on the whole screen.
- The secure cast button, the hidden binding buttons and the options (Blizzard Settings).

## Diagnostics

`ShortestPathForeverAnchors=<moved>/<total>`, `ShortestPathForeverPin=<shifted>` and
`ShortestPathForeverBanner=<moved>/1`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek). Read against github.com/cjber/shortest-path-forever
  commit c1638272 (`ShortestPathForever.toc`, interface 16001). The ground trail overlay
  (fills `WorldFrame`) and the destination pin's poll frame need nothing.
- Automated tests pass (tests/bridge-shortestpathforever.lua). Live Forever QA is pending.
