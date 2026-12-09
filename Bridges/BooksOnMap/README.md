# Built-in Books on map (Forever) Bridge

Built-in Offhand bridge (`Bridges/BooksOnMap/Bridge.lua`) for **Books on map (Forever)**. Its
toast, its route tracker card and its windows open on UIParent's top or centre, which with
Offhand is the seam between monitors. The bridge moves them to the game monitor. It is inert (no
frame, hook or timer) unless Books on map (folder `Books_on_map_Forever`) is loaded on the
Forever client.

## What it does

- `BooksOnMapForeverToast` (`TOP 0,-150`), `BooksOnMapForeverRoute` (route card, `TOP 0,-120`
  until the player drags it), `BooksOnMapForeverOptions` (`CENTER 0,0`),
  `BooksOnMapForeverWelcome` (`CENTER 0,0`) and `BooksOnMapForeverWhatsNew` (`CENTER 0,40`).
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.
- The toast and the three windows slide in on every open towards a spot the addon keeps in
  `frame.home` (its first anchor). While the bridge holds such a frame and it is at rest, the
  bridge writes its offsets into that `frame.home` (in place), so every open ends on the game
  monitor; when the bridge has put the frame back at the default, it writes the default back.
  The bridge never makes a `frame.home` of its own.
- The first toast of a session, created and shown in one call, slides to the default once and
  is moved by the next refresh; from then on it opens on the game monitor.

## What it leaves alone

- A frame the player dragged: the addon's drag handler replaces `frame.home` with the dragged
  anchor, and the bridge does not touch that one. A route card restored from `routePos`.
- The side panels (children of the main window), the dropdown menu and its invisible
  full-screen click catcher (closure locals), the Settings category panel, map and minimap
  pins, the world map button and its tooltip.

## Diagnostics

`/offhand diag` shows `BooksOnMapAnchors=<moved>/<total> BooksOnMapHomes=<homes held>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against github.com/EfkaBz/Books-on-Map-Forever commit fc9b1331 (version
  2.4.6, `Books_on_map_Forever.toc`, Interface 16001). Not run in a live client.
- Automated tests pass (tests/bridge-booksonmap.lua). Live Forever QA is pending.
