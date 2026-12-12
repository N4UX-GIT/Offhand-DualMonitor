# Built-in Narcissus Bridge

Built-in Offhand bridge (`Bridges/Narcissus/Bridge.lua`) for **Narcissus**, the full-screen
character pane and photo studio. It moves Narcissus's dialogs and corner widgets to the game
monitor, fits its vignette and capture backdrop to the game rectangle, and re-centres the
reference frame its whole character pane hangs from. It is inert (no frame, hook or timer)
unless Narcissus (folder `Narcissus`) is loaded on the Forever client.

> **Partial live coverage.** The turntable and character cinematic use different windows.
> Check these separately on the target client.
>
> 1. **The guide strip fit** (`Narci_GuideLineFrame`, below). It depends on when Narcissus
>    sizes the strip compared with Offhand's first layout (login, `/reload`, toggling
>    Offhand) and on how the client resolves a parentless frame anchored `TOP` and `BOTTOM`
>    to `UIParent`. If it misbehaves, the character pane straddles the seam as it does
>    without the bridge, or lands somewhere else.
> 2. **The width of the pane** when the game monitor is not as tall as the whole window
>    (monitors of different heights). Check both gear columns, stats and any enabled letterbox
>    bars after the opening animation. Closing the pane should return the regular interface.
> 3. **The vignette and capture backdrop.** Both are `setAllPoints="true"` frames with no
>    parent. The rect fitter only acts if the client reports them as `TOPLEFT` and
>    `BOTTOMRIGHT` at 0,0 on `UIParent` (or with no relative frame). Otherwise they keep
>    filling the whole window (`NarcissusVignette=other` in the diagnostics).
> 4. **The screenshot toolbar's tucked-away position**, which the bridge reads from
>    Narcissus's own `SetPoint` calls through a post-hook.
>
> Please check after login, after `/reload`, after toggling Offhand, and with a game monitor
> that is 16:9 and one that is not.

## What it does

- **Dialogs and widgets**, moved to the same spot of the game rectangle while they still sit at
  Narcissus's default (or where the bridge last put them), and put back when Offhand is not
  spanned:
  - `Narci_ExitConfirmationDialog`: `CENTER 0,15` (`Modules/PhotoMode/ExitConfirmationDialog.xml`).
  - `Narci_MsgAlertContainer`: `BOTTOMLEFT 0,0` (`Modules/MsgAlert/Alert.xml`).
  - `NarciScreenshotToolbar`: `BOTTOMLEFT 0,0` shown, `0,-80` tucked away. Narcissus re-anchors
    it as it fades in and out (`Modules/ScreenshotTool/Toolbar.lua` `UpdateAnchor`, `FadeIn`,
    `FadeOut`). A post-hook on the toolbar's `SetPoint` notes the y Narcissus asked for, and the
    spot refits the toolbar at once.
  - `NarciSharedStaticPopup`: `TOP 0,-135`, set before every show (`Widgets/StaticPopup.lua`
    `FindBestPosition`), refitted at once. Created on first use and picked up by the next refresh.
  - `NarciDressingRoomTaintAlertFrame`: `TOP 0,-135`, set on every show
    (`Modules/DressingRoom/TaintPopup.lua` `ShowFrame`), refitted at once.
  - The generic taint alert (unnamed, `Modules/AddOnError/AddOnError.lua`): made on the first
    blocked action from a template whose mixin is the global `NarciGenericTaintAlertFrameMixin`.
    A post-hook on the mixin's `ShowFrame` (copied into the frame when it is made) gives the
    bridge the frame, which then gets a `TOP 0,-135` spot, refitted on every show. An alert
    placed under `StaticPopup1` is left there.
  - `NarciOutfitShowcase` (`Modules/Showcase/Showcase.xml`) and
    `NarciPhotoModeLightingPresetFrame` (`Modules/PhotoModeNew/LightingPreset.xml`): `CENTER 0,0`.
- **Visual layers** (`Shared.NewRectFitter`, as in `Bridges/WIM` and `Bridges/ThreatClassic2`):
  `Narci_Vignette` (`Narcissus.xml`: its three vignette textures fill it, background strata) and
  `Narci_FullScreenAlphaChannel` (`Modules/PhotoMode/PhotoMode.xml`: a black texture behind the
  models during a layered capture). While spanned both fill the game rectangle. They get
  `SetAllPoints(UIParent)` back when the span ends.
- **Letterbox bars.** `Filters/Letterbox.xml` explicitly anchors both black textures to
  `UIParent`. While the vignette is fitted, the bridge anchors these textures to their
  enclosing mask instead, using the selected letterbox ratio and the game's dimensions.
  The button follows the lower texture. Narcissus controls the animation and visibility.
- **The guide strip** `Narci_GuideLineFrame` (`Narcissus.xml`, sized by
  `Narci_GuideLineFrame_OnSizing` in `Main.lua`). When `WorldFrame`'s aspect is not 1.78 at
  sizing time, which on a side-by-side span it never is at load, Narcissus anchors it `TOP` and
  `BOTTOM` on `UIParent` at 0,0 and gives it the width of a 16:9 screen as tall as `WorldFrame`.
  Its two virtual lines, the equipment slot buttons, the stats (`Narci_Attribute`), the sticker
  container, the storyboard and quest item display, and the settings window (from
  `Narci_VirtualLineCenter`'s centre) are all placed from it, so on a span they all sit on the
  seam while the character model, anchored to `WorldFrame`, is drawn on the game monitor.
  While the strip still has those two 0,0 anchors (or the ones the bridge gave it), the bridge
  moves them to the top and bottom centre of the game rectangle, which centres the pane on the
  game monitor and gives it the game's height. It runs from a post-hook on
  `Narci_GuideLineFrame_OnSizing` (Narcissus calls it by name from `SetUltraWideFrameOffset` at
  `PLAYER_ENTERING_WORLD` and from the Baseline Offset slider) and on every refresh. When
  Offhand is not spanned it puts the 0,0 anchors back. It never moves the strip in combat
  (the slot buttons are secure and hang off it); the next refresh does. It never calls
  Narcissus's sizing function, and a sizing call made while it writes the anchors is not
  answered with a second fit.
- **Mixed heights.** The bridge limits the parentless strip's scale to the game width and
  adjusts the top and bottom offsets in that scale. This leaves the right-column animation
  coordinates intact. The equipment buttons and stats use separate roots, so the bridge
  scales `Narci_Character` and `Narci_Attribute` by the game's fraction of the full height.
  Only the native or last fitted scales qualify. No saved setting changes. When the span
  ends, each root still using the fitted scale returns to its original scale.
- **Why the width is kept.** Narcissus places the right virtual line from the width it worked
  out (`RIGHT` at `0.618 * W - W + 32`, `Main.lua`), and the right-hand slot column and the stats
  hang from that line. Setting the width from outside would put that column out of step with
  the width. Calling Narcissus's sizing function instead was rejected: it returns early on a 16:9
  `WorldFrame`, and it resets the right line, which undoes the layout of an open pane. With
  monitors of the same height the kept width is already right: Narcissus works it out as
  `min(H * 16 / 9, W)` of the whole window, which is the width of a 16:9 game monitor of that
  height. If a sizing call comes after Offhand has fitted `WorldFrame` to a game monitor that is
  not 16:9 (ultra-wide), Narcissus works the width out from the game monitor itself; whether the
  `PLAYER_ENTERING_WORLD` call comes before or after Offhand's layout is not known from source.

## What it leaves alone

- **The guide frame while it fills `UIParent`** (`TOPLEFT`/`BOTTOMRIGHT` from `Narcissus.xml`).
  Narcissus keeps that shape when `WorldFrame` is 16:9 at load (a single 16:9 screen, or a span
  whose overall aspect is 16:9, such as a 2x2 grid). It is the frame the pane is laid out in, not
  a visual layer, so the rect fitter does not take it (`NarcissusGuide=fill`).
- `Narci_ModelSettings` (photo mode panel, `Modules/PhotoMode/PhotoMode.xml`,
  `Modules/PhotoMode/PlayerModel.lua` `OnHide`): it has two anchors at once, `CENTER` on
  `Narci_VirtualLineRightCenter` (which follows the guide strip) and `BOTTOM` on `UIParent`
  `BOTTOM` 0,4. Which one fixes its horizontal position is up to the client, so the result of
  moving only the `UIParent` one cannot be known from the source.
- `NarciTextOverlayContainer` (`Modules/PhotoMode/SpeechBalloon.xml`): it fills the window but
  holds the speech balloons, the edit box, talking heads and the subtitle bars with their
  clickable areas, so it is not a visual layer. New balloons start at the window's centre.
- The full-screen anchors of `Narci_Character` (`Narcissus.xml`). This transparent holder
  draws nothing itself. Its visible slot buttons follow the fitted guide lines.
- The screen tint (`Filters/CameraEffect.lua`) and photo effects.
- Screen sums Narcissus takes once at load into locals, before Offhand has a game rectangle,
  which no bridge can reach: the ultra-wide test and the Baseline Offset slider range, and the
  model hit-area shrink limit (`SettingsFrame.lua`), and the speech balloon snap line at half of
  `WorldFrame`'s width (`Modules/PhotoMode/SpeechBalloon.lua`).
- Four unnamed frames kept in locals with no table path to them: the top message
  (`Widgets/TopMessageFrame.lua`, `TOP 0,-144`), the AFK countdown
  (`Modules/AFKScreen/AFKScreen.xml`, `TOP 0,-120`), the spell visual tutorial
  (`Modules/PhotoMode/SpellVisualBrowser_Tutorial.lua`, `CENTER`) and the wardrobe model
  container (`Modules/PhotoMode/PlayerModel.lua`, `CENTER`).
- `SetUIVisibility(false)` while Narcissus is open (`API/UIParentFade.lua`): it hides everything
  under `UIParent` on every monitor, Offhand's workspace windows included. That is Narcissus's
  design.
- A dialog the player dragged (the showcase and the lighting presets are movable), frames
  re-anchored to a slot button or panel before every show, cursor followers, the minimap button
  and the `Narcissus_GamePad` holder frame.
- `Narcissus_Achievements` and `Narcissus_BagFilter` load nothing on Forever (every file line of
  their tocs is `[AllowLoadGameType standard]`); `Narcissus_Barbershop` and the two database
  folders place nothing on the screen.

## Diagnostics

`/offhand diag` shows `NarcissusAnchors=<moved>/<total> NarcissusAlphaChannel=<state>
NarcissusVignette=<state> NarcissusFills=<n> NarcissusGuide=<state>/<fits>`. The layer states are
the rect fitter's (`game`, `screen`, `other`, `-`). The guide state is `game` (fitted to the game
rectangle), `screen` (at Narcissus's own anchors, not spanned), `fill` (filling `UIParent`, left
alone), `other` (anchored some other way, left alone), `wait` (combat), `-` (no frame) or `error`;
`<fits>` counts the strip's anchor writes. The total is 7 until the generic taint alert has been
shown once, then 8.

## Origin and evidence

- Contributed by Kintrok (@DCtheGeek).
- Read against Narcissus 1.8.7 d (`## Interface: 120107, 120105, 16001`),
  github.com/Peterodox/Narcissus commit 10035a3, with the `[AllowLoadGameType standard]` files left
  out.
- Forever 1.60.1.71346, 12 December 2026. With the earlier bridge from `19ce3f34` loaded by
  a temporary probe, the 09:53:24 turntable appeared centred on Mainhand. Its guide strip
  extended about 720 physical pixels past each side of the 2560×1440 game area in the
  4000×2560 span. The full character pane was not open in that capture.
- The mixed-height case in `tests/bridge-narcissus.lua` covers scale conversion, bars,
  lockdown deferral, external scale changes and restoration. The simulation does not cover
  rendering, animation timing or protected equipment interactions.
