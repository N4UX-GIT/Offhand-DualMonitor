# Forever regression · 27 December 2026

Offhand 2.1.5-beta.55 zones-border-layout-qa4 on Forever 1.60.1.71619, Moonweaver, Companion 2.1.9-beta.9. Right-hand game, display 1 primary. QA4 ZIP SHA-256 79CB27750614C5AF2D6E90170B6B3CAA76C8A8CECD2708FCBA5B7D7F32E605BE. The existing installation matched the 299 packaged files apart from Companion-generated window coverage, topology and recovery state. Clean install used the extracted archive.

## Existing profile

- [Initial](initial.jpg) 2405 × 1353. Declined the temporary switch and disabled Offhand for this character via C_AddOns and SaveAddOns. [Modern selected before reload](disable.jpg), [addon unloaded](unloaded.jpg), [native bars centered](native-bars.jpg). Re-enabled and reloaded on the dual span. [Chat returned](reenabled-native.jpg) to BOTTOM (-270.7, 16.8). Modern remained active. QA explicitly selected layout 7 for the transition tests.
- [Native bag](blizzard-bag.jpg) was open when enabling Baganator. [After reload](baganator-return.jpg) the visible vendor root occupied x 1496–1932 on Offhand before inventory input. [B with keep-open](bag-kept.jpg) preserved it. The first probe included a one-unit vendor child, so the handoff was repeated with direct UIParent children only. CloseAllBags did not dismiss it with keep-open. Escape dismissed the map then opened the menu. With keep-open off, [B closed it](bag-close-key.jpg). Re-enabled keep-open. [Both stayed closed on reload](closed-reload.jpg), then [B restored the bag](reopened.jpg).
- [Before full restart](before-restart.jpg) and [after entering windowed and re-spanning](restart-settled.jpg), OpenMap, Baganator and primary Chattynator returned to the same measured horizontal bounds. Character was on Mainhand, remained closed and [reopened with C](character-reopened.jpg) at its previous bounds. This is not a detached chat or workspace-placed Character pass.
- [Single monitor before reload](single-pre.jpg) and [after confirmation](single-fallback.jpg). On the 2560 × 1440 equal split, UI scale 0.434, [first reload](split-overlap.jpg) and [repeat](repeat-overlap.jpg) both show the quest panel covering bag slots. Map ends at x 1202 and bag starts at 1123, an overlap of 79 UI units or about 64 pixels. [Map coordinates](map-coords.jpg) and [Moonweaver](moonweaver.jpg) were readable. Configured label readings 10/10/12 for DeSync, map and Moonweaver while enabled.
- On returning to 5120 × 1440 at 0.700 the [offer survived reload](dual-after-split.jpg). [Confirmation](dual-confirmed.jpg) restored HUD 7, original chat anchor and separated panels. The [soft toggle off](toggle-off.jpg) restored Modern. [Toggle on](toggle-settled.jpg) recovered chat and panels but retained Modern with no observed return prompt.

## Clean install

Both account and character Offhand files and backups were isolated, the active layout was Modern, and the extracted package had inert topology and recovery files. Other providers remained installed.

- [Before setup](fresh-first.jpg) Offhand was off, with Modern backed up (2,666-character export). [The notice](fresh-notice.jpg) [survived a reload](notice-reload.jpg). Acknowledgement opened [step one](guide.jpg). Selected the installed Companion, advanced through Window and Placement, spanned and reloaded. [Confirmation](calibration.jpg) proceeded to [the HUD step](fresh-hud.jpg).
- Used Finish Without HUD Layout and confirmed to avoid duplicating Moonweaver’s existing layouts. Both setupComplete and layoutNoticeAccepted persisted. The [expected reminder](fresh-reminder.jpg) appeared on reload. Later suppressed it on the next reload. [Toggle off](fresh-off.jpg) placed chat safely, [toggle on](fresh-on.jpg) recovered the native BOTTOM point without an assigned panel. Restored original layout 7 explicitly before exiting.
- A temporary QA helper recorded frame bounds in UIParent units for bags, map and Character, native point and bounds for chat, and selected GetFont readings. The helper used the character addon API, invoked Offhand toggle and ReloadUI, and routed confirmation to the visible return button on the clipped desktop. No new BugGrabber message attributed to Offhand. A helper-only error indexing a non-table popup payload repeated seven times while the setup confirmation was visible. Guarded that diagnostic and retested the following reload. Provider and setup screenshots are independent of the failed samples.

## Restart and checks

- [Closed at exit](closed-exit.jpg) and [still closed after a full client restart](closed-restart.jpg) with the dual span applied at character selection. No panel input before measurement.
- Forever 1.60.1.71619 out of combat. Baganator 878, Syndicator 296, Chattynator 250. Installed zone provider comparison and replay passed. 301 Lua suites, 18 Python checker tests, 4 bridge tests, bridge audit and final installed comparison passed.
- This is QA evidence. The release gate still flags the older backpack and workspace restart receipts. No promotion. No new permanent Edit Mode layout, combat, controller, additional detached chat tabs or fresh-account test. No product source changes.
- Closed Forever, removed the test helper and restored original Offhand files, account and character profiles, provider settings, chat anchor and window settings. Left BugGrabber history intact.

## Recommended next checks

1. Test the 77% map allocation against the minimum bag width on a 1280-pixel workspace. Compare the rendered outer bounds before committing either panel position.
2. Check the HUD return path after an explicit enable when Modern is still selected and a matching generated layout exists. Keep a manual layout choice authoritative.
