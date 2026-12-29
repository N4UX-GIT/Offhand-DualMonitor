# Forever QA6 disable and restore test

On 28 December 2026, disabling Offhand and reloading left WoW spanning both monitors. **Restore Window** in Companion returned the game and stock controls to the right monitor. When the same addons managed the HUD before and after the change, Offhand offered to restore the saved Mainhand layout. Selecting **Apply Layout** restored the original active copy and left the preferred copy alone.

## What to expect

| Test on Forever 1.60.1.71619 | Result |
| --- | --- |
| Normal addon set, Offhand enabled | The world and Blizzard controls were on the right. The workspace map and bags opened on the left. The active Blizzard layout was 7 and Offhand preferred 8. |
| Disable Offhand in game, keep the span and reload | Offhand selected the original Modern preset (1) before unloading. After reload the world filled both displays, the bars were centered at the seam and chat was on the left. |
| Re-enable and reload with the same HUD provider | The workspace returned and the restore prompt offered the previous Mainhand copy. After the click, WoW reported 7 active, 8 preferred and no pending return. |
| Restore Window while Offhand is running | Offhand offered Modern. In the normal set, Chattynator briefly overlapped the player frame while the spanned layout was still selected. Accepting Modern cleared the overlap. Reapplying the span offered the previous copy without a reload. It survived a further reload. |
| Stock client, no third-party addons | With Modern active, the player frame was left of the seam and the action bars crossed it. Restore Window brought both onto one display. |
| EllesmereUI with Offhand disabled | On the span, the player frame appeared on the left and the bars crossed the seam. On one display both returned around the center of the window and stayed there after reload. |
| EllesmereUI with Offhand re-enabled | The world returned to Mainhand. Restoring Blizzard layout 7 left the EllesmereUI player and bars in their own positions. |
| Change from EllesmereUI to stock, then enable Offhand alone and reapply the span | Offhand positioned the world and native bars on Mainhand. Modern remained active and the saved return was pending. No restore offer appeared, including after reload. Setup guidance appeared. We checked the saved name, explicitly reselected layout 7 and confirmed the active ID. |

In the last case, the saved return requires the same HUD providers. Recheck the HUD after changing providers and choose the appropriate saved Blizzard layout outside combat. If the addon is already absent at startup, it cannot run the in-game disable handler. In that case WoW can retain the last saved layout, including its span offsets.

### EllesmereUI

The isolated set used EllesmereUI 10.2.5 with Action Bars and Unit Frames. The read-only `/offhand ellesmere preview` showed **Player frame** and **Action Bar 1** anchored to the bottom edge of the WoW window. Target follows Player, Action Bar 2 follows Bar 1, and Bar 3 follows Bar 2. The target relationship came from the preview. We did not measure a visible target.

To keep different positions for the two window sizes, use separate EllesmereUI profiles. In the spanned profile, move Player and Action Bar 1 in EllesmereUI Unlock Mode and check the linked frames. Select the single-screen profile after restoring the window. No profile was imported or manually edited in this test.

## Confirmed Offhand issue

The first combined build printed a protected HUD setup warning while offering a valid restore. It could also warn at login with a working Mainhand layout active because the saved preference referred to a different copy.

QA6 skips this message during a restore offer or when the active character layout passes the Mainhand ownership, ID, mode and span checks. The check reads existing state. It does not activate a layout, save anchors or change the preference. The contradictory warning was absent on the final build at login, during the restore offer and after reapplying the span and reloading. A preset with no matching offer still received guidance after changing providers.

Companion 2.1.9-beta.9 displayed **Installed** even with only Blizzard addons selected. It reads the installation files. Those files cannot tell it whether Offhand loaded on the current character. We left window restoration under user control to preserve intentional spans.

## Candidate and evidence

The private addon ZIP was `Offhand-v2.1.5-beta.55-zones-border-layout-qa6.zip`. Its SHA-256 was `77c272860321ca6d2e9f7ded012c987abd339ae58ad8620559db2e7a91f1d2b3`. It combines the QA5 ports for display updates, workspace artwork, Baganator timing, player and target positions, missing layout records and the guidance check. Companion was unchanged. The seven disabled audio packs isolated earlier remained parked outside AddOns. The ZIP does not move third-party files.

The test used two 2560 × 1440 displays with Mainhand on the right, 96 DPI and 100% render scale. The 2560 × 1440 window setting produced a 2405 × 1353 client inside the window border before applying the 5120 × 1440 span. The seam was at x=2560 and Mainhand center at x=3840. We changed character addon selections using the in-game enable, disable and save functions, confirmed the selections on disk and used attended reloads. This tests the addon hooks. The AddOns menu itself was not exercised.

On one normal reload of the final ZIP the portrait and health fill reached their settled appearance 50.2 ms after the first visible player frame. The median sample interval was 8.5 ms. See the [matched comparison](portrait.md) for repeated timings. The [missing-record test](mainhand-metadata.md) and [create and refresh test](mainhand-scale.md) were earlier live tests on a QA5 port. The only subsequent change in that port's Mainhand module was the added read-only guidance check. The combined candidate ran the missing-record simulations. We did not repeat the temporary layout experiment on this ZIP.

The QA6 source passed 302 Lua suites, 18 checker tests, four bridge audit tests, five archive checker tests and manifest, syntax and XML validation. The older development checkout passed 268 Lua suites and 17 checker tests. The installed candidate and extracted package passed comparison.

The local ZIP and `qa6.patch` are under `dist/forever-qa6-71619`. The patch targets the QA5 working files in the adjacent `Offhand-forever-layout-qa` checkout, including its existing changes. Applying it to an isolated copy reproduced all eight runtime modules and six test files. The runtime modules also matched the ZIP after line ending normalization. The private QA label is added during packaging.

The release checker still requires the [backpack and workspace restart passes](../../COMPATIBILITY.md#forever-release-pass) on this exact ZIP. The older receipts cover build 71542. We did not replace them. Combat, reversed monitors and other replacement profiles remain untested.

After a normal client exit the active layout cache matched the original. The character's previous-cache file had changed. We restored the backup and checked all 294 QA5 runtime and manifest files, 75 saved files including layout caches and EllesmereUI settings, and the original 22 enabled selections. No new BugGrabber timestamp appeared in the inspected log. The client was closed and the desktop reservation released.
