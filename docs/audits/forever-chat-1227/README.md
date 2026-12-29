# Chattynator and single-display checks

Forever 1.60.1.71619, Companion 2.1.9-beta.9, working tree marked beta.49, Chattynator 250. A temporary addon sampled frames once per second outside combat. The crops show physical dimensions, UIParent scale, Offhand status, Edit Mode index, backup name and export length. Chat bounds are UI units. The test addon repositioned DeSync into view without resizing it.

## Existing profile

1. [Starting state](before.jpg) at 2544 × 716 showed layout 7 and the primary chat window anchored to BOTTOM with offsets −270.7 and 16.8. Its horizontal bounds of 844–1344 crossed the center of the action bars.
2. A test button invoked the character-specific DisableAddOn and SaveAddOns APIs. [Before reload](disabled.jpg), Edit Mode had switched to Modern and the main chat anchor to BOTTOMLEFT at 8, 40.
3. A separate ReloadUI left [Offhand unloaded](unloaded.jpg). Chat occupied 8–508, [clear of the action bars](clearance.jpg). [Re-enabling and reloading](reenabled.jpg) retained that position until the next span.
4. The [single-display split](split.jpg) restored the prior chat anchor. After Restore Window, the [profile toggle](toggle.jpg) returned chat to 8, 40 again.

## Single display

The Companion split one physical 2560 × 1440 screen into two 1280 × 1440 regions with the game on the right. The previous two-display topology was still loaded immediately after changing displays. DeSync read 5.5 during that transition. After the requested reload the client reported UIParent scale 0.434. [Latency](latency.jpg) read 10, [map coordinates](coords.jpg) read 10 and fit on one line, and the sampled [Moonweaver](moon.jpg) label read 12. Restore Window returned all three to their starting sizes after settling. This tests in-game scaling on a split display. No OS DPI changes or physical ultrawide tests were performed.

## Fresh installation

The first restart without account and character SavedVariables recovered the pre-existing setup from Companion's generated ForeverState.lua. That attempt also logged a missing CompanionTopology.lua warning from the test staging process. The clean run used both packaged placeholders and no Offhand account or character SavedVariables or backups. The existing character, Blizzard layouts and other addons remained installed. This was a fresh Offhand installation on an existing WoW profile.

* The [initial measurement](fresh.jpg) showed Modern and an export length of 2,666 before enabling Offhand. The [layout warning](backup.jpg) appeared first and [returned after reload](pending.jpg) before acknowledgment.
* Acknowledgment opened [step 1](welcome.jpg). Start setup advanced to [step 2](method.jpg). Reload [resumed step 2](resumed.jpg) with [the same layout and export length](after-reload.jpg). The saved account record contained layoutNoticeAccepted and resumeStep 2. The character record named Modern.
* Testing stopped before calibration. No release acceptance, native menu-click test, second-character test or combat check is implied. The temporary helper was removed and the original zones-border-qa1 installation, saved profiles, display selection and Edit Mode selection restored.

The tested Chattynator bridge uses the primary window behind API.GetHyperlinkHandler and its SavePosition method. This is a shared profile write. Only the prior anchor and window dimensions are kept per character in Offhand. The simulations cover combat refusal, manual movement, repeated calls and save failure.
