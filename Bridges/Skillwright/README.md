# Built-in Skillwright Bridge

Built-in Offhand bridge (`Bridges/Skillwright/Bridge.lua`) for **Skillwright**. Its guide
window and the YippYapp settings window of its embedded LibForever-1.0 open on UIParent's
centre, which with Offhand is the seam between monitors. The bridge moves them to the game
monitor. It is inert (no frame, hook or timer) unless Skillwright (folder `Skillwright`) is
loaded on the Forever client.

## What it does

- `SkillwrightFrame` (the guide, `CENTER 260,40` until the player drags it) and
  `LibForeverWelcome` (the settings window, `CENTER 0,40`).
- Each moves to the same spot of the game rectangle while still at the addon's default (or
  where the bridge last put it), and goes back to the default when Offhand is not spanned.
- Skillwright puts the guide back on its default every time it opens it and while it is shown
  (`SW.Anchor`), so the bridge fits it again at once after each of those.

## What it leaves alone

- A dragged guide, including one restored from `SkillwrightDB.pos` (saved only by the drag).
- A guide attached beside the profession window: it is anchored to `ProfessionsFrame`, not to
  UIParent, and core places that window.
- The side-by-side or cascade spot LibForever gives a window shown first while another of its
  windows is open (`Windows.lua` `Place`, worked out against the whole span).
- Frames on `ProfessionsFrame`, `AuctionHouseFrame` and the Settings canvas; popups, menus,
  tooltips and the LibDBIcon minimap button.
- The guide's side choice beside the profession window tests `UIParent:GetWidth()`: at the
  game monitor's right edge it attaches on the next monitor instead of flipping left.

## LibForever-1.0

LibForever-1.0 is shared by the author's other addons (AutoFeed, BagWarden, BuffWarden,
Campfire, Grudgekeeper, Guildhall), and `LibForeverWelcome` belongs to the library, not to
Skillwright. Only Skillwright was read. A library bridge that learns each window as
the library's `RegisterWindow` registers it could replace this bridge later and cover the whole
family.

## Diagnostics

`/offhand diag` shows `SkillwrightAnchors=<moved>/<total>`.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read from source against the installed Skillwright 1.2.1 (toc `## Version: 1.2.1`,
  github.com/vBaustad/Skillwright, no commit in the package; LibForever-1.0 MINOR 22,
  Windows v6). Not run in a live client.
- Automated tests pass (tests/bridge-skillwright.lua). Live Forever QA is pending.
