# Built-in ForeverAuras Bridge

Built-in Offhand bridge (`Bridges/ForeverAuras/Bridge.lua`) that keeps ForeverAuras displays, its options window and profiling windows on Offhand's game monitor. With Offhand, UIParent spans every monitor, so a display placed at the screen centre sits on the seam and one at a screen corner sits on a far monitor. The bridge is inert (no frame, hook, timer or global) unless ForeverAuras is loaded on the Forever client.

## What it does

- **Display parent:** `WeakAurasFrame`, which ForeverAuras fills UIParent with (`SetAllPoints`) and anchors every "Screen" display to. While spanned it is anchored to the game rectangle, so each display keeps its offsets but measures them from the game monitor; not spanned, it gets `SetAllPoints(UIParent)` back. Never in combat while a protected frame hangs off it.
- **Client-saving notice:** `ForeverAurasClientSaveNotice`, a full-screen overlay with a centred panel, handled the same way.
- **Options window:** `ForeverAurasOptions`, first-run default `TOP -> UIParent BOTTOMLEFT GetScreenWidth()/2, GetScreenHeight()-332.5`. While it is still there it moves to the top centre of the game rectangle, also as it shows.
- **Profiling:** `WeakAurasProfilingFrame` and `WeakAurasProfilingReport`, default `CENTER`.

## What it leaves alone

- Windows the player dragged, and a display parent or notice something else re-anchored.
- Displays anchored to "UIParent", the mouse anchor and the personal resource anchor.
- A display already placed by hand across a span: it now moves with the game rectangle.
- An options window spot saved by a drag or resize stays where it was saved.
- Screen-size math: the minimap tooltip side (thirds of UIParent), the mover's centre alignment lines (UIParent's centre), the options-mode mouse and resource anchor spots.
- StaticPopups (core handles them); option sub-windows live inside the options window.

## Diagnostics

`/offhand diag` shows `ForeverAurasAnchors=<moved>/<total> ForeverAurasRegion=<state> ForeverAurasNotice=<state> ForeverAurasFills=<n> ForeverAurasOptions=<game|->/<moves>`. A state is `game`, `screen`, `other` (re-anchored by someone else), `wait` (combat) or `-` (not there).

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against ForeverAuras 1.4.22 (Interface 16001), commit e09449d of github.com/neroxrw/foreverauras (`ForeverAuras.lua`, `ClientSaveWarning.lua`, `Profiling.lua`, `Profiling.xml`, `ForeverAurasOptions/OptionsFrames/OptionsFrame.lua`, `MoverSizer.lua`).
- Automated tests pass (tests/bridge-foreverauras.lua). Live Forever QA is pending.
