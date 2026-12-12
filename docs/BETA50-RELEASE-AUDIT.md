# Beta 50 and Windows Companion Beta 7 review

12 December 2026 · Forever 1.60.1.71346 · Local preparation only

**Hold both releases.** The local addon is `beta50-gamepad-ui` from `018a3ed0`. The 278-file QA ZIP matched the revision, checksum and installed addon. Its SHA-256 is `a0bc14cc6f85fc2cd0eb4dad7fc0b7ca4ab16a6238c6f99d512c1592feb2f339`. The running Windows Companion was 2.1.9.7. Neither this private ZIP nor the locally running executable is a published artifact.

## Closed investigations

- **Baganator 872 combat recovery.** On the earlier `795d35aa` candidate the player confirmed that bags reopened on Offhand and movement stayed with the character after every tested combat cycle. Baganator still closes during combat in Gamepad UI. The new build retains that code. Manual focus, close and item use remain ordinary regression checks. [Evidence](COMPATIBILITY.md#december-12-controller-world-targeting-on-forever)
- **Warmane build 12340.** The reporter accepted setup and both bar replacements on private builds. Carry the changes forward and smoke-test the final pair. [Evidence and limits](WOTLK-335A-TESTING.md)

## Promotion checks

1. **OpenMap and restart.** Installed 0.8.17, last live record 0.8.16, latest Forever release 0.8.18. [Upstream changes](https://github.com/openmap-world/openmap/compare/v0.8.17...v0.8.18) introduce API 7 and normalize saved and resized window positions against UIParent. Body width remains separate from the quest pane. All four reviewed provider replays passed. Use 0.8.18 for a new in-game check of window size, quest pane, resize, close/reopen and full restart. Do not substitute replay results for the live record.
2. **Final addon ZIP.** Run the [Forever release pass](COMPATIBILITY.md#forever-release-pass) against the actual proposed artifact. Check Blizzard-to-Baganator handoff, keep-open key, explicit close and reload, then quit, relaunch and re-span with map, character panel, backpack and detached chat. Check closed windows too. Both active receipts still refer to 71139. Re-run the archive verifier, provider check with `--check-latest` and compatibility check with `--require-fresh-live` on the tested installation.
3. **Companion.** Build and hash the portable release and verify the same EXE in Store packaging with the intended identity and monotonically increasing package version. The tracked historical EXE is 2.1.2.20 and the Store script defaults to 2.1.800.0. Check upgrade/settings persistence in actual Store context. Test the packaged pair for cold auto-span, restore, both VSync changes, remembered aim on/off, cancellation and diagnostics. [Companion preparation](COMPANION-NEXT-RELEASE-PREPARATION.md)
4. **Release details.** Confirm localized What's New text, Store availability and version separately from the paired version, finalize changelog, website links and checksums. The legacy tag job now excludes both upcoming tags locally. Ensure those exclusions reach both tag revisions before tagging. Review the distribution branches and exact artifacts before publication.

## Gamepad UI positioning pass

| Surface | Evidence and next check |
| --- | --- |
| Items window and Loot / Loot All / Close | The screenshot places Items at the Mainhand top edge, roughly 620 pixels left of center. [Forever uses cursor coordinates](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/LootFrame.lua#L254-L275) even with loot-under-mouse off. The candidate centers the open native list and measured footer as one unit. The earlier bounded correction remains for missing or oversized footers. Verify ordinary loot, long lists, selection, close, auto-loot, Edit Mode and blocked actions. |
| Persistent input hints | The screenshot shows Focus, Previous and Next on the portrait workspace. [The default root](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_Gamepad/UI/PersistentInputLegend/GamepadPersistentInputLegend.xml#L38-L42) is inset five units from UIParent. The candidate translates that default to Mainhand, yields to protected or customized roots and restores its own anchor when unspanned. Check in focus and world modes. |
| Action-bar binding editor | [The 900×685 panel](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_GamepadActionBars/ActionBarEditFrame.xml#L105-L110) defaults to the full UI center. It is outside Offhand's destination list. Check binding and edit modes, tooltips and exit on the offset portrait span before changing it. No live misplacement confirmed. |
| Main radial, Character, map, merchant, quest, settings and social panels | Existing adapters cover these roots. Check one at a time and stacked, including Back, focus swaps, saved positions, clipping and restore. Keep intentional Offhand positions. |
| Reticle, ping and navigation | Original full-display alignment passed physical testing. The saved Secondary Area passed geometry checks only. Repeat NPC hover, two cooldown-separated pings and a hold there. HUD navigation follows the selected control, flyouts follow buttons and soft cursor positions are dynamic. Leave these anchors alone. |

## Other sign-off items

- Run the [priority Forever bridge checks](COMPATIBILITY.md#december-10-beta-50-preparation-on-forever) for Total RP 3, DungeonsForever, Grid2 and OpenXP. Spot-check the remaining new windows. PR #188 stays separate on `codex/pr188-installed-audit`.
- Check [incoming healing text](COMPATIBILITY.md#december-10-incoming-combat-text-on-forever) in and out of combat. The custom-workspace taskbar report remains deferred pending reporter diagnostics.
- Automated checks passed for 268 Lua suites, 24 Python tests and the reviewed OpenMap replays. Companion checks covered aim, recovery, preferences, dashboard scaling, custom auto-span, workspace regions, rollback on both architectures, portable persistence and the interaction boundary. Store-context behavior, protected actions and physical input require separate evidence.
