# Fresh setup and frame timing on Forever 1.60.1.71542

## Method

The physical display pair was two landscape 2560 × 1440 monitors. Companion 2.1.9-beta.9 placed Mainhand on the right. Windowed, maximized and spanned client areas were 2530 × 1353, 2560 × 1369 and 5120 × 1440. The desktop frame and title bar are outside the measurement. See [the original default comparisons](DEFAULT-HUD-LIVE.md) and [Blizzard Modern](MODERN-PRESET-LIVE.md) for the reference sources.

The temporary observer ran on Moonweaver outside combat. Each fresh run started with empty Offhand account and character variables and an empty Companion recovery file. Vendor settings came from the saved reset defaults or a previously configured profile. Existing native layouts were left available. The test used the real welcome guide, Companion display confirmation, wizard and provider actions, with QA keys driving the controls. Calibration used the detected topology. The observer logged Blizzard Edit Mode and the suite's own handles separately from normal play. The test also recorded the secure DPP Dispel header separately from its Move Frames outline. Private observations are under %LOCALAPPDATA%/OffhandQA/fresh-1219. They include account data and stay outside the package.

## Timing diagnosis

The observer counted rendered frames, the largest OnUpdate interval per approximately one-second bucket, display events and DPP layout notifications. A long frame can fill a whole bucket. Initial world entry and UI reloads have separate loading gaps. Window switching also changes the foreground FPS cap. These are individual measurements, not statistical upper bounds.

* In `control`, DPP with the Offhand addon disabled still paused for 668 ms on span and 464 ms on restore. The Companion window transition and the game's own resize work are part of this control.
* In `dpp40`, the first calibration confirmation had 3821 and 4664 ms intervals. Restore had consecutive 3956 and 4305 ms intervals. Sample 47 recorded a recent average of 64.99 ms for DPP and about 0.8 ms for Offhand. DPP's diagnostic log reported D8-06 for chat and the main action bar. A settled reading of 60 FPS missed the problem.
* DPP reads chat in full-window coordinates while solving for its unshifted action bar. Its 0.8.5 Layout/Zones.lua searches for alternate scales if the layout is tight. A separate Lua replay changing only chat x from 1 to 2134.3 increased the solver count from 6 to 187. The first attempt to release the clamp over one frame still caused repeated solves and invalidated the import preview (`dpp41bad`). In the diagnostic run `dpp41diag`, switching off only the live chat adjustment restored responsive import and reduced the worst restore interval to 583 ms. This diagnostic variant was removed.
* In `switch41`, disabling DaylightUI with its generated single-display account layout active left the experience bar near the top. The recovery prompt correctly identified the disabled provider and offered Modern. Accepting changed the active layout from 8 to 1. The test retired only the temporary copies, retaining the five earlier native layouts.


## DPP 0.8.5

On candidate 42, chat waits until DPP's holder has settled for 400 ms and two frames. During this interval the provider can read the unshifted chat rectangle. The rest of the HUD refreshes independently. Only the original registered row or column anchor qualifies for Dispel. Healer's raid-relative placement and manually moved anchors remain provider-owned.

In `dpp42`, the fresh guide entered Companion confirmation and created character row 9. After the native reload, the reviewed import created Offhand HUD from the reset character's Centered profile. Repeating calibration with the existing copy reported 14 of 14 mapped frames fit and retained the same native row. The last DPP log contained zero D8-06 warnings.

| Measured action | Before, candidate 40 | After, candidate 42 |
| --- | ---: | ---: |
| First Companion confirmation | 3821 and 4664 ms | 270 ms peak |
| Create HUD | 3362 ms | 360 ms peak |
| Profile import | 2576 ms | 361 ms peak |
| Restore | 3956 and 4305 ms | 573 ms peak |

Action peaks use buckets starting between one second before and 2.5 seconds after the observer's click timestamp. For the first confirmation the table also shows the consecutive long frame that followed the 3821 ms stall. Restore uses the display-change buckets. Candidate 42 returned to 60 FPS, and retained two DPP layout events from the reloaded state through the editor checks. Loading the world and reloading the UI can still take seconds.

In the spanned editor sample 28 the secure header and the Dispel mover were both at physical x=3270, y=170, or 710 pixels from Mainhand's left edge. Without Offhand the header stayed at absolute x=710. The same header measured 667,160 on the original window, 675,162 maximized and 667,160 after restore. The 54 spanned handles matched the scaled single-screen reference within approximately four pixels, and all 54 restored handles within three. The initial uncalibrated view, the synchronous import callback and the settling period are distinct from the final display. DPP reset the header to x=710 within the import call before the next projection. Chat could still be on the left at the first post-load observation and was on Mainhand at the 12-second observation, both editors and after exiting. This is a limitation during transitions.

## EllesmereUI

The reset profile run on candidate 40 (`eui40`) went through preview, provider submission and activation of a new Offhand HUD. Repeating setup offered another import despite that active copy. Candidate 42 recognizes an aligned Forever Classic copy. In `eui42` the wizard began with fresh Offhand state and an existing named vendor profile. It created the native row, reloaded and showed **23 / 23 · Already fits on Mainhand**. Finish followed by another reload preserved the active profile and row 9. No second vendor import was needed.

All 30 comparable Unlock handles were visible on Mainhand and again after returning to Modern on one display. Some bars shifted or changed width by up to five physical pixels. The spanned cooldown buff handle was nine pixels narrower. This is not a pixel-perfect match. The restored Blizzard editor's offscreen counter included CompactRaidFrameManager at its stock collapsed x offset of −200 UI units, identical to the unmodified reference. It was absent from the normal-play warning count.

## DaylightUI 3.0.2

Candidate 41 created an unnecessary Blizzard character layout before offering the suite's own account layout. In `day42`, step 5 of the fresh guide used the DaylightUI bridge directly. It created just one account row, changing the count from five to six. The selected native ID was 7. After reload the running profile was DPS/Tank Offhand 3. Recalibration kept the same six rows. The original DPS/Tank profile and the existing copies were left available. Returning to one display created DPS/Tank Offhand 4 at ID 8.

This first restore showed two competing prompts. Offhand's delayed mismatch check offered Modern over the DaylightUI reload button. Candidate 43 checks the recorded account layout and active suite ownership before offering Modern. In `day43` only DaylightUI offered its existing single-display profile. Clicking Apply and reload switched to it successfully. The reverse wizard switch reused ID 7 but the simulated wizard click did not reload. A second Apply prompt reappeared while DaylightUI's cached current profile was still ID 8. A manual UI reload confirmed ID 7. The final change gives a verified switch to a different existing profile its own Reload UI confirmation and suppresses that repeated offer.

In `day46` the actual reload confirmation for the previously created span appeared once, without the old Apply offer. The guarded QA key invoked its Reload UI button. After loading, ID 7 remained selected in both editors. Returning to one display showed only DaylightUI's offer. A direct mouse click switched to the existing ID 8 and reloaded. All seven native rows were retained throughout. There were 53 comparable Unlock handles within three pixels on both displays. The intermittent extra `qol.welcome` handle was missing on span. Its actual welcome line at x = 3612 and the separate welcome window at x = 3480 were both on Mainhand. The spanned player handle started at x = 3479.

The observed DaylightUI restore resize bucket peaked at 340 ms. The subsequent explicit UI reload had a 3900 ms world-entry bucket. Reloading a profile still incurs that loading cost. The timing observer cannot separate driver, client, and addon startup time within a bucket.

## Blizzard Modern

In `bliz46` the two temporary DaylightUI account rows were still present when the fresh Offhand guide loaded. DaylightUI was disabled and there was no saved Offhand ownership information. The active foreign row placed the XP bar near the top. Modern was explicitly selected as the starting point and the two temporary exports were checked and retired before calibration. The inactive-provider recovery in `switch41` needs retained data. A fresh install cannot identify an arbitrary imported layout from its name alone.

The maximized guide started on Modern with the original five native rows. On the span the guide used the Companion display confirmation and created one new character row. After reload, the second guide pass reused ID 9. All six layout exports were identical across the second pass and reload. The user's damage meter was disabled at entry. To check the visible meter in the supplied reference, the observer enabled that one setting temporarily, then restored it to 0 and reloaded before closing WoW.

| Edit Mode sample | Client | Player x | Meter x | Bar 2 and 3 bottom | Main bar x |
| --- | --- | ---: | ---: | ---: | ---: |
| 22, fresh | 5120 × 1440 | 3202 | 2560 | 105.6 | 3119 |
| 32, saved and reloaded | 5120 × 1440 | 3202 | 2560 | 105.6 | 3119 |
| 37, Use Modern and maximize | 2560 × 1369 | 673 | 0 | 100.4 | 594 |

All three samples matched 48 frame rectangles and 43 selection rectangles within two physical pixels and all nine font sizes and scale readings within 0.01. The maximized comparison used the unmodified Blizzard reference. The span comparison used the previously measured and validated Modern projection in run 24 sample 28 at the same 64% effective scale. The generic bounds counter flagged the bottom edges of both decorative gryphons and, on single screen in Edit Mode, the collapsed raid manager. These match the reference. The test measured the HUD separately from the movable Edit Mode panel and Windows window controls.

## Configuration coverage

High confidence for settled defaults on the tested pair with right-hand Mainhand, automatic UI scale and keyboard/mouse. Existing profiles here mean specific, supported provider defaults and the generated copies. These checks do not establish compatibility with arbitrary hand-edited profiles.

The serialized Modern simulation also covers two 1920 × 1080 displays at 64%, 1920-wide Offhand with 2560 × 1440 Mainhand at 80%, 2560-wide Offhand with 3840 × 2160 Mainhand at 75%, and 1920-wide Offhand with 3440 × 1440 Mainhand at 90%. These checks exercise saved anchors. They do not run the vendors' layout engines on those monitors. Generic viewport tests exercise both sides, stacks, portrait displays and differing heights. The Modern-specific calibration is restricted to a full-height right-hand Mainhand. Other arrangements still depend on the general placement logic. They need their own physical editor comparisons before any accuracy claim.

Alternative suite presets, controller, combat, third displays, mixed DPI and native game performance on other GPUs remain outside this pass. Final release validation still needs the backpack and workspace restart runs. The installation uses OpenMap 0.8.19.1 while the older restart receipt used 0.8.19.2.

## Build and cleanup

Candidate 42 supplied the fresh DPP, existing EllesmereUI and fresh DaylightUI observations. The new EllesmereUI import was on 40. Candidates 43 through 46 changed DaylightUI recovery and reload confirmation. The final popup uses a dedicated opt-in so other prompts keep their existing click behavior. Candidate 46 was tested live for the saved DaylightUI transition and fresh and repeat Blizzard setup. The earlier DPP and EllesmereUI timings and placement results are carried as separate observations.

The installed QA build is Offhand 2.1.5-beta.53 `hud-recovery-46`. ZIP SHA-256 is `01D4E5E176891D7BF8EC37D218AFC9880ABD28FEF8A4711CC93EB19B86CADCB2`. The installed check and package comparison passed. The 287 Lua suites, 18 compatibility checker tests and four audit tests passed. This is a private QA candidate.

WoW was closed normally. The temporary observer and its saved variables were removed from the client. The five original native exports matched by name and serialized content. Both native layout cache files matched the originals. The saved settings, including DPP and Offhand enabled, the original Companion recovery data and the game window configuration, were restored from the session backup and compared by hash.
