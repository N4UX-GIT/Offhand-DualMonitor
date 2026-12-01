# Built-in SkillUp Forever Bridge

Built-in Offhand bridge (`Bridges/SkillUpForever/Bridge.lua`) that keeps SkillUp Forever's shopping
list on Offhand's game monitor. With Offhand, UIParent spans every monitor, so the list's default spot
(UIParent's centre) is on the seam between monitors. Everything else SkillUp Forever shows lives inside
the Professions window or a tooltip. The bridge is inert (no frame, hook, timer or global) unless
SkillUp Forever is loaded on the Forever client.

## What it does

- **Shopping list:** `SkillUpForeverShoppingList`, default `CENTER -> UIParent CENTER 0,0`, created on
  first open at the window scale setting. While it is at that default (or where the bridge last put
  it), it is moved to the centre of the game rectangle, with the offset converted to its scale. When
  Offhand is not spanned it goes back to SkillUp Forever's default.

## What it leaves alone

- A list the player dragged (SkillUp Forever saves no window position).
- The copy window `SkillUpForeverShoppingCopy`, which hangs off the list's top right corner.
- The pages, tabs, details bar and skill bars inside the Professions window, and the recipe preview
  tooltip (owned by its row).
- The settings page, which is Blizzard's Settings panel (core handles it).

## Diagnostics

`/offhand diag` shows `SkillUpForeverAnchors=<moved>/<total>`: whether the list is currently moved.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against commit f456620 of github.com/cjber/skillup-forever (Interface 16001, version token
  `@project-version@`): `UI/ShoppingList.lua`, `UI/Tooltip.lua`, `UI/RecipePreview.lua`,
  `UI/Pages.lua`, `Core/ForeverRequire.lua`.
- Automated tests pass (tests/bridge-skillupforever.lua). Live Forever QA is pending.
