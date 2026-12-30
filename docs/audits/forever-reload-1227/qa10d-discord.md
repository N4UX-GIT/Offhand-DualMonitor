# Forever QA10d · Discord reports and regression tests

30 December 2026 · Forever 1.60.1.71619 · Companion 2.1.9-beta.10 · Offhand 2.1.5-beta.56 forever-qa10d

The addon ZIP has SHA-256 `bc832c13bc21c779a6c917282f6c6be4bc87f243eef93ab8dd1c7e5f3a477226`. Only the RestedXP bridge changed at runtime. The other changes cover verification and documentation. The original settings and temporary test addons were restored or removed after the run.

## What to tell the reporters

| Report | Result | Next step |
| --- | --- | --- |
| World Map fills the other display | The windowed Blizzard map uses the destination's scale. Auto-Fit intentionally fills the available area. | Move the windowed map to Offhand, then open `/offhand` → **Map & windows** → **Map size & navigation** and choose **100%**. OpenMap is optional. |
| Third display catches part of the span | The reported layout passed Windows clipping tests with simulated displays. A real portrait workspace also worked, but the stacked hardware was unavailable. | Confirm the lower ultrawide and portrait TV are the only selected displays. After Span WoW Now and `/reload`, collect the Companion version, display arrangement, resolutions, Windows scaling and Offhand diagnostics. A photo showing the spill would help distinguish visible game pixels from the bounding box. |
| Titan short bars end halfway across the game | Several right edges near x = 1916 on a 3840-wide screen are consistent with temporary bounds around 1920. The screenshots do not establish the cause. QA10d includes Beta 56's startup protection. | Ask for the Offhand build, whether TitanOffhand is enabled, and TitanBars / TitanShortRestores diagnostics after a cold login. If the wrong positions have already been saved, back up the Titan profile, move a single bar back and check the next login. |
| RestedXP reset sends the arrow out of reach | QA10d moves the provider's default arrow to Mainhand and keeps the original default in the profile. | Use RestedXP's reset once if an older custom position is inaccessible. Custom anchors stay under RestedXP's control. |

## Evidence for the reports

[Provider measurements](qa10d-providers.csv) cover sessions 18–28. These were separate tests with the two temporary providers and no OpenMap. The observer recorded two Blizzard settings errors in the reduced set, including the Offhand-disabled control. They involved SpellActivationOverlay.lua line 37 and Blizzard_Settings.lua line 669 at VARIABLES_LOADED. No blocked action or Offhand resilience fault was observed. Neither error has been attributed to Offhand.

### World Map

The workspace default is `workspaceMapScale = "AUTO"` in Core/Config.lua. Earlier map settings already documented fixed percentages. With the reserved map zone the window was 1945.33 × 1003.68. The physical drag did not register. For a repeatable comparison the observer removed the temporary zone assignment and invoked the live drop handler on the native map. At 12:48:31 a free workspace drop produced 2528.50 × 1304.56 at Auto-Fit. At 100%, the map was 1358.44 × 700.88 after crossing back to Mainhand and dropping on the workspace again. Reload retained that size. The test did not measure OpenMap memory or CPU usage.

### Three displays

The Companion constructs a rectangular backing window and clips it to the selected displays. The new CompanionThirdMonitor case used Win32 regions, two stacked 3440 × 1440 displays, and a 2160 × 3840 TV at the left with top offsets of −2400, −1200 and 0. Tests checked the exclusion of the upper ultrawide, including each row along both edges. Both x86 and x64 passed 4375 checks each across the suite. This is simulated topology. The physical test used a 2560 × 1440 game display and a taller 1440 × 2560 workspace to the right, with an unselected landscape display to the left.

### Titan Panel

Tested [Titan Panel 9.3.7](https://www.curseforge.com/wow/addons/titan-panel/files/9656248) core at scale 1 without TitanOffhand. The standard bar covered x = 2560–5120 on right Mainhand and 0–2560 on left Mainhand. Temporary short bars at x = 4134.37, 1050 and 2874.37 retained their coordinates after disabling and re-enabling Offhand and switching sides. On the narrower 4000-pixel client, the first bar's previous position was physically outside the window. It moved to the right edge. The other bars stayed within two pixels.

The [earlier forced-clamp test](../../../Bridges/Titan/README.md) exercised transient bounds. A genuine reduction in usable width should still clamp a bar. Offhand has no way to reconstruct an earlier position from an already overwritten Titan profile. No speculative change to Titan placement was made.

### RestedXP

[RestedXP 4.11.48](https://www.curseforge.com/wow/addons/restedxp-guide/files/10685773) resets RXPG_ARROW to TOP. Local 4.11.37 source used CENTER plus 200. The bridge requires matching provider frame identities, UIParent ownership and a supported save hook. It removes its own displacement only from a matching save. Tests also cover the older reset, user offsets, provider ownership loss, scale changes and removing the span.

- Session 22 with Offhand disabled put the arrow at x = 2560 on the seam. With QA10d it centered at x = 3840 or 1280 depending on Mainhand. The provider stored TOP (0, 0). A custom TOP (117, −143) survived reload.
- Switching to the tall workspace produced a 4000 × 2560 client. During transition the frame center was (2000, 2525.87), above the visible game. After the required reload it was (1280, 1419), 21 pixels below the game display's top. Reset and another reload retained that placement.
- The observer exercised the provider's reset and frame preview. There was no active quest waypoint. This verifies frame geometry and persistence, without establishing the appearance of a live directional arrow.

## Regression evidence

[Workspace and bag measurements](qa10d-workspace.csv) cover the normal configuration and controlled changes in sessions 1–17. All 284 observations had zero current-session BugGrabber errors, blocked or forbidden actions and resilience issues.

- **Backpack.** B opened the native combined bag at 12:32:05. Re-enabling Baganator 879 with Syndicator 296 transferred the open state by 12:32:15 before further bag input. With keep-open enabled, B left it in place. The close button closed both views and they stayed closed through reload. B reopened the same rectangle. The test restored the original option.
- **Workspace.** The map, quest pane, Baganator, Chattynator 251 and temporary Character panel matched across an ordinary reload and after interrupting restoration at 12:34:17. The client exited at 12:34:40 (PID 35596). After Battle.net relaunched Forever (PID 36264) and Companion spanned at character selection, all five rectangles matched at 12:36:57 and 12:37:07 before panel input. Character was above the map. Finder and Collections stayed closed.
- **Group Finder.** A temporary move through the live drop handler restored Finder above the map on reload. It stayed on the workspace after switching sides. An explicit close persisted. A cold login with Finder assigned was outside this test.
- **HUD recovery.** The backup panel released focus with Escape. Forever decoded the Modern export into 59 systems and re-encoded the disposable in-memory layout identically. Switching from Modern to existing layout 7 and back worked. This did not permanently import or save another layout.
- **Chattynator.** The assigned primary window stayed clear with alignment on. Removing its assignment temporarily exposed a saved custom anchor. On right Mainhand the map covered about 79 pixels of chat. On left Mainhand it overlapped the player. Restoring the workspace assignment cleared it. The test preserved custom coordinates.

[EllesmereUI measurements](qa10d-ellesmere.csv) cover sessions 29–36. All 126 observations were free of the errors tracked above. With EllesmereUI 10.2.7 and keyboard Modern, both Mainhand orientations passed with Align Gamepad Aim on and off. The checks covered visible bars 1–4, player, chat, tracker and the visible square minimap. The underlying Blizzard MinimapCluster is not a reliable proxy for the replacement map. The vertical bar ended about 7 pixels inside Mainhand. Chat cleared the player by over 73 pixels. The old geometry can remain visible between changing the span and the required `/reload`. Removing padding showed the bars across the seam during that interval.

## Evidence boundaries and cleanup

The strict compatibility run compared the installed addon with the tested archive and required current live receipts and unchanged providers. Both live scopes matched. The checker passed 312 Lua suites, six manifests and 290 runtime Lua files, with no pending reviews across 145 installed providers. All 110 Python tests passed. The temporary Titan and RestedXP installations are excluded from the final installed-provider count.

Rectangles in the CSV files use physical client pixels (left, bottom, width, height). Times are local. Only selected samples are exported. In the arrow column the enabled case records the two anchor names, offsets, center, visibility and saved point. The disabled control records physical x, unscaled UI y and visibility. Status starts with the BugGrabber count. Signals are blocked or forbidden actions and resilience issues. A missing control metric was not measured.

The active [backpack](../../../tests/compatibility/forever-backpack-release.json) and [workspace](../../../tests/compatibility/forever-workspace-restart.json) receipts cover this exact ZIP. The [previous backpack](forever-backpack-release-qa10c.json) and [previous workspace](forever-workspace-restart-qa10c.json) receipts are preserved.

QA10d remains installed. All 299 static addon files matched the ZIP. The observer and both temporary providers were removed, all 412 backed-up files matched and the original 22 addon selections and Companion preferences were restored. Forever was closed and Companion reopened.

Physical controller use, combat, merchant or bank interaction, detached chat tabs, permanent HUD import, character switches, MoveAny and the reporters' exact monitor and addon configurations remain unverified on this build.
