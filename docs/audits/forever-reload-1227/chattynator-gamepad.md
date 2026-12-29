# Chattynator and the Gamepad player frame on Forever

Tested with Forever 1.60.1.71619, Chattynator 250, Offhand Companion 2.1.9-beta.10 and Moonweaver's 22 enabled addons plus a temporary observer. The native Gamepad layout was `Offhand Pad - Moonweaver` (9). The two displays each measured 2560 × 1440. With Align Gamepad Aim enabled, the 7680 × 1440 padded client placed the game at x=2560–5120 on both orientations. The recorded workspace origin changed from x=0 to x=5120 on reversal.

## What caused the overlap

The keyboard workspace has a saved zone for the primary chat window. The Gamepad UI leaves that zone inactive, so Chattynator falls back to its saved bottom-center placement. This puts the player portrait, health bars and part of the controller UI under chat. The [earlier Gamepad control](mainhand-gamepad.md) also reproduced the collision on the built-in Gamepad preset.

QA6x sessions 2–5 reproduced the collision. A trace showed that `HasPanel("PrimaryChatWindow")` was true even though the native Gamepad interface prevented the zone provider from taking the window. The first attempt therefore returned before issuing a clamp. QA6y kept the keyboard assignment and allowed a separate Gamepad adjustment. It passed on both sides, but restoring the window brought the collision back in session 16. QA6z computes the boundary again when Forever reports a restored single window with matching geometry.

## Using the adjustment

In the native Gamepad UI, use `/ohpadchat fit` while the two frames overlap. Use `/ohpadchat off` to clear the character's approval. No action is needed for Moonweaver's tested placement. The correction is opt-in for each character. It checks the profile, anchors and dimensions and needs enough room on Mainhand to keep chat fully visible. The player frame stays in place.

Chattynator 250 saves its point and size together when the window changes size (`Display/Main.lua`). The adjustment uses the native screen boundary on the primary window. It leaves the point, scale, size, shared hyperlink handler, edit box and other windows alone. It yields to dragging, resizing, a changed position or provider boundary, and the keyboard zone takes over again in keyboard mode. A new placement needs its own opt-in.

## QA6z live results

The [measurement log](chattynator-gamepad.csv) records frame coordinates in physical client pixels. Anchor offsets and the right inset use UI units. The signed gap subtracts the right edge of chat from the left edge of the player. A negative value alone does not establish overlap when the windows are in a different order. In the Gamepad control the player's entire rectangle was inside chat. The native Gamepad frame itself never moved during the adjustment.

| Test | Sessions | Result |
| --- | --- | --- |
| Right Mainhand after client restart and reload | 20, 21, 25 | Chat x=2620.74–3276.94. Player begins at 3292.69. Gap 15.75 px. |
| Left Mainhand with workspace starting at 5120 | 22, 24 | Same gap and bounds, including after a keyboard round trip. |
| Disable and re-enable on left Mainhand | 22 | The original chat x=3156.56–3812.76 covered the player. Re-enabling cleared the overlap. |
| Deliberate temporary change on right Mainhand | 21 | The observer changed the horizontal point by 35 UI units without saving. Offhand released the inset. It stayed released when the observer returned the original point, until the explicit fit command. |
| Restore Window and reload in Gamepad | 25, 26 | On the 2405 × 1353 client, chat ended at 718.80 and the player began at 732.33. Gap 13.53 px. |
| Keyboard controls | 18, 19, 23, 27 | The saved workspace zone resumed on either side. The single-window keyboard position matched the original baseline. The Gamepad inset was zero in all keyboard samples. |

Both orientations had 60.74 px between the chat window and Mainhand's left edge. The chat buttons and message frame were inside the window. The controller bar began at 3409.50 and XP at 3448.88. Both cleared chat. QA6y also received a visual check of the rendered messages on right Mainhand. QA6z used live frame measurements on both displays.

The observer called the slash handlers through guarded temporary UI bindings. It sampled settled frames four seconds after entering the world. In session 20 the initial entering-world callback still read the original chat position. The test does not establish whether a transient overlap was rendered. Physical controller input, dragging by hand and combat were not tested. Automated tests cover drag and resize callbacks, changed anchors, profile changes, other providers' insets and combat deferral. The single-window keyboard layout remains user-controlled.

## Build and cleanup

The [incremental patch](chattynator-gamepad.patch) applies to combined QA6w. The matching Forever layout worktree has the same bridge and test. The primary checkout predates the shared placement and dispatch services. The combined build passed 308 Lua suites, 18 compatibility checker tests, both bridge and EllesmereUI audits and six-manifest validation. The separate layout worktree passed 302 Lua suites and 18 checker tests. All 23 final recorded samples had zero current-session BugGrabber errors and no Chattynator bridge error.

The installed private candidate is `zones-border-layout-qa6z`. The ZIP SHA-256 is `C4DE0E4005E7075004FF95EBD3C0C2E51A8FC8E86119C81C6417AA9FFEAE3A95`. All 297 packaged files outside the three Companion-generated paths matched. The client was closed in keyboard mode with the window restored, the requested 2560 × 1440 resolution, Display 1 as Mainhand and Align Gamepad Aim enabled. The temporary observer and saved data were removed. The original addon list, layout rows, QuestTrackerHider file, monitor preferences and Chattynator profile selection, point and size matched the backup. The character's Offhand approval remains enabled. This was a targeted private QA pass.
