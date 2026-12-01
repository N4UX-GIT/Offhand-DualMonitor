# Companion client coverage and release gate

## CoA QA11 cold launch with no saved delay

On 26 November 2026 the QA11 Companion ran before CoA 3.3.5.12340 with
auto-span enabled and no saved delay. The first ordinary Windowed sample
was 2400 × 1350 at (80, 32). Within 7.3 seconds of that sample the same
window spanned both displays, with a 4551 × 2560 drawable clipped to the
4000 × 2560 desktop. This interval includes client discovery.

At the first world-entry event the addon accepted window observations 1 and
2. The world filled the 2560 × 1440 Mainhand. The player frame, minimap and
action bar were inside its bounds. The minimap measured 183.7 × 183.7 and
the portrait 84 × 84. The session trace recorded zero reloads before Restore.
Restore Window and one five-second UI reload returned the original HWND,
bordered style, DPI, position, client size and full world. The restored
minimap measured 209.2 × 209.2. The game kept its 2560 × 1440 resolution.

In a second cold launch from **Windowed (Fullscreen)**, the same packaged
Companion auto-spanned the original borderless 2560 × 1440 window before
login. At the first world-entry event, observations 1 and 2 placed the
world on Mainhand. The player frame, minimap and action bar were within its
bounds. The minimap measured 183.7 × 183.7 and the portrait 84 × 84.
First login required zero reloads. Restore Window and one six-second UI
reload returned the same borderless window to (0, 0) at 2560 × 1440,
with its original style and DPI. The world filled the restored window,
the minimap measured 223.1 × 223.1 and the portrait measured 102 × 102.

No delay preference was written during either run. Companion preferences,
Offhand profiles and display settings were restored afterward. The private
ZIP contains the exact tested executable and all 113 QA10 addon files.
The preference regression covers saved delays and the 15-second default
for official clients. Both QA11 cold-launch runs used the same two displays.

Archive SHA-256 `804424550d483cfab451cc6bbfd81baac776756382775b7557ad06394f7cb1c3`.
Companion SHA-256 `b25105ac101917177bb436a6246acca4459338e371845184a52373013d5e9328`.

## CoA QA10 single-reload Span and Restore

On 26 November 2026 the paired QA10 build passed manual Span and Restore
on CoA 3.3.5.12340 in both windowed modes. A 2560 × 1440 Mainhand and a
1440 × 2560 portrait workspace occupied a 4000 × 2560 desktop bounding
rectangle. Companion calculated a 4551 × 2560 drawable from the game's
2560 × 1440 resolution and clipped it to the two displays.

| Starting mode | Span reload | Restore reload | Verified restored drawable |
| --- | --- | --- | --- |
| Windowed (Fullscreen) | 5 s | 6 s | Borderless 2560 × 1440 at (0, 0) |
| Ordinary Windowed | 6 s | 5 s | Bordered 2400 × 1350 at (80, 32) |

Each time is one leave-world to enter-world pair. Each action retained the
same HWND and resolution with zero graphics restarts. The world filled
Mainhand. In both spans the minimap measured 183.7 × 183.7 drawable pixels,
the portrait 84 × 84 and the first action icon 47.2 × 47.2. The desktop
and game screenshots each showed a 23 × 23 test square. Four hover targets
responded in each span, two per display. Restore reproduced the original
window style, position, HUD sizes and full world in both modes.

The ordinary window initially capped the width at 4020 pixels and triggered
rollback. Applying the Win32 popup style during a padded span let CoA accept
4551 pixels while keeping its Windowed setting. Restore reinstated the
original bordered style. The packaged binary was retested in both modes.

Median client-reported FPS over the five seconds leading up to each capture
was 150 / 140 / 142 before, during and after the borderless span, and
133 / 137 / 111 in ordinary Windowed. These short parked samples cannot
isolate the cost of the 13.8% larger drawable.

Cold-launch auto-span also passed from Windowed (Fullscreen) on this rig.
Companion was running with auto-span enabled before a fresh CoA process
opened at (0, 0), 2560 × 1440. Before login the same HWND expanded to
4551 × 2560. At the first `PLAYER_ENTERING_WORLD`, the addon accepted fresh
window observations 1 and 2. The world filled the 2560 × 1440 Mainhand, and
the player frame, minimap and action bar were inside it. The first login
required zero reloads. Restore Window and one six-second UI reload returned
the exact original window handle, bounds, style, DPI and full world. The
trace contained no graphics restart or blocked addon action. The probe
was removed and the original Companion and game settings restored.

Cold launch from ordinary Windowed exposed a timing dependency. With the
default 15-second auto-span delay, the native drawable expanded to
4551 × 2560, but the addon's first world-entry sample had neither window
observation (serials 0 and 0). The world filled the padded canvas and the
minimap measured 396.7 × 396.7. The character entered the world about three
seconds after Companion generated the layout. Generation and native resize
alone do not prove the addon read the layout on that UI load. Restore and
one reload returned the original bordered style, position and 2400 × 1350
client, with a 209.2 × 209.2 minimap.

With the same build and **Auto-span delay (sec)** set to **0**, a second
ordinary Windowed cold launch passed. At the first world-entry event the
addon had fresh observations 1 and 2. The world, player frame, action bar
and minimap were on Mainhand without a reload. The minimap measured
183.7 × 183.7 and the portrait 84 × 84. Restore and one six-second reload
returned the original HWND, bordered style, position and 2400 × 1350
client. This result establishes a working configuration on this rig;
other combinations of login speed and span delay remain timing-dependent.

The tests cover this physical layout. Other aspect ratios have geometry
regression coverage. An active weapon enchant remains deferred. The global release gate still
lists two Forever live retests. QA10 is a private CoA contributor build.

Archive SHA-256: `ff93e9cfacd2cbdb26670cd00612d7736220998f8d04d91835c72aa407b33afb`.
Companion SHA-256: `41f9af8d7cd1e3f8289f609408c1505b526631f69b3187425830c7891396af62`.

## CoA single-reload prototype, 26 November 2026

Tested the QA9 addon with a private Companion prototype on CoA 3.3.5.12340
in Windowed (Fullscreen). The game kept its 2560 × 1440 graphics setting.
Companion extended the native window 551 pixels beyond the desktop to
preserve the original aspect. The 4551 × 2560 game screenshot included
that padding. The visible world filled the 2560 × 1440 Mainhand, and the
1440 × 2560 portrait display remained available for the workspace.

| In-game measurement | Before Span | Spanned | After Restore |
| --- | --- | --- | --- |
| Minimap, drawable pixels | 223.1 × 223.1 | 183.7 × 183.7 | 223.1 × 223.1 |
| Player portrait | 102 × 102 | 84 × 84 | 102 × 102 |
| First action icon | 57.4 × 57.4 | 47.2 × 47.2 | 57.4 × 57.4 |
| Test square, measured separately on the desktop and in the game screenshot | 28 × 29 | 23 × 23 | 28 × 29 |

Each Companion action used one player-initiated reload. Each recorded one
`PLAYER_LEAVING_WORLD` and one `PLAYER_ENTERING_WORLD`, six seconds apart.
The original HWND survived both actions. Restore returned the full world,
original borderless bounds, window style and HUD proportions. Two pointer
targets on each display received their expected in-game hover events.
The probe recorded no graphics restart, blocked addon action or Lua error.

This prototype is scoped to this physical layout and borderless mode. Its
drawable contains 13.8% more pixels than the 4000 × 2560 desktop bounding
rectangle. Frame-time impact, ordinary Windowed mode and other layouts
remain unmeasured. The contributor package is still QA9.

## CoA QA9 HUD aspect and graphics recovery, 26 November 2026

On CoA 3.3.5.12340, QA9 kept the world on the 2560 × 1440 Mainhand and
rendered the HUD in proportion across the 4000 × 2560 drawable. The second
display was a 1440 × 2560 portrait monitor to the left. Each live action
used one Companion button press and one in-game reload. Companion placed
the replacement window of the same game process automatically in both directions.

The player reported two visible loads and found the transition jarring.
The QA9 trace shows a second leave-world and enter-world cycle after the
graphics restart. Count visible transitions separately from the number of
times the player types `/reload` when comparing alternatives.

| Final paired build | Drawable | Minimap | Player portrait | First action icon |
| --- | --- | --- | --- | --- |
| Span from either windowed mode | 4000 × 2560 | 183.8 × 183.7 | 84.0 × 84.0 | 47.3 × 47.2 |
| Restore, Windowed (Fullscreen) | 2560 × 1440 | 223.1 × 223.1 | 102.0 × 102.0 | 57.4 × 57.4 |
| Ordinary Windowed, before Span and after Restore | 2400 × 1350 | 209.2 × 209.2 | 95.6 × 95.6 | 53.8 × 53.8 |

The table uses in-game bounds sampled within half a second of each screenshot.
The coloured square measured 23 × 23 screenshot pixels in both spans. Four
in-game hover targets responded under the desktop pointer in each mode, two
per display. Restore returned the original 2560 × 1440 game resolution, the
full world view and the original window style and position in each mode.
The ordinary window's outer bounds were (72, 1), 2416 × 1389 before and after.
The borderless window filled Mainhand at (0, 0). The final runs recorded
zero blocked addon actions and zero reported Lua or layout errors.

QA9 applies the matching graphics resolution during Offhand's own
`ADDON_LOADED` on a fresh Companion observation. CoA initializes the new
canvas during that UI load. An earlier prototype waited until after login,
which left the prior aspect active on Restore. CoA blocked its subsequent
programmatic UI reload. The tested package uses the player's ordinary reload.

Contributor archive `Offhand-CoA-Windows-QA9.zip` has SHA-256
`46b136d41bf24e2587565c026ecb9e3f56488002f01a3ad6050c46530fc135e0`.
The packaged Companion matches the live executable, SHA-256
`dde4eadf5fe718b523cf050534b6fc4ce13308c4704e764e207e18f5e0d0f1ba`.
The installed addon matched all 113 packaged files after resetting the
generated observations and topology. QA9 coverage is limited to manual
Span and Restore on the tested layout. Cold auto-span was last exercised
on QA8. An active temporary weapon enchant remains deferred.

## CoA QA8 HUD proportions, 26 November 2026

The contributor reported an oval minimap after Span. On CoA 3.3.5.12340
with QA8, a 2560 × 1440 Mainhand and a 1440 × 2560 display to the left,
the window and world landed in the expected positions while the UI canvas
retained the 16:9 aspect of the original game resolution. The spanned
drawable was 4000 × 2560 (25:16). This made a square UI element render at
about 88% of its intended width relative to its height.

| Windowed (Fullscreen) measurement | Minimap | Player portrait | First action icon | Solid square in game screenshot |
| --- | --- | --- | --- | --- |
| QA8 span at the original game resolution | 161.5 × 183.7 | 73.8 × 84.0 | 41.5 × 47.2 | 20 × 23 |
| Span after applying the measured 4000 × 2560 game resolution | 183.8 × 183.7 | 84.0 × 84.0 | 47.3 × 47.2 | 23 × 23 |
| Restore at the original 2560 × 1440 game resolution | 223.1 × 223.1 | 102.0 × 102.0 | 57.4 × 57.4 | 28 × 29 |

Frame dimensions are in drawable pixels derived from in-game bounds at
capture time. The last column independently measures the coloured interior
of an 18-unit square in the game screenshot. In both spanned measurements
the world occupied Mainhand. The corrected span was an experiment using the
QA8 binaries and a separate probe.

Writing `gxResolution` and reloading the UI left the old canvas active.
Applying the change with `RestartGx()` replaced the game's HWND and returned
the window to one display. QA8 lost its selected window. Reopening Companion
and spanning the new window demonstrated the corrected proportions. Restoring
only the native window while retaining the combined game resolution stretched
the UI horizontally and left the world inset despite a missing window
observation. Reapplying the original resolution and reloading restored the
original world and HUD. A shipping correction needs to cover both directions,
including the period when CoA's resolution matches a stale layout on disk.

## CoA single-folder QA8, 26 November 2026

Tested addon 2.1.5-beta.42 and Companion 2.1.9-beta.4, both built for
`conquest-qa8`, on Windows with CoA 3.3.5.12340. The only installed Offhand
addon was `Interface\AddOns\Offhand`. A separate QA probe recorded frame
bounds and hover events. It is excluded from the contributor package.

The verified contributor archive is `Offhand-CoA-Windows-QA8.zip`, SHA-256
`27392beb77e727ddb5a4c29f1551f666af320af63dbccf12ada9f4b6a3fd240e`.
Its Companion executable matches the live binary, SHA-256
`174e5fbf2643f66953bcbab53258486635f6d852fe079292ec7eab9de2cc7074`.

| Live check | Result |
| --- | --- |
| Ordinary Windowed, **Span WoW Now** and one `/reload` | Fresh observations 1 and 2. The 4000 × 2560 window spanned both displays. The world filled the 2560 × 1440 Mainhand, with the player frame, minimap and action bar inside it. |
| **Restore Window** and one `/reload` | Original 2400 × 1350 client at desktop (80, 32). The HWND, style, client and outer bounds, DPI, world and sampled HUD positions matched the baseline. |
| Test Companion terminated abruptly during a verified span | Both files retained observation 3. The next reload rejected the stale record despite the window still measuring 4000 × 2560. |
| Windowed (Fullscreen), fresh process auto-spanned before character login | The first UI load accepted observations 1 and 2 and placed the world and HUD on Mainhand. Restore returned the original 2560 × 1440 borderless window. |
| Windowed (Fullscreen), manual Span and Restore | Game screenshots measured 4000 × 2560 and 2560 × 1440 respectively. Four hover targets responded, two per display. Both borderless restores matched the original HWND, style, bounds and DPI. |

Each manual action used the Companion button and a normal UI reload. Additional
QA reloads flushed the preceding session's measurements to disk. The probe
recorded no Lua or layout errors. The active weapon enchant remains deferred.

The normal addon manifest reads the initial sample, a static request file and
the confirmation in order. While the selected CoA window matches the display
plan, Companion watches its own request file using a Windows opportunistic
lock. When the file opens, Companion checks the native window again, writes
the initial sample first and the confirmation second, and releases the file.
Equal or descending serials, mismatched window tokens and mismatched layouts
cannot confirm a span. Live coverage is for the tested local Windows install.

## CoA QA7 buff placement, 26 November 2026

Tested the packaged QA7 addon with the QA5 Companion on CoA 3.3.5.12340 in
ordinary Windowed mode. The QA6 control reproduced 152 position changes
in four seconds. Each QA7 trace sampled four seconds after the UI settled.

| Phase | Render frames | PvE Mode position changes | Desktop rectangle | Independent captures with icon visible |
| --- | ---: | ---: | --- | ---: |
| Before Span, 1024 × 768 window | 682 | 0 | (1613, 334) to (1639, 360) | 44/44 |
| Span and reload, 4000 × 2560 | 686 | 0 | (2237, 17) to (2283, 56), on the 2560 × 1440 primary | 44/44 |
| Restore and reload, 1024 × 768 window | 663 | 0 | (1613, 334) to (1639, 360) | 42/42 |

The native top-right anchor of `ConsolidatedBuffs` retained its offsets. Its
reference was `UIParent` before Span and after Restore, and `WorldFrame`
while spanned. CoA continued writing the buff anchor on every native update.
The vanity group and all three temporary-enchant buttons retained their
native anchor relationships. No temporary weapon enchant was active during
this run. The probe recorded no Lua or layout errors.

The same QA7 addon and QA5 Companion also passed in Windowed (Fullscreen).
Each row covers four seconds after the UI settled. Desktop coordinates are in
pixels relative to the top-left of Mainhand.

| Phase | Render frames | PvE Mode position changes | Icon rectangle | Captures with icon visible |
| --- | ---: | ---: | --- | ---: |
| Before Span, 2560 × 1440 borderless | 695 | 0 | (2114, 21) to (2177, 69) | 43/43 |
| Span and reload, 4000 × 2560 | 657 | 0 | (2237, 17) to (2283, 56) | 43/43 |
| Restore and reload, 2560 × 1440 borderless | 679 | 0 | (2114, 21) to (2177, 69) | 40/40 |

Restore returned the same game window to its original client and outer bounds
at (0, 0), with the original borderless style. In all three traces CoA continued
to position the buff relative to `ConsolidatedBuffs`, and the vanity and enchant
anchors kept their native relationships. The probe recorded no Lua or layout
errors. An active weapon enchant's appearance, spacing and expiry remain untested.

## CoA PvE Mode buff flicker, 26 November 2026

On CoA 3.3.5.12340 in ordinary Windowed mode, the gold icon beside the
minimap was the permanent **PvE Mode** aura on `BuffButton1`. In each
four-second sample the icon remained shown at full opacity. Its position
changed with its parent, `BuffFrame`. Independent desktop captures also
showed the icon changing location or disappearing from its visible position.

| QA6 addon and QA5 Companion | Render frames sampled | Position changes | Visible result |
| --- | ---: | ---: | --- |
| Before Span, 1024 × 768 | 675 | 152 | Shifts about 26 pixels horizontally near the minimap |
| Spanned and reloaded, 4000 × 2560 | 690 | 151 | Jumps between desktop (2191, 21) on Mainhand and (2237, −1097) above it |
| After Restore and reload, 1024 × 768 | 685 | 150 | Returns to the same two nearby positions as before Span |
| Restored window, only Offhand's default buff placement omitted | 665 | 0 | Stable at CoA's native location |
| Restored window, original QA6 placement reinstated | 675 | 152 | Flicker returns |

CoA's `TemporaryEnchantFrame_Hide` in `Interface/FrameXML/BuffFrame.lua:487`
reapplied the top-right anchor of `ConsolidatedBuffs` roughly once per
render frame. Offhand's `BuffFrame:SetPoint` hook in `Core/SeamRedirect.lua`
requested a HUD layout on a 0.05-second timer. That layout cleared the
native anchor and placed `BuffFrame` relative to `UIParent` at a Mainhand
offset. The following native update moved it back. In the restored sample
the trace counted 686 native anchor writes and 75 Offhand placements.

The control omitted the single `BuffFrame` entry from Offhand's HUD layout
in the temporary test install. The rest of Offhand stayed enabled. The
original package passed installed parity again before the final sample.
The QA7 run above verifies the fix against this QA6 control.

## CoA panel drag and reload with QA6 addon and QA5 Companion, 26 November 2026

On CoA 3.3.5.12340 in ordinary Windowed mode, the tester dragged each
panel by its title from Mainhand onto the portrait display on the left.
Each panel was visible when a normal UI reload began. All three closed
during reload. After reopening each through its native binding, its four
edges matched the measured drop rectangle to the pixel.

| Panel | Desktop rectangle after drop and after reopening |
| --- | --- |
| World Map | (−1422, −644) to (−18, 238) |
| Character (`AscensionCharacterFrame`) | (−995, 86) to (−112, 642) |
| 16-slot backpack (`ContainerFrame1`) | (−409, 796) to (−114, 1111) |

Each panel had its own reload cycle while the character was out of combat.
All three had a saved workspace position after the drag and after reopening.
The probe recorded no Lua or layout errors. Equipped bags were outside this run.

## CoA panel open and reopen with QA6 addon and QA5 Companion, 26 November 2026

CoA 3.3.5.12340 ran in ordinary Windowed mode with no saved panel placements.
An out-of-combat probe invoked the client's World Map, Character and all-bags
bindings. Each panel opened, closed, reopened at the same rectangle, and
closed again. The cycle ran on the 4000 × 2560 span and again after
**Restore Window** and a normal UI reload. Coordinates below are desktop
pixels measured from the top left of the primary display.

| Panel | Spanned, on the 2560 × 1440 Mainhand | Restored, inside the 1024 × 768 client |
| --- | --- | --- |
| World Map | (18, 16) to (931, 589) | (768, 323) to (1272, 694) |
| Character | (58, 137) to (941, 693) | (787, 411) to (1275, 772) |
| Backpack | (2240, 1034) to (2535, 1349) | (1615, 828) to (1778, 1032) |

The Character binding showed `AscensionCharacterFrame`. The character
had a 16-slot backpack and four empty bag-equipment slots. The completed
binding runs recorded no Lua or layout errors. The separate drag and reload
run above covers saved workspace positions.

## CoA Windowed (Fullscreen) with QA6 addon and QA5 Companion, 26 November 2026

On CoA 3.3.5.12340, a parked character began in a borderless window on the
2560 × 1440 primary. The 1440 × 2560 portrait workspace was on the left.
The character used Companion geometry. Auto-span was off and both
`gxWindow` and `gxMaximize` stayed at 1 throughout.

| In-game check | Measured result |
| --- | --- |
| **Span WoW Now** and a normal UI reload | Screenshot and native client measured 4000 × 2560. The world occupied exactly the primary. The player frame, minimap, action bar and first action button were inside it. The game's display API continued reporting 1024 × 768. |
| Pointer alignment | Four addon-owned targets recorded hover entry at the intended desktop positions, two on each physical display. |
| **Restore Window** and a normal UI reload | The screenshot returned to 2560 × 1440. Window handle, style, outer and client bounds, DPI and maximized state matched the in-world baseline. The world and all four sampled HUD frames returned to their original positions. |

The automatic observation was accepted only during the span. The probe had
no CoA confirmation command and recorded no Lua or layout errors. Both test
processes were closed and the prior display, addon and Companion settings
were restored. This run covered manual span, out-of-combat hover and Restore.

## CoA QA6 addon and QA5 Companion, 26 November 2026

Tested the packaged pair on Windows with CoA 3.3.5.12340 in ordinary
Windowed mode. Mainhand was the 2560 × 1440 primary with a 1440 × 2560
portrait display to its left. On the fresh game process the Companion
auto-spanned before character login. The first in-world UI load accepted
the native window sample after seven seconds, before the QA probe's optional
helper-loading diagnostic. CoA's own display API continued to report
1024 × 768. Offhand was enabled and used Companion geometry throughout.

| In-game check | Result |
| --- | --- |
| First login after auto-span | World filled the primary. Player frame, minimap, action bar and first action button were inside it. |
| Manual **Span WoW Now** followed by a normal UI reload | Game screenshot measured 4000 × 2560. World occupied desktop (0, 0) through (2560, 1440). All four sampled HUD frames were inside Mainhand. |
| **Restore Window** and a normal UI reload after each span | Both restores matched the launch window handle, style, outer rectangle, client rectangle and DPI. The 1024 × 768 world returned to desktop (768, 323), and the sampled HUD positions matched between restores. |

No CoA confirmation command was used. The probe recorded no Lua or layout
errors. Both test processes were closed and the prior display settings, addon
profiles and Companion preferences were restored.

## CoA QA5 packaged pair, 26 November 2026

The QA5 Companion automatically spanned CoA 3.3.5.12340 in ordinary Windowed
mode. The native drawable window changed from 1024 × 768 to 4000 × 2560.
SavedVariables showed that the first UI load preceded this span. The first
run therefore covered an already logged-in character.

The addon reads a sample at startup and a second sample from a load-on-demand
module after login. The Companion writes both files in order. A Lua fixture
checks that a stopped writer, an interrupted write, a different window, and
a changed layout or size cannot confirm the span. Stopping the actual
Companion left serial 58 on disk. A normal UI reload rejected it even while
the native window remained 4000 × 2560.

The first frame could consume the timer delay immediately after loading. On
a reload with serial 37 the helper loaded within 0.2 seconds and read the
same serial. In the diagnostic retest, waiting for six elapsed seconds on
the game clock produced serials 75 and 79. The world then occupied the
2560 × 1440 Mainhand. The QA6 addon includes that timer correction.

## CoA session detection prototype, 26 November 2026

A QA-only addon and window observer completed the ordinary Windowed workflow
on CoA 3.3.5.12340 with the QA4 Companion. The player used **Span WoW Now**,
a normal UI reload, **Restore Window**, and another UI reload. Offhand was
enabled before the test. No CoA confirmation command ran.

| Phase | WoW screenshot | World and HUD |
| --- | --- | --- |
| New game process with an old span record deliberately left on disk | 1024 × 768 | Rejected the old record and used the original decorated window |
| Span and reload | 4000 × 2560 | World filled the 2560 × 1440 primary. Player frame, minimap, action bar and first action button were inside it |
| Restore and reload | 1024 × 768 | Original window handle, style, outer and client bounds, world and measured HUD positions matched the baseline |

The prototype initialized a custom CVar default in the game process. On this
build, registering the same initial value twice made the default readable.
It survived UI reloads and was newly initialized in the next process. The
harness published a timestamped copy of its native window measurement only
when the tested client rectangle matched the display plan. The addon checked
the measurement against the current session start and layout generation.
Restore withdrew the measurement. The game still reported 1024 × 768 in all
three phases. No Lua or layout errors were recorded.

The observer and addon changes were isolated to the QA workspace. The
downloadable QA4 Companion and QA3 addon still behave as documented in the
ordinary Windowed control. Integration needs to handle an observer that
stops unexpectedly, ambiguous concurrent clients, clock changes, and an
auto-span that occurs before the addon first loads. Controls tested here
were a manual span, a normal Restore, and stale data at a fresh launch.

## CoA ordinary Windowed control, 26 November 2026

The release target is the familiar Retail workflow. Select the displays in the
Companion, use **Span WoW Now**, and reload in-game if the layout is new or
has changed. A CoA-specific command belongs in troubleshooting only when the
normal workflow cannot place the world and HUD.

CoA 3.3.5.12340, QA3 Companion and addon, one parked character with Offhand
enabled in the saved profile. No CoA confirmation command was used.
`gxWindow=1` and `gxMaximize=0` held throughout.

| Ordinary Windowed phase | WoW screenshot | Addon observation |
| --- | --- | --- |
| Before Span | 1024 × 768 | World filled the original decorated window |
| Span and normal UI reload | 4000 × 2560 | Physical size still 1024 × 768, topology mismatch. World filled the entire span and the minimap landed above the primary display |
| Restore and UI reload | 1024 × 768 | World and measured HUD returned to the baseline, with the original HWND, style and bounds |

Rendering and window restoration passed on this layout. Automatic placement
of the world and HUD failed. QA4 changes only the Companion notice for this
comparison. Ordinary Windowed showed the standard reload guidance. A separate
borderless launch showed the conditional CoA hint. Both updated Companion
Restore checks matched the captured window. QA4 Companion ZIP SHA-256
`971cc7116dd2365dae47554d75a3dd69132de37839b07ba1dd59ddc871e5bb6a`.
use it with the QA3 addon.

## 26 November 2026 CoA with Bartender4

The QA3 addon and Companion completed two manual span and Restore cycles out of
combat on CoA 3.3.5.12340 with Bartender4 `4.4.2-12-g94f3b58`. Offhand
recognized Bartender4 as the action-bar owner. Bar 1 kept its center anchor
on `UIParent`, its offsets and its local scale of 1. Its first button stayed
visible and retained its parent and anchor. [Publisher's Wrath build](https://www.curseforge.com/wow/addons/bartender4/files/439962)

| Phase | WoW screenshot | UIParent effective scale | First button center on desktop |
| --- | --- | --- | --- |
| Borderless baseline | 2560 × 1440 | 0.85 | (836, 1079) |
| Spanned, before confirmation | 4000 × 2560 | 0.85 | (-135, 804) |
| After `/offhand coaspan` | 4000 × 2560 | 0.39375 | (238, 461) |
| Restore and `/reload` | 2560 × 1440 | 0.85 | (836, 1079) |

Screenshot markers corroborated frame measurements within two pixels. A
second marker measured slot 12's anchor while the button itself stayed hidden.
Offhand's shared UI scaling changed the bar's apparent size and desktop
position. Restore and reload returned the first button to its starting size
and position, and the original window handle, bounds, style and DPI matched.
The confirmed and restored world both filled the primary. The probe recorded
no Lua or layout errors. Combat, action activation and other profiles remain
untested.

## 26 November 2026 CoA automatic spanning at launch

With the QA3 Companion already monitoring, the QA3 addon installed, and
**Auto-span WoW on launch** enabled with a 15-second delay, two fresh
`Ascension.exe` 3.3.5.12340 processes opened in Windowed (Fullscreen).
On both launches the Windows client area grew from (0, 0, 2560, 1440)
to (-1440, -1114, 4000, 2560), measured as left, top, width and height.
The first spanned samples arrived 17.6 and 17.5 seconds after the respective
borderless samples. The Companion generated a fresh topology for each
process, with the 2560 × 1440 primary as Mainhand.

On the first launch, **Restore Window** returned the original window handle,
style `0x94000000`, 96 DPI, and exact client and outer bounds. It stayed
restored through a further 18.3 seconds with auto-span enabled. The second
launch spanned independently and continued into the in-world test below.

| Second launch, QA3 addon and Companion | WoW screenshot | WorldFrame desktop bounds (left, top, right, bottom) |
| --- | --- | --- |
| Logged in with Offhand disabled in the saved profile | 4000 × 2560 | (-1440, -1114, 2560, 1446) |
| Confirmed the visible span with `/offhand coaspan` | 4000 × 2560 | (0, 0, 2560, 1440) |
| Clicked **Restore Window**, before reloading | 2560 × 1440 | (922, 627, 2560, 1437) |
| Reloaded the UI on the restored monitor | 2560 × 1440 | (0, 0, 2560, 1440) |

The topology was available at login. Confirmation enabled Offhand and placed
the player frame, minimap, action bar and first action button inside the
primary display. No preliminary reload was needed on this launch. Restore
returned the original window handle, borderless style, client and outer bounds
and DPI. The subsequent reload cleared the span confirmation and put all four
HUD elements back inside the primary. CoA reported 1024 × 768 in all phases.
Each frame sample was within half a second of the corresponding screenshot.
The probe recorded no Lua or layout errors.

## 26 November 2026 CoA shutdown and Forever recovery

The QA3 Companion checks the Windows game executable before opening SavedVariables
for Forever recovery. Directory names and the shared `Offhand_Forever.toc` cannot
identify the running product. The installed Forever `WowB.exe` reports
`1.60.1.70532` in its file version string and `160.1.7053.2` in its fixed
numeric fields. The writer uses the string and skips ambiguous installations.

| Client | Verification | Result |
| --- | --- | --- |
| CoA 3.3.5.12340 | Live process, packaged addon and Companion, synthetic SavedVariables, normal exit | The dashboard detected Ascension and logged the recovery skip after exit. The installed placeholder kept its SHA-256 and no backup or temporary file appeared. |
| CoA 3.3.5.12340 | Isolated copy of the game executable, same synthetic profile with QA2 and QA3 | QA2 generated a recovery file. QA3 preserved that file and its backup even after the profile changed. |
| Forever 1.60.1.70532 | Isolated copy of the installed executable and synthetic profile | QA3 wrote recovery once and recognized the snapshot as current on a second call. |
| Retail 12.1.5.70961 | Isolated copy of the installed executable and synthetic profile | QA3 skipped recovery and preserved the placeholder. |

Companion ZIP SHA-256 `65ead2f00d918cf2636a8825000c6f5c4420bbff81c52dd67a03174fcdaadd7b`.
Pair it with the QA3 addon ZIP, SHA-256 `ed95dea60d611b22c9aa6babb54a9dcc8010011d9570d4536262234ec310373b`.
The live shutdown check ran at the CoA login screen. The in-world layout and
Restore results below used the QA2 Companion.

## 26 November 2026 CoA cold restart after quitting while spanned

On Conquest 3.3.5.12340, QA2 exited normally with the 4000 × 2560 span
confirmed. The Companion stayed open with both automatic span options off.
The new game process loaded the same character profile and the previous
Companion topology file. Its bytes matched the file from the spanned session.

| Phase | Game screenshot | Addon and window state |
| --- | --- | --- |
| Before quit | 4000 × 2560 | Enabled, span confirmed, world and measured HUD on the 2560 × 1440 primary |
| First login after restart | 2560 × 1440 | Enabled, previous confirmation cleared, saved topology rejected, world and HUD on primary |
| Manual span, reload and `/offhand coaspan` | 4000 × 2560 | Topology ready, world and measured HUD back at their pre-quit positions |
| Restore and reload | 2560 × 1440 | Same window handle, borderless style, client and outer bounds as the new process at launch |

The probe also caught a QA2 layout error from the minimap drag setup calling
`EnableMouse` on Wrath border artwork. The screenshots and frame measurements
above are independent of the layout error.

QA3 changes the addon to register dragging only on objects that implement
mouse input, drag registration and script hooks. A fresh CoA process loaded
the saved test profile and topology with the QA3 addon and QA2 Companion.
At cold login, after manual span and after Restore, WoW identified
`MinimapBorderTop` as a texture with no `EnableMouse` method. The zone text
button and minimap cluster had drag hooks, and the texture had none. The probe
recorded no Lua or layout errors in this retest. The three game screenshots
measured 2560 × 1440, 4000 × 2560 and 2560 × 1440. All three world rectangles
covered the primary exactly, with player, minimap and action bar inside it.

At shutdown the QA2 Companion also generated `Core/ForeverState.lua` in the
CoA test installation. Its interface check excludes build 12340's interface
30300 from applying the embedded recovery data. The test installation was
archived outside the game and the original display settings restored.

## 26 November 2026 Conquest QA2 world, HUD and borderless Restore

Windows, `Ascension.exe` 3.3.5.12340, interface 30300. The test used a
2560 × 1440 primary at (0, 0) and a 1440 × 2560 portrait to its upper left.
WoW retained `gxWindow=1` and `gxMaximize=1`. A QA addon sampled actual frame
rectangles relative to UIParent. The test converted them to desktop pixels
using Windows client bounds and verified the output size in WoW screenshots.

| Final span result | Desktop bounds (left, top, right, bottom) |
| --- | --- |
| WorldFrame | 0, 0, 2560, 1440 |
| PlayerFrame | 25, 21, 381, 152 |
| Minimap | 2319, 29, 2534, 213 |
| MainMenuBar | 492, 1370, 2068, 1440 |
| First action button | 505, 1387, 560, 1435 |

WoW captured 4000 × 2560 after spanning. The addon reported the two monitor
rectangles after `/reload` and `/offhand coaspan`. The Wrath client returned
the string `Blizzard_EditMode` and reason `MISSING` when queried about that
addon. Recognizing this response let Offhand apply its existing legacy HUD
layout. All four test buttons received physical clicks and both displays
registered drag starts and stops in the final span.

Both Restore cycles returned the original HWND, style `0x94000000`, outer
and client bounds (0, 0, 2560, 1440) at 96 DPI. WoW captured 2560 × 1440.
The loaded HUD kept its spanned offsets until the player reloaded the UI.
After reload the world filled the primary, the minimap and action bar returned
to their baseline positions, and the visible player frame was on the primary.
The original borderless restore path applies when the saved window exactly
covered a still-connected monitor. Ordinary decorated restores retain their
existing behavior. [CoA test instructions](WOTLK-335A-TESTING.md#conquest-of-azerothcore-windows-qa-3)

QA2 addon ZIP SHA-256 `f80879638086a008baf39ada56d4d755b0247e8cfc890c604b783b77e5fe6071`.
QA2 Companion ZIP SHA-256 `e0903b314f38b1be52e9c12013f363b61710e5dbf14b732621e414fe5582b42c`.
The packaged executable and the addon's runtime files matched the tested bytes,
apart from the monitor bridge generated on the test machine.

## 26 November 2026 — Conquest with the official addon and Companion

QA1 Companion 2.1.9-beta.4 stayed at “Waiting for a WoW window” while
Conquest 3.3.5.12340 was in-world. The packaged build requires
`GxWindowClass`. Windows reported one visible `GxWindowClassD3d` for
`Ascension.exe`. A local Companion build accepting both exact names found the
same game window and identified the installed QA1 addon 2.1.5-beta.42.
The rebuilt executable SHA-256 was
`7ba99feda587c7d7d7425c82eadc95e2eba8e2879dba757fd1e127283368c220`.

The character stayed parked with `gxWindow=1` and `gxMaximize=1`. The
landscape primary measured 2560 × 1440 and the left portrait 1440 × 2560.

| Check | Observed in the running client |
| --- | --- |
| Render | The game screenshot grew from 2560 × 1440 to 4000 × 2560 after **Span WoW Now**, and retained that size across UI reloads. Windows reported the same client dimensions. |
| Pointer | All four colored buttons aligned in the game screenshot and on the physical displays. WoW recorded two clicks per monitor and a drag start and stop on each. Both dragged buttons visibly moved to their release locations. |
| World and HUD | The bridge contained the correct monitor rectangles. After enabling Offhand and reloading, its legacy size API still reported 1024 × 768. Both UIParent and the screen APIs measured 1204.7059 × 903.5293 UI units (4:3). The addon reported `MISMATCH`. WorldFrame filled the span, the first action button landed on the portrait display, and the minimap landed above the primary in an area with no display. |
| Restore | The game returned to the primary. **Restore Window** produced a framed 2544 × 1353 client and game screenshot at (8, 31). The original borderless client was 2560 × 1440 at (0, 0). The Companion restore code adds caption and resize styles and fits the outer window to the working area. |

The client and Companion exited normally. The temporary addons were archived
outside the client, and the original display settings and Companion preferences
were restored. This session covered physical input on QA buttons. Combat,
protected HUD interaction and full setup remain open.

## 26 November 2026 — Conquest contributor span in Windowed (Fullscreen)

In-world Conquest of AzerothCore client `Ascension.exe`, build `12340`,
interface `30300`, contributor addon Beta 36 and its one-shot PowerShell
span helper. Primary display 2560 × 1440, left portrait 1440 × 2560, combined
Windows client area 4000 × 2560 at (−1440, −1114). The first game screenshot
was 2560 × 1440. The official QA Companion was closed.

| Action | In-game `gxWindow` / `gxMaximize` | In-game `gxResolution` | WoW screenshot after span | Stationary cursor hover |
| --- | --- | --- | --- | --- |
| Apply the helper alone | 1 / 1 | 1024x768 | 4000 × 2560 twice | 4/4 targets, 24/24 samples |
| Request 4000x2560 while keeping maximize, restart graphics, then apply the helper | 1 / 1 | 4000x2560 | 4000 × 2560 | 4/4 targets, 23/23 samples |
| Run the contributor's actual `/offhand res 4000x2560`, then apply the helper | 1 / 0 | 4000x2560 | 4000 × 2560 twice | 4/4 targets, 24/24 samples |

The style-only run retained the full-screen windowed flags throughout the
cursor checks. Each test marker appeared in both the game screenshot and at
its expected desktop position. WoW registered the correct marker under the
cursor at two positions on each display. The legacy resolution CVar still
read 1024x768 during the first successful span. After the contributor command,
the game produced a 1600 × 1200 screenshot before the helper spanned it again.
Graphics restarts replaced the window handle within the same Conquest process.
Restore returned each window to its pre-span size. The game closed normally,
the original display settings were restored, and the two test addons were removed.

This establishes contributor-helper rendering and hover on this Conquest build.
The official-pair follow-up above covers clicks, drags, viewport and HUD placement.

## 26 November 2026 — Retail resolution request with the contributor span

On Retail `12.1.5.70961`, the supplied `/offhand res` implementation in
`Core/Init.lua` explicitly requests `gxMaximize=0`. A temporary probe
alongside official Offhand `2.1.5-beta.42` exercised the resolution writes
supported by this client. The legacy `gxResolution` lookup returned no value.
The same one-shot contributor helper, character, displays and 100% render
scale were used throughout. The Companion was closed.

| Test | In-game mode after span | Windows client area | WoW screenshot and physical screen size | Hover |
| --- | --- | --- | --- | --- |
| Launch with `gxFullscreenResolution=4000x2560`, then span | Fullscreen (Windowed), `gxMaximize=1` | 4000 × 2560 | 2560 × 1440 | Unmeasured |
| Also set `gxWindowedResolution=4000x2560` in game, retain maximize, call `RestartGx()`, then span | Fullscreen (Windowed), `gxMaximize=1` | 4000 × 2560 | 2560 × 1440 in both captures | 4/4 |
| Apply the contributor's maximize-off setting, restart graphics, then span | Windowed, `gxMaximize=0` | 4000 × 2560 | 4000 × 2560 in both captures | 4/4 |

Both resolution CVars read back `4000x2560` in both runtime comparisons.
Before the external span, the Windowed control rendered at 2114 × 1353.
Each cursor check sampled two stationary targets per display. All 24 stable
hover samples per mode matched the intended target. Keep ordinary Windowed
as the supported setup on this Retail build. The Conquest results above are specific to build 12340.

## 26 November 2026 — Contributor window styles on Retail

Retail `12.1.5.70961` launched in Fullscreen (Windowed) on the 2560 × 1440
primary, with official Offhand `2.1.5-beta.42` and a temporary cursor probe.
The contributor's `Offhand-Span.ps1` supplied the one-shot window operation.
The harness scoped window selection to the Retail process and kept its restore
file in the test directory. The style masks and resize sequence were identical
to the supplied script (original SHA-256
`e11166c16f4864ced61eccb0e2d311cded13b5e1b3c5a7925ce1a839023b2e7d`).
The Companion, watcher and contributor's separate in-game resolution command
were inactive for this test.

| Measurement | Before span | After contributor span |
| --- | --- | --- |
| Windows client area | 2560 × 1440 | 4000 × 2560 at (−1440, −1114) |
| WoW screenshot | 2560 × 1440 | 2560 × 1440 in both captures, 16 seconds apart |
| WoW physical screen size reported to Lua | 2560 × 1440 | 2560 × 1440 |
| In-game `gxMaximize` | 1 | 1 |

Cursor alignment passed at four stationary test points. Each colored marker
appeared at its intended physical desktop coordinates, Windows reported the
pointer at its center, and WoW's frame hover test identified the same marker
in every stable sample. The portrait positions were (−720, −474) and
(−480, 755). The primary positions were (1280, 729) and (1920, 1036).
Clicks, dragging and relative camera input were outside this check.

The helper stretched the primary-sized game image across the combined displays.
Its Restore action returned the original maximized 2560 × 1440 window.
Retail then closed normally. The original addon, saved addon data and display
settings were restored and verified, and the temporary cursor probe was removed.

## 25 November 2026 — Retail Windowed and Fullscreen (Windowed)

In-world comparison on Windows, Retail `12.1.5.70961`, official addon
`2.1.5-beta.42` and portable Companion `2.1.9-beta.4`. The same character,
monitors, 100% render scale and **Span WoW Now** action were used in both modes.
The 2560 × 1440 primary was Mainhand. The 1440 × 2560 portrait display was
to its left and above it. Their bounding rectangle was 4000 × 2560 at
desktop coordinates (−1440, −1114).

| Retail Graphics setting | Windows client area after Span | WoW Graphics render size | WoW screenshot size |
| --- | --- | --- | --- |
| Windowed | 4000 × 2560 | 4000 × 2560 | 4000 × 2560 |
| Fullscreen (Windowed) | 4000 × 2560 | 2130 × 1392 | 2130 × 1392 |

In Windowed, the game image showed the world on Mainhand and addon panels on
the portrait display. Restore returned the original client area of 2114 × 1353
at (223, 31) on both attempts.

In Fullscreen (Windowed), Retail initially occupied the 2560 × 1440 primary.
The game still showed that mode after Span. Closing Graphics returned the native
window to the primary monitor. A second span with Graphics closed, followed by
`/reload`, produced another 2130 × 1392 game screenshot while Windows still
reported 4000 × 2560. Exiting Companion left those native bounds in place.
Restore from the relaunched Companion produced a bordered 1920 × 1080 outer
window while Retail's Graphics menu still showed Fullscreen (Windowed).

Keep ordinary Windowed as the supported Retail setup. For future prototypes,
compare the game-rendered size with the target bounds as well as checking the
in-game mode. This run covered the official Companion on one Retail build and
monitor arrangement. Contributor code, other clients and exclusive fullscreen
require separate evidence.

## 3 November: fullscreen taskbar prototype 6

Exact Prototype 6 (`2.1.3-beta.1`, file/manifest `2.1.3.2`, source `4a27ed0`)
passed a Retail `12.1.5.70688` native-window check at character selection using
the user's partial portrait workspace. Both taskbar sample positions hit WoW
after Span and Companion exit; both hit Shell taskbars after restarted-Companion
Restore. Bounds/style/clipping matched the plan. No world entry occurred.
All 18 backups were restored; both test apps closed; error records unchanged.
This does not transfer Prototype 5's in-world/client evidence to the new binary.
See [taskbar QA](CUSTOM-WORKSPACE-REGIONS-TASKBAR.md) for exact scope and hashes.

## 2 November: save-validation prototype 5

The exact unpublished prototype 5 package passed targeted Retail `12.1.5.70688`
testing with unchanged installed addon `2.1.2-beta.24`: two-monitor custom apply
and reload persistence, single-monitor replacement Save through the new display
validation guard, manual apply without an intervening Restore, a matching fresh
single-monitor viewport diagnostic after reload, and exact original native
Restore. Both test apps exited normally; nine original files were restored and
hash-verified. BugGrabber recorded no new errors. Physical hotplug, mixed DPI,
Fresh HUD creation, protected actions and other exact-artifact clients remained
pending at that point; the bounded HUD follow-up below adds regeneration evidence.
See [the prototype record](CUSTOM-WORKSPACE-REGIONS-PROTOTYPE.md).

A later same-artifact Retail run passed prepared legacy-row HUD regeneration
(47 systems), reload persistence, Character/bags/spellbook placement, default-map
AUTO fit with OpenMap temporarily disabled, automatic Modern HUD selection after
Restore, and a fresh full-client viewport match. Fresh row creation was refused
at the existing five-layout cap. The external OpenMap layout remained oversized
when its owner was enabled. All five original Edit Mode rows were restored and
resampled after reload; 18 original files were restored and hash-verified, and
all 13 historical BugGrabber records were unchanged. Actual setup-button input,
custom-area panel dragging, protected actions and warning-free ordinary-window
reconciliation remain open. The installed addon differs from the worktree;
see [Retail HUD QA](CUSTOM-WORKSPACE-REGIONS-RETAIL-HUD-QA.md) for exact provenance.

The subsequent [Retail lifecycle QA](CUSTOM-WORKSPACE-REGIONS-RETAIL-LIFECYCLE-QA.md)
adds exact Prototype 5 Companion/client cold restart, manual apply and Character
reopen persistence. Right-edge/left-game geometry and apply/normal Restore from
maximized/minimized ordinary windows passed. The actual setup button safely
refused creation at the cap and all five rows plus active preset remained equal.
Two Character title drags did not move the panel; dragging remains unresolved.
No new captured errors were found, all 18 originals were restored and both apps
closed. Already-applied-span show-state changes, failure injection and combat
remain unverified. Manual Restore intentionally requests normal placement.

An exact prototype 5 Anniversary `2.5.6.70577` attempt passed native two-monitor
custom apply and exact native Restore. Another player attacked the selected
character after world entry, so the run ended before diagnostics/reload. It is a
partial result with no combat-safety claim. Both apps closed normally; fourteen
original files were restored and hash-verified. Error stores were unchanged but
disabled. That attempt's safe-character staging gap was resolved by a subsequent
user-authorized level-1 run.

The same exact prototype 5 then passed Anniversary apply, a matching initial
diagnostic, reload with retained native clipping and Character panel placement,
a separately captured fresh post-reload viewport diagnostic, and exact native
Restore on Stackonme, level-1 Paladin in Coldridge Valley. BugGrabber/BugSack were
temporarily enabled for this character; the store changed only by its session
counter and contained no new errors. Both apps exited normally; 18 original files
and two original profile absences were restored, including addon selection.
Broader release limitations above remain open.

## 2 November: layout chooser prototype 4 revision 2

The exact unpublished revision 2 package passed a targeted Retail `12.1.5.70688`
workflow: saved-mode keyboard selection, revised secondary-offset Save, manual
Span to `(-930,-200) 3490x1640`, matching schema 1 viewport diagnostic, native
clipping and Character panel persistence through reload, and exact native Restore.
Both test apps closed normally; nine original files were restored and
hash-verified. BugGrabber recorded no new errors. A pre-Span network disconnect
was excluded per user instruction; a normal launcher retry completed the run.
Broader exact-artifact acceptance remains pending. See
[the prototype record](CUSTOM-WORKSPACE-REGIONS-PROTOTYPE.md).

## 2 November: two-monitor partial workspace prototype 3

The exact unpublished prototype 3 package passed targeted Retail `12.1.5.70688`
testing with installed addon `2.1.2-beta.24`: a full 2560x1440 game monitor and a
freely positioned 782x1290 workspace on an offset portrait monitor. Evidence
covers native apply and complex clipping, schema 1 `READY`/`MATCH`, matching
WorldFrame before and after UI reload, Character panel placement, exact native
Restore, and no fresh BugGrabber records. Both test apps closed normally; nine
original files were restored and hash-verified. A subsequent Retail cold restart
passed saved-plan loading, manual-only apply, actual native clipping point checks,
Character panel restoration, viewport matching and exact Restore, with the same
cleanup and no fresh BugGrabber records.

A targeted Anniversary `2.5.6.70577` run with unchanged installed
`2.1.2-beta.24-tbc-test.11` passed apply, a matching pre-reload viewport diagnostic,
Character panel reload persistence, retained native clipping and exact native
Restore. Fourteen originals were restored and hash-verified. Its error stores
were unchanged but BugGrabber/BugSack were disabled, so no fresh runtime error
audit is claimed. Mixed-DPI, live hotplug, HUD generation, protected actions and
other clients remain outside this new mode's live acceptance.
See [the prototype record](CUSTOM-WORKSPACE-REGIONS-PROTOTYPE.md).

## 2 November: custom workspace prototype

The separate custom-region prototype 1 passed its initial Retail workflow and a
targeted Anniversary `2.5.6.70577` run with the unchanged installed
`2.1.2-beta.24-tbc-test.11` addon. Anniversary evidence covers custom native apply,
direct schema 1 viewport matching, Character-panel drag and reload persistence,
and exact native Restore. Fourteen original files were restored and hash-checked.
No native HUD regeneration, protected actions or fresh error-store audit was
performed. See [the prototype record](CUSTOM-WORKSPACE-REGIONS-PROTOTYPE.md) for
the exact artifact, geometry, cleanup and remaining limits. This does not promote
the ordinary release candidate or accept all supported clients.

## 2 November: revision 4 Retail follow-up

The changed restore path passed connected normal restore and two consecutive
VSync recoveries on Retail `12.1.5.70688`. A server disconnect was logged about
84 seconds before final Restore, ruling out that call as its trigger. The user
reports poor Starlink connectivity and asked to ignore these disconnects, so
they are excluded from acceptance blockers. The cause was not independently
proven. See [the revision 4 record](COMPANION-RC4-RETAIL-LIVE-20261102.md).
Broader release acceptance remains partial; original settings were restored.

A later revision 4 character-selection run passed successful Restore from native
minimized and maximized ordinary windows, retaining remembered original bounds,
client dimensions and style. Native readbacks and cleanup are recorded in the
same live record. This accepts that specific successful native path; in-world
show-state behavior, clipped-span minimization and actual failure rollback remain
open.

## 2 November: combined revision 3 Retail result

The same rc3 executable passed manual span, two consecutive VSync reset recoveries
and Restore priority on Retail `12.1.5.70688`. Original settings were restored and
both test processes closed. See [the Retail live record](COMPANION-RC3-RETAIL-LIVE-20261102.md)
for hashes, timing, evidence limits and remaining cases. This is targeted native
window acceptance, not full addon layout, persistence or taint acceptance.

A follow-up spanned `/reload` completed and saved a matching viewport diagnostic.
The existing FancyZones manual-canvas profile supplied geometry in that run.
A later temporary selection of Companion through Window Setup confirmed direct
schema 1 consumption and a matching viewport after cold relaunch. Direct-mode
reload was interrupted by an unexplained disconnect; full layout and lifecycle
acceptance remain open. The original profile was restored exactly.

## 1 November: combined revision 3 Anniversary result

The exact `2.1.3-beta.1` rc3 executable passed targeted native recovery and control
testing on Anniversary `2.5.6.70577`: initial manual span, two consecutive VSync
recoveries, Restore priority, Pause/Resume cancellation, manual re-arm and delayed
auto-span on a fresh process. Companion restart adoption was observed separately.
See [the live record](COMPANION-RC3-ANNIVERSARY-LIVE-20261101.md) for exact hashes,
installed addon version, event times, cleanup and untested gates. This does not
promote the artifact or imply cross-client, addon persistence or taint acceptance.
The table and older results below remain historical evidence for their named builds.

Updated 25 October 2026. Forever is the priority for the user's planned
4 November release. This date is a project milestone supplied by the user.

One public Companion should handle all supported clients, with explicit client
capabilities and recovery eligibility. Separate test executables isolate evidence;
they are not the intended distribution model. Executable names alone do not
identify client family. Addon manifests shipped together do not identify the
running client either.

| Client | Existing discovery | New graphics-reset recovery evidence | Rebuild gate |
| --- | --- | --- | --- |
| Forever | Installed `_forever_/Wow.exe`, file version 1.60.1.70532 | Test 5 prepared, live pending | Highest priority: baseline, graphics apply, cancellation and cold-start persistence on current build; repeat on final November 4 build |
| Retail | Installed `_retail_/Wow.exe`, file version 12.1.5.70575 | Test 4 recovery, re-arm and control checks user-confirmed on offset portrait setup | Recheck unified artifact and startup ownership |
| Classic Anniversary | Installed `_anniversary_/WowClassic.exe`, file version 2.5.6.70006 | Test 3 repeated recovery and control checks user-confirmed on offset portrait setup | Recheck unified artifact |
| Classic Era | Installed `_classic_era_/WowClassic.exe`, file version 1.15.9.70003 | Classic candidate scope covered by automated tests; live sequence pending | Run full recovery/control sequence, do not inherit Anniversary acceptance |
| Other current/progression Classic | Discovery recognizes `WowClassic`; `_classic_` is outside current recovery test scopes | Live pending; no installed `_classic_` executable found in this audit | Identify actual build and installation; verify existing span/restore and captured reset signature before opting in |
| PTR/beta/test clients | Known process names include WowT, WowB, WowClassicT and WowClassicB | Excluded from all current recovery test scopes | Explicit build-specific opt-in; no inherited production acceptance |
| Original Wrath 3.3.5a/custom legacy installs | Generic known process discovery may find Wow; addon manifest is experimental | Not covered | Preserve existing manual span/restore where available; no new automatic recovery claim |
| Conquest of AzerothCore, Windows | QA3 Companion and QA3 addon, build 12340. | QA2 verified manual span and restart after quitting spanned. QA3 verified cold-login minimap setup, shutdown, automatic launch spanning, confirmed world and HUD placement, borderless Restore, and Bartender4 bar 1 ownership out of combat. | Shared UI scaling shifts Bartender4 on screen. Combat and other third-party HUDs remain open. |
| Unknown/renamed installations | Existing process/path resolution and addon protocol checks | Not classified by exact test folder scopes | Keep recovery ineligible until reliable identity evidence exists; report actionable status rather than silently guessing |

File versions above are local executable metadata, not live GetBuildInfo results.

The Conquest QA 1 addon ZIP SHA-256 is `f7e20d21037b108b62cfff9957d757fe0ded5f4e699b93468a3572149ebe14de`.
The paired Windows Companion ZIP SHA-256 is `9ca03348a3aca87d171e5f37f7d6481f69642a5832e60e629171c9b0059a0ce0` and its executable SHA-256 is `1e625b1d997db3f083decc4a60c72c37e1043d6dfc06860e1c7b1f025172d138`.

Scope tests currently require exact installation-folder names. A unified public
resolver must also consider executable/build evidence for renamed or custom
installations; it must not infer Forever from a nearby `Offhand_Forever.toc`,
because every addon package contains that manifest.

## Shared mechanism versus client-specific responsibilities

- Native window geometry, DPI/display identities, borderless style, clipping,
  bounded reset recognition, cooldown and manual cancellation can share policy.
- Client identification, eligibility and any graphics reset signatures need
  explicit evidence. A different signature must not trigger a blind resize loop.
- Forever's protected Edit Mode and persistence recovery are separate from native
  span repair. No new input automation, renderer hooks or process-memory access.
- Forever bridge generation remains stopped-process only. Test normal persistence
  first on each new build; do not claim final-client bridge necessity from old
  builds. Preserve existing bridges and SavedVariables throughout testing.
- The public build must support existing manual span/restore on eligible addon
  installs even when automatic reset recovery is not yet eligible for that client.
  Client-specific test executables deliberately restrict spanning for isolation.
- Launch auto-span and inherited spans need their own arming design and tests.
  The test candidates disable launch auto-span and require manual span from a
  smaller window. Do not silently weaken ownership checks to cover startup.
- Multi-client ambiguity needs explicit selection or a clear single-client
  requirement. Never recover a different process because the earlier one exited.

## Required live matrix

For each production family, record actual client build, addon/candidate hash,
display geometry/scaling and fresh errors. Test Windowed baseline, manual span,
GUI VSync change once, stable automatic recovery where the signature matches,
second recovery without manual span, cooldown cancellation, Pause/Resume,
Restore Window remaining restored, Options/menu usability and normal shutdown.
Also check minimized/maximized state, display loss/reconnect, HWND/process
replacement, multiple clients, reload and cold launch. Rate-limit/failure guards
remain automated-only unless explicitly exercised safely.

Forever release gate adds protected HUD layout creation, Edit Mode interaction,
per-character recovery, login/character-selection behavior, and persistence with
and without the existing optional recovery bridge. Windows desktop evidence does
not establish Wine support; preserve Wine behavior and test its matching prefix
separately if included in the release.

The original tester's hang and excessive addon errors remain a separate defect.

### 2026-10-25: Companion work consolidated in planning; Forever testing deferred

User requests Forever live testing wait until the November 4 release and treats
this recovery work plus the experimental work in Investigate v21 Forever Beta
issue as one ongoing Companion build. Shared record: docs/COMPANION-ONGOING-BUILD.md
in D:/Tools/Code/Offhand. Separate worktrees and accepted artifacts are preserved;
no source merge or publication implied. Reconcile the graininess resize mitigation
with the recovery candidate's deliberate omission of that handshake before making
one final candidate. Other work may proceed meanwhile. No automation scheduled.
