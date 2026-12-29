# Forever QA9b · addon updates and Help diagnostics

[Follow-up on 29 December](qa9b-release.md) completed both live checks on QA9b and reviewed the four publisher files. Newer provider versions still need live coverage.

Private local test on Forever 1.60.1.71619 for Windows, 29 December 2026. [Implementation and maintenance](../../BRIDGE_UPDATES.md) · [Combined source changes from QA8f](qa9.patch) · [Previous build](qa8-updates.md)

## What to send support

1. Reproduce the problem. If possible, leave the affected window open.
2. Click the Offhand minimap icon and open **Help & recovery**.
3. Click **Run diagnostics**. Choose **Select report** and press **Ctrl+C** on Windows or **Cmd+C** on macOS.
4. Review the text, paste it in Discord and describe what you expected to see. If the problem is visual, a screenshot with chat and names covered can help.

The checks are local. The panel runs on demand and fits the result into one short message. It can report missing capabilities, a replaced callback, a retry, window ownership conflicts and mismatched display geometry. It does not send anything, enable a provider or move a frame. A clean report cannot establish that every third-party window displays correctly.

## Live behavior

The first launch used a 2405×1353 window and the normal addon selections. The original QA9 panel produced a 411-character report but flagged a missing DefaultUI++ method. That optional suite was disabled. Its layout check had asked for methods before checking whether the provider was present. QA9b checks presence first. A regression in the HUD chooser fixture exercises an unavailable provider. QA9b also shows the Companion status, physical dimensions, game bounds and UI scale.

On a fresh QA9b launch with the same selections, I applied the existing right Mainhand span in Companion with Align Gamepad Aim enabled. I opened Help from the minimap icon, ran diagnostics, selected the text and copied it locally in keyboard mode. The 448-character clipboard contents were as follows.

```text
Offhand 2.1.5 beta.55 zones-border-layout-qa9b
WoW 1.60.1.71619 | keyboard | enabled
span | UI 5851x1097 | Mainhand 1950,0 1950x1097 | workspaces 1
Window 7680x1440 px | Companion READY | scale 0.700 | game x=2560 width=2560
Registered 65 (callbacks 33) | saved 0 (waiting 0) | findings 0
Loaded Baganator 878, BugSack v12.1.14, Chattynator 251, DoesItDie v1.0.1, ForeverDungeonJournal 4.0.3, ForeverLedger 0.33.1, Formwise 1.7.0, OpenMap v0.8.19.2
```

The extra width is padding. Mainhand occupied physical x 2560 through 5119 inside the 7680×1440 window. The UI rectangle is expressed in scaled UI units. There were eight matched loaded modules. The registry also contains rules for inactive or optional providers. The panel checks the current session, while the separate offline scanner checks installed source files.

I closed Forever, checked all 298 packaged files outside Companion-generated state and confirmed the same 22 enabled addon selections. Both account and character Edit Mode text files matched the pre-test backup byte for byte. The BugGrabber message count remained at 118. No new observer addon was installed, no third-party addon was upgraded and no message was sent. QA9b remains installed.

## Update coverage

* The combined build audit covered 185 Lua files across 148 integration folders and Shared in six manifests. Registration, callbacks, startup, shared anchors, saved rules and provider capability checks use a common core. Missing or failing operations can recover separately. A replacement can be retried immediately, and stale anchor snapshots fail before a write.
* The offline scanner matched 145 installed modules. All matched their recorded source. Fifteen were in the previous inventory and 130 received initial observations. Those observations establish a comparison point only. Synthetic same-version edits were detected for all 148 folders.
* The publisher check compared 29 mapped projects and returned 25 unchanged and four needing review. It tracks stable Forever files, plus beta files for ForeverLedger because that project uses beta releases. The scheduled workflow will run when present on the default branch. This session did not publish the workflow or change a baseline to dismiss an alert.

| Project | Recorded file | Newly listed file |
| --- | ---: | ---: |
| Baganator | 10537166 | 10692411 |
| Books on Map Forever | 10653628 | 10691951 |
| DungeonsForever | 10673119 | 10693443 |
| Manners | 10612302 | 10693531 |

## Verification and remaining work

* The combined candidate passed 309 Lua suites, 18 compatibility checker tests, 11 update tests and four bridge audit tests. The validator checked all six manifests. The installed package and the strict source comparison passed. The patch applied cleanly to the QA8f source and recreated all 33 changed files.
* The installed EllesmereUI 10.2.6 source passed 11,280 simulated selections and 16 span-created recoveries. The unadjusted wizard put 140 Healer Hub pet bars outside Mainhand. The bridge constrained those defaults. The zone replay checked reviewed Chattynator 250 and 251, Baganator 878 and 879, and Syndicator 296. Baganator 878 remained installed. A replay cannot establish live acceptance of a newer package.
* The separate layout development checkout passed 303 Lua suites. The older working checkout passed 271. Each retains its own manifests and provider set. The common safeguards, Help panel and scanner are present in both. The private combined candidate is the tested install.
* The shared knowledge query for addon load and metadata declarations returned unknown. The local source and live Help panel verified the combined lookup path for this build. They did not establish the precise API branch used on other clients.
* The backpack and workspace restart release checks need fresh evidence for this package. This pass did not exercise every addon live, left Mainhand, physical gamepad input, combat, macOS or the four newly listed files as live installs. No release credentials or historical receipts were changed.

Installed ZIP SHA-256 `447331983FAA03E2B117E479962E0FA842CAFB3A66F01BE9063E7E99937D06D5`.
