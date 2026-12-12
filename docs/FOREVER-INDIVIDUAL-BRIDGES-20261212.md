# Forever bridge checks, 12 December 2026

**The replacement ZIP passed the affected window checks.** Keep the earlier `c7a755d8` addon and matching Complete bundle out of distribution. All times are local on 12 December.

## Replacement candidate 9e17c9b5

The packaged addon SHA-256 is `57a2f6c7e5cc57f23f0c64731da4f8f4790c571c7ce909f4d0c3a049727c5786`. The original Companion executable stayed running throughout the window tests. The package added the Narcissus bridge alone from the held group. The other six bridges from PR #188 remain separate.

| Window or test | Live observations in Forever 1.60.1.71346 |
| --- | --- |
| Guidelime 6.027 | The guide held RIGHT on reload and reopen at 10:21:03 and 10:21:36. The arrow was then centred despite a TOP profile. Preserving the arrow's identity as well restored TOP at 10:24:19. With the final ZIP the guide opened at the right at 10:30:56, closed at 10:30:58, and reopened at 10:31:02 with RIGHT and TOP both held. No anchor replay. The selected profile can overlap the Questie tracker at that edge. |
| Narcissus 1.8.7 d | The original review bridge at 10:25:08 centred a guide that overflowed each side by 720 physical pixels. Gear appeared on Offhand and stats clipped. The fixed trial at 10:25:43 and the built-in bridge at 10:30:25 fitted the full character view within Mainhand. The guide and vignette filled Mainhand. The transparent holder still covered the span, while visible equipment and stats were within bounds. The workspace returned at 10:30:29. The character stood near a wall. This was a UI placement check, with no camera-quality, active letterbox or combat claim. |
| Total RP 3, OpenXP, Social Diary and Whisper Messenger | The client returned 88 optional dependencies ending with Narcissus. All four providers registered individually on the final package. Toolbar, popup stack and reuse, Currently (10:31:26–35), settings and guides (10:32:04–07), journal and picker (10:32:29–34), and messenger window and toggle (10:32:57) fit on Mainhand. The saved OpenXP card and arrow remained on Offhand. |

The helper called the providers' own UI handlers, including `Narci_Open()` and `Narci:CloseCharacterUI()`, and measured visible rectangles on the final ZIP. No bridge code was supplied by that helper in these package tests. See [release evidence](COMPATIBILITY.md) for the bag and workspace checks.

## Original discovery run

The original staged addon dropped 13 optional dependency names in Forever. Four installed addons loaded without their bridges. A two-line manifest restored all four registrations in separate live checks. The following sections describe only the original run and diagnostic retests.

## What ran

Forever 1.60.1.71346, keyboard UI, out of combat. The 4000×2560 span had a left 1440×2560 Offhand and lower right 2560×1440 Mainhand. The installed Offhand matched the release files before and after the run. The staged ZIP SHA-256 was `c7a755d8a17e1c278794f54091725308649f313a00f94dbd77f946f457236580`.

The test enabled one provider group per reload on the existing workspace. Required modules stayed with their provider, including Questie and QuestieDB for Guidelime. Unrelated workspace addons stayed enabled. A temporary QA addon opened windows through their Lua handlers, sampled registration, diagnostics and frame bounds, and requested native screenshots. This covers the appearance of those windows. Manual clicks, drags, every module, cold launches and combat behavior need separate evidence.

Each time below is local on 12 December, matching the suffix of a native screenshot. The 25 cases produced 56 captures. The raw captures remain local because they include the player's desktop-sized game workspace and chat.

## Staged addon and diagnostic retests

| Installed provider | Staged result | Additional live evidence |
| --- | --- | --- |
| Total RP 3 3.5.7 | **Missing bridge.** Alert, paired confirm and a reused alert still fit via popup handling. The hidden toolbar retained its full-span anchor. | Split manifest at 09:54:50–59. Toolbar held at the top of Mainhand, alerts stacked and reused correctly, Currently centred. Target frame measured while hidden only. |
| DungeonsForever 2.2.50 | Registered. Handbook, settings, reload prompt, zone orb, map and mini map visible. The prompt kept its +60 offset, the mini map returned to its inset after reopening at 09:45:10. | No deliberate drag, accepted reload prompt or combat orb check. |
| Grid2 4.1.17 | Registered. Layout and first header held the same coordinates before and after reload at 09:45:31 and 09:46:02. Profile remained TOPLEFT 500, −200. | No new profile, deliberate drag or combat save. |
| OpenXP 2.0.16 | **Missing bridge.** Settings extended above Mainhand at 09:46:31. Welcome and Guides were visible. | Split at 09:55:32–39. All three windows fit. The saved arrow and card anchors stayed on Offhand. A separate temporary replay of provider defaults at 09:55:42 fitted the card and arrow on Mainhand, then restored their points. Item and target controls remained hidden. |
| Social Diary 5.2.0 | **Missing bridge.** The first journal sample clipped at 09:47:46. Picker and reopened journal subsequently fit. | Split at 09:56:06–11. Journal and picker held centred. About returned to the journal. Intro artwork unverified. |
| Whisper Messenger 2.2.2 | **Missing bridge.** The window was visible, but the toggle and window centres coincided at 09:48:23. | Split at 09:56:32. The registered bridge held the window centred and the toggle appeared at its upper left. No messages sent. |
| Guidelime 6.027 | **Partial.** Registered, yet the guide was centred at 09:51:14. | Again centred with split at 09:57:57. The saved anchor was RIGHT 0,0. Reapplying that in memory and refreshing the bridge fitted the right edge at 09:58:00. A guide without selected steps does not exercise navigation. |
| Books on Map Forever 2.4.7 | Registered. What's New briefly extended above Mainhand during the first animation at 09:46:53, then settled on-screen. | Welcome, Options and What's New each fitted in the split run at 09:57:26–33. The first-run transition remains a separate observation. |
| Lore Forever 1.34.0 | Registered. Main window held centred at 09:47:22. | No voice pack, NPC or quest interaction. |
| Questie 12.19.1 | Registered. Tracker and map icon diagnostics active. The initial command did not show Journey. | Journey opened on Mainhand via the provider's OpenTab handler at 09:56:55. Tracker stayed to the right. |
| DoesItDie 1.0.0 | Registered. Options and Learned Ticks both held centred at 09:51:39–41. | No live damage or training event. |

## Six bridges under review

These providers ran in Forever. The temporary addon invoked each individual bridge from `19ce3f34` after the provider loaded, using the staged Offhand runtime. All six registered and reported no bridge errors. **PR #188 is separate.** These results do not verify its packaged startup order. Auctionator was excluded. The installed auction suite was Auctioneer (Auc-Advanced), which stayed disabled and untested.

| Provider | Live window result |
| --- | --- |
| DandersFrames 6.2.0 | Options held centred at 09:52:08. No raid or party test. |
| DandersMover 1.0.0 | Settings held centred at 09:52:31. No movement or saved layout change requested. |
| TellMeWhen 12.1.6 | First group reported centred. The standalone changelog rendered centred at 09:52:56. Icon activation untested. |
| Narcissus 1.8.7 d | Turntable opened centred at 09:53:24. The overlay guide extended symmetrically beyond the game rectangle. Vignette was hidden. No export or complete photo session. |
| Manners 1.15.26 | Options centred at 09:53:59. Ledger held on the left of Mainhand at 09:54:01. No buff prompt exercised. |
| ForeverThreat 1.18.2 | Idle meter retained its lower-right position at 09:54:28. Warning and fun frames measured while hidden only. |

## Diagnosis and release impact

- Forever returned 74 names ending at PallyPower from the 1,204-byte ASCII OptionalDeps line. The first 1,024 bytes end on the comma after that name. The other 13 begin at RareNet. Five of these providers loaded early enough to register anyway. RareNet, Skillwright, SpellActivationOverlay and TrainerSpells were outside the live set.
- A QA manifest with two declarations returned all four probe names in order. Splitting Offhand's list after Plater into 608- and 611-byte lines returned 87 names ending at WhisperMessenger. Tested manifest SHA-256 `b987f240c4174ce7a480eb1499c4928a42d1f34913cc71bc5487def90a4eaae3`. Local change `5d7fd974` preserves provider order and adds a regression check. No Lua bridge injection was used for the four retests.
- The Guidelime offsets match automatic popup centring. The live writer was not traced. Local change `327f77d6` makes popup recovery yield only to the current anonymous guide published as GuidelimeWindow. A simulated late-created guide passed on the same span geometry. The later live run also required protecting the arrow. See the replacement results above.
- The replacement run used normal Guidelime opening without replaying anchors and checked all four registrations. The [release review](BETA50-RELEASE-AUDIT.md) tracks the package-specific checks.

## Cleanup

The first timer-based attempt to reload the QA addon was blocked in BugGrabber session 1644. Subsequent reloads were manually triggered. No new BugGrabber entries appeared through saved session 1670. This is not a combat or taint clearance.

The test restored the release manifest, QA files and QA saved variables from backups and disabled the probe. The effective selection matches the initial one. WoW wrote explicit enabled entries for Manners, ForeverThreat and the two Narcissus databases that were already enabled by default. Normal provider saved data may have been created on load. The final 09:59:19 capture shows the map and expanded quest pane, chat and Baganator on Offhand.
