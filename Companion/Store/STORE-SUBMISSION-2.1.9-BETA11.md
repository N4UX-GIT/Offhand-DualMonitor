# Offhand Companion 2.1.9 Beta 11

**Local draft only · 31 December 2026 · no submission created or changed.**

## What's new in this version

Setup now opens directly. Preview your game and workspace screens before spanning, and use Swap screens when available. The full tutorial is always in Help.

The guide explains how to try your map first on supported WoW Forever setups. An available update highlights the update button. The highlight stays still with high contrast or Windows animations turned off.

## Additional portable notes since Beta 9

Companion follows a matching Forever client through a restart more reliably. With Auto-span off, the game stays in its original window until you choose Span WoW Now. With multiple clients, select the one to use. Keep the app running for automatic spanning.

## Store listing draft

The optional Windows Companion places the World of Warcraft window across your displays. You also need the Offhand addon in the WoW client you play. Enable it, enter the world and type `/offhand guide`. Check your backup and save third-party UI profiles separately. Choose **Use Companion**.

When the guide asks, open Setup. Check the selected WoW window, choose your game screen and review the preview. Use Identify Displays if needed. Try the layout for 20 seconds or select Span WoW Now. Back in WoW, reload when prompted, check Mainhand and confirm your layout. Follow any remaining HUD steps.

Restore Window returns WoW to its previous window. Review the in-game HUD separately. Help contains the optional tutorial. Advanced includes custom layouts, profiles and Auto-span.

## Certification notes for review

Offhand Companion is a Windows desktop utility. Setup, Help, the tutorial and display selection can be reviewed without a game login. To test spanning, use a running, windowed WoW client. Select that window and the desired displays. Test WoW Span can be undone or allowed to time out. Restore Window reverses placement. First Map choices depend on the separate addon, client and in-game setup state.

The package retains its desktop full-trust and internet capabilities. The Store distribution uses Store update availability. The portable app has a separate user-initiated update check. No credentials or QA account details are provided.

## Prepared artifacts

Source `5344bfb7` on `codex/first-map-qa10i`. Local folder `dist/store-first-map-qa10i-beta11`. The proposed x64 package has identity `N4UX.OffhandCompanion` and application ID `OffhandCompanion`. The executable product version is `2.1.9-beta.11`. Its PE file version and embedded application manifest are `2.1.9.11`. The proposed Store version is `2.1.911.0`. The installed Store package reported `2.1.910.0`.

| File | SHA-256 |
| --- | --- |
| Offhand-Companion_2_1_911_0_x64.msix | `db2256ecac914af60300a5fc3dba5c9d299975e3533c1e45bb1d119cf412d450` |
| Offhand.exe | `0603d9d58b0e31a698e47c1b85f450a025824c6c038fd087039ff793df5f28aa` |

Built once with `Companion/build.bat` using an explicit output path. Passed that same EXE and expected hash to `Companion/Store/Build-StorePackage.ps1`. SDK MakeAppx unpacked the package and mt extracted the embedded manifest. Compared publisher, publisher display name, identity, app ID and architecture with the local Store install. Package inventory, target family, capabilities, startup policy, executable and version checks passed. A local Defender scan of these files found no threats. The private portable ZIP and Complete ZIP contain this same EXE. See [test evidence](../../docs/audits/first-map-qa10i-r6-b11.md).

## Before any submission

- [ ] Verify version headroom across Partner Center packages, pending submissions and flights. Review [Microsoft's package requirements](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/app-package-requirements?pivots=store-installer-msix) and [readiness checklist](https://learn.microsoft.com/en-us/windows/apps/publish/store-readiness-checklist). Check Partner Center identity, current listing, supported markets and privacy links.
- [ ] Review gallery images against Setup, display preview and Help. Replace outdated captures with clean, anonymized images. Keep price, availability and permissions unchanged unless separately approved.
- [ ] Run certification checks and clean install and upgrade trials in an isolated Windows environment with the appropriate signed distribution. Verify single instance, settings migration, tray icon, localized news, app update availability, dismissal and rollback. The prepared MSIX is unsigned. The existing Store installation was left intact.
- [ ] Approve the pairing, final links and release sequence. Revalidate every replacement binary. Never submit the private ZIPs or the discarded first compilation. Submission and publication require separate approval.
