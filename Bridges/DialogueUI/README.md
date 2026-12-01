# Built-in DialogueUI Bridge

Built-in Offhand bridge (`Bridges/DialogueUI/Bridge.lua`) that keeps
**Dialogue UI**'s quest, book and settings frames, its alerts, clipboard,
reward tooltip and quest-complete flyout on the game monitor. It began as the
former `Core/DialogueUICompat.lua` moved behind the bridge contract. It is not limited to the Forever client, and it registers
before Dialogue UI exists: the core module always kept a loader waiting for the
vendor's `ADDON_LOADED`, so a Dialogue UI that loads after Offhand is still
attached. Until then it hooks nothing.

## What it does

- While Offhand is enabled and spanned, Dialogue UI's own anchors on `UIParent`
  are moved to the Mainhand frame with their offsets unchanged. Child-to-owner
  anchors, protected and forbidden frames are left alone.
- The quest, book and settings roots are scaled by Mainhand's pixel-height
  ratio from their first native scale, and a live Frame Size change is
  finished at Dialogue UI's own target size.
- Frames one level below the quest root's children that Dialogue UI anchors
  to `UIParent` itself (the LFG "Ready To Enter" alert, at `UIParent`'s top)
  and the book's screen vignette (anchored from the screen's top to its
  bottom) are moved to Mainhand the same way.
- Dialogue UI's anonymous reward tooltip is queued for Offhand's popup bounds
  pass whenever it is shown, anchored or laid out. It has no parent, so it is
  found once by its methods in the frame list (`EnumerateFrames`) as soon as
  Dialogue UI is loaded, not only after an item reward was processed.
- The copy-text clipboard has no parent either and is anchored to
  `UIParent`'s centre, the seam. It is found in the same walk and treated like
  the quest, book and settings roots (Mainhand anchor and scale).
- The quest-complete flyout, a `UIParent` child that Dialogue UI places at the
  cursor but never below half of `UIParent`'s height (the upper monitor of a
  layout stacked with the game below), is found after Dialogue UI's
  `HandleQuestComplete` and queued for popup bounds whenever it is placed or
  shown.
- When Offhand is disabled or not spanned, the anchors and scales it changed go
  back to Dialogue UI's own.

## Not covered

- The draggable quest-popup and quick-slot widgets and their dock anchor
  (`WidgetManager.lua`) are private frames without a global name. Their
  default spot is left of the screen centre (`LEFT`, screen `CENTER`), which
  on a stacked layout is near the seam. A spot the player dragged them to is
  saved against `UIParent`'s bottom-left corner.
- With Dialogue UI's "Use Blizzard Tooltip" option, `GameTooltip` and the
  shopping tooltips are reparented to a parentless frame while a reward is
  hovered. Offhand's core observes those tooltips by name; the reparented case
  has not been checked.

## How core reaches it

- It registers as `DialogueUI` with one callback, `GetDebugDiagnostics`. Its refreshes stay its own
  `ADDON_LOADED`, `PLAYER_ENTERING_WORLD`, `DISPLAY_SIZE_CHANGED` and
  `UI_SCALE_CHANGED` events and its hooks on Dialogue UI's frames.
- Services: `GetGameRect` (enabled and spanned), `GetMainhandFrame`,
  `GetMainhandPixelHeightRatio` and `QueuePopupBounds`.
- Its detailed report is not part of the compact `/offhand diag` line. The
  `Dialogue UI diagnostics` line of `/offhand diag debug` now comes from the
  bridge through `Bridges:GetDebugDiagnostics()`, with the same text.

## Evidence

The regression suite exercises stacked and side-by-side layouts. It covers the group
alert, vignette, clipboard, reward tooltip and quest-complete flyout, including
discovery across combat. Live checks of these additional surfaces are pending.
[Regression suite](../../tests/dialogue-ui-compat.lua)
