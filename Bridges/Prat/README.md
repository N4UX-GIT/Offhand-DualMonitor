# Built-in Prat Bridge

Built-in Offhand bridge (`Bridges/Prat/Bridge.lua`) that opens Prat 3.0's
popup message and copy-chat window on Offhand's game monitor. With Offhand,
UIParent spans every monitor, so their default spot (the screen's centre) is
the seam between two monitors. It is inert (no frame, hook, timer or global)
unless Prat 3.0 is loaded on the Forever client.

## What it does

- **Popup message:** `Prat_PopupFrame` (PopupMessage module), default
  `CENTER -> CENTER 0,84`, no parent (`frames/popup.xml`).
- **Copy chat window:** `PratCCFrame` (CopyChat module, `modules/CopyChat.lua`),
  default `CENTER -> UIParent CENTER 0,0` from Blizzard's `DialogBoxFrame`
  template. Built on first use and picked up by the next refresh.
- At that default (or our last spot) each moves to the game rectangle; unspanned, back.

## What it leaves alone

- A copy window the player dragged (Prat does not save its position).
- Prat's options window, an AceConfigDialog window (`addon/options.lua`).
- The chat frames and edit boxes, including the Editbox module's FREE and LOCK
  modes, placed from saved UIParent coordinates (`modules/Editbox.lua`).
- HoverTips tooltips, which use `ANCHOR_CURSOR`.

## Diagnostics

`/offhand diag` shows `PratAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Prat 3.0 `c5b5fdf` (toc lists 16001), github.com/Legacy-of-Sylvanaar/prat-3-0.
- Automated tests pass (tests/bridge-prat.lua). Live Forever QA is pending.
