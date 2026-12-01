# Built-in Glowing Bars Bridge

Built-in Offhand bridge (`Bridges/GlowingBars/Bridge.lua`) that keeps
**Glowing Bars**' reminder messages and windows on the game monitor. Glowing
Bars places them from UIParent's top-centre and centre, which with Offhand is
the seam between monitors. The bridge is inert (no frame, hook or timer) unless
Glowing Bars is loaded on the Forever client.

## What it does

- **Reminder messages:** the shared wowkit notice frame (`WowkitNotices.frame`,
  unnamed, `TOP` on UIParent `TOP 0,-180` at the default Message Position and
  Size) moves to the top-centre of the game rectangle. Glowing Bars re-anchors
  it with every message, so its spot has `refit = true`: the shared fitter
  hooks its `SetPoint` and moves it again at once.
- **Windows:** `GlowingBarsOptions`, `GlowingBarsAddedSpells`,
  `GlowingBarsProfiles`, `GlowingBarsLooks` (the reminder table) and
  `GlowingBarsMessage` (`CENTER 0,0`) move to the game rectangle's centre.

## What it leaves alone

- Dragged windows, and a notice moved by the Message Position or Size settings.
- The faded low-health line over the messages (unnamed, kept by the library).
- The reminder table's shrink-to-fit, which measures the whole spanned width.

## Diagnostics

`/offhand diag` shows `GlowingBarsAnchors=<moved>/<total>` and
`GlowingBarsNotice=<refits>` (`-` until the notice frame exists).

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Glowing Bars 4.6.0 (TypeScript source), github.com/vattiss/wowkit `0a5f8a0`.
- Automated tests pass (tests/bridge-glowingbars.lua). Live Forever QA is pending.
