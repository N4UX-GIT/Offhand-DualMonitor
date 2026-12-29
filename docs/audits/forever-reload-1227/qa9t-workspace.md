# QA9t backpack and workspace restart

29 December 2026 · Forever 1.60.1.71619 on Windows · Moonweaver on Noggaholic · Offhand 2.1.5-beta.56 forever-qa9t · Companion 2.1.9-beta.10

**All three backpack cases and the full workspace restart passed.** The [254 measurements](qa9t-workspace.csv) include the build reported by the client, the five panel rectangles, loading and exit events, the bag key and saved state, and the checks after restoring the original display settings.

## Setup

The private addon ZIP SHA-256 was `d2a912b6ae92064784c409fbfaa391f3a81e7abaa3c6bd717605cb4d47279f5e`. The running Companion SHA-256 was `e8fd89a01d7a80cd61e310678ae791556b757ab368610c088d071f8894c9f415`. I checked the installed files against that ZIP before launch, between processes and after cleanup.

I used the original 22 selections with a temporary observer, disabling only Baganator during the native cases. Both launches used keyboard mode, Blizzard Modern, right Mainhand and Align Gamepad Aim on. Each monitor was 2560 × 1440. In the 7680 × 1440 client, the workspace occupied x 0–2560 and Mainhand x 2560–5120. The remainder was padding. Session 1 showed the keyboard aim notice. Cleanup returned to the original 5120 × 1440 unpadded span.

## Bag handoff, keep-open and explicit close

- In session 2, B opened Blizzard combined bags at (1963.71, 857.25), size 564.37 × 565.69. The observer enabled Baganator for this character and reloaded while the bag was visible. At 22:05:48 Baganator 879 with Syndicator 296 was open on the workspace before any bag keypress. Sessions 5 and 6 repeated the handoff.
- In session 3 I enabled keep-open at 22:05:53. Pressing B, bound to TOGGLEBACKPACK, kept the bag open at 22:06:00. Activating its Close button hid it by 22:06:06.
- After reload, both native and replacement bags were still closed at 22:06:24 and 22:06:32. B reopened the same rectangle, recorded at 22:06:40. I restored keep-open to off at 22:06:41.

The native bag reported a different position (1972.87, 23.56) during the leaving-world event. In 603 desktop samples across the second handoff, the original title strip changed directly to loading art. No matching bag title appeared in the lower strip. Median sampling interval was 11.5 ms. The event-time shift alone did not establish visible movement.

## Workspace measurements

I assigned the previously unassigned Character pane with the workspace planner. Physical pixel coordinates use the client’s bottom left as the origin. The reference was recorded in session 6 at 22:07:59. All five matched to the recorded precision in sessions 7 and 8 after reload, 10 after interruption, 11 after restart and 12 and 13 on subsequent reloads.

| Panel | Left | Bottom | Width | Height |
|---|---:|---:|---:|---:|
| OpenMap v0.8.19.2 | 15.75 | 38.04 | 1945.70 | 1385.17 |
| Quest pane | 1328.72 | 43.74 | 627.03 | 1331.97 |
| Character | 118.12 | 651.00 | 828.19 | 635.25 |
| Baganator single view | 1963.71 | 687.94 | 572.25 | 735.00 |
| Chattynator 251 primary window | 1963.71 | 65.63 | 579.23 | 581.91 |

At 22:08:38 a second bound reload interrupted the pending restore while the map was still closed. All five matched at 22:08:47 and 22:08:51. I used Companion’s Restore Window and closed process 26740. After Battle.net launched process 2380 I applied the same span at character selection and entered the world without panel input.

The five-second timer labelled `settled` fired before the first UI update in session 11. Character was still closed at that point. All five were in place by the second sampled UI update at 22:11:22, again at 22:11:28 and at the manual sample at 22:11:29. Group Finder and Collections stayed closed throughout.

OpenMap’s window and size fields were false and scale was 1 at single-window exit and loading dismissal. At the first UI update they were back to (11.97, 742.00), 1024 × 729 and scale 1.45. The cause of the temporary field reset was not isolated. The map showed the world on fresh login and the current zone on reload. The release check covers geometry and visibility. Offhand leaves map content and zoom to the owner on Forever.

I closed Character with C, the map with M and Baganator with its Close button. All stayed closed after reload at 22:12:37 and after removing the temporary Character position at 22:12:41 and reloading again at 22:12:57. I reopened the original map and bags, turned aim alignment off and re-spanned. During the display change the old geometry remained pending until reload. At 22:14:11 the original open panels and primary chat matched the starting rectangles.

## Scope and cleanup

The observer sampled Chattynator through its hyperlink handler without collecting chat text. All 254 samples recorded zero current-session BugGrabber errors, blocked or forbidden actions and resilience issues. These checks exclude secondary detached chat tabs, merchant and bank sessions, physical controller input, item interactions, combat, manual drag travel and other display pairs.

I closed Forever, removed the observer and restored all 106 backed-up settings files, 22 selections and Companion preferences. All 302 installed files matched the pre-test installation, including the generated state and existing backup. All 298 static package files matched the tested ZIP. No runtime change was needed.

The strict installed-package check with `--require-fresh-live` matched both the [backpack](../../../tests/compatibility/forever-backpack-release.json) and [workspace restart](../../../tests/compatibility/forever-workspace-restart.json) results. All 310 Lua suites, 18 checker tests and 10 OpenMap replays passed. The source inventory still flags 40 provider changes for review outside the assertions in this pass. The local knowledge query on Forever 1.60.1.71619 supplied guidance. The observations above came from the live client.
