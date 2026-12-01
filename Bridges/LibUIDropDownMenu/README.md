# Built-in LibUIDropDownMenu Bridge

Bridge for **LibUIDropDownMenu-4.0** (embedded by Atlas, Gargul,
NovaInstanceTracker, MobInfo2, ForeverAurasOptions and others), the library copy
of Blizzard's dropdown menus. Its lists pick their side from the whole screen:
with Offhand a menu opened near the game monitor's inner edge spills across the
seam or onto the next monitor. It registers on the Forever client only and stays
inert (no frame or hook) until LibStub has LibUIDropDownMenu-4.0.

## What it does

- **Menus across the seam:** `lib:ToggleDropDownMenu` (which also opens
  `lib:EasyMenu` menus and every submenu) is post-hooked. After each toggle every
  shown list `L_DropDownList1`, `L_DropDownList2`, ... is queued with
  `Offhand.API.QueuePopupBounds(list, nil, nil, true)`: Offhand moves it onto the game
  monitor one frame later, only when the pointer is on the game monitor and the
  list crosses an edge of the game rectangle.
- A newer copy of the library (a higher minor version) is hooked again on the next
  non-tick refresh.

## Versions handled

Only major version 4.0, the one in every copy read: minor 90146 (Atlas, Gargul,
NovaInstanceTracker, MobInfo2) and minor 90135 (ForeverAurasOptions). Its toggle
is `lib:ToggleDropDownMenu`; no copy defines a global toggle function. Other
majors were not found in those sources and are not handled.

## What it leaves alone

Where a list is anchored, a menu opened from another monitor, and everything while
Offhand is not spanned or in combat (decided by Offhand core).

## Diagnostics

`LibUIDropDownMenuHooks=<hooks installed> LibUIDropDownMenuQueued=<lists queued>`

## Origin and evidence

Contributed by Kintrok (@DCtheGeek). Read against `LibUIDropDownMenu.lua` as
embedded in Atlas, Gargul, NovaInstanceTracker and ForeverAurasOptions (Forever
top 100 sources) and in MobInfo2 (`create_DropDownButtons`,
`lib:UIDropDownMenu_CreateFrames`, `lib:ToggleDropDownMenu`). Automated tests pass
(tests/bridge-libuidropdownmenu.lua). Live Forever QA is pending.
