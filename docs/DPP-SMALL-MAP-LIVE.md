# DPP small map across display changes

[Frame and canvas measurements](DPP-SMALL-MAP-LIVE.csv) · [Resize and replay timing](DPP-SMALL-MAP-INTERVALS.csv) · [Earlier HUD pass](HUD-SETTLE-LIVE.md)

## What went wrong

The original report missed the last switch from DaylightUI to DPP. In candidate 80 all 20 samples from 288 through 307 showed a correctly placed frame with no map inside it. The terrain ended at x2504 and the visible area started at x2600. That 96 px gap persisted for at least 51 seconds, including both editors. The native horizontal scroll was 1054.552 when the position and zoom called for 605.455.

The bridge previously checked the canvas three times after resizing. Even a check skipped during a zoom counted. Once those checks expired, a later displacement could persist. Candidate 81 limited unsuccessful writes instead. The DaylightUI switch then exposed another problem. The child rectangle was correct but the native offset remained stale (samples 48–64). The replay's precondition caught this at sample 58 and stopped before writing. The recorded assertion came from the temporary helper.

Candidate 82 compares both the visible child position and the native normalized scroll with DPP's current pan on the existing bridge refresh. It only realigns an affected axis, tolerates subpixel differences and stops after three unsuccessful corrections. A healthy reading, new display geometry or closing the map clears the retry count. It leaves zoom, follow targets and user placement intact. No new timer or third-party addon change was needed.

## Live results on 82

Forever 1.60.1.71542, DefaultUI++ 0.8.5, Offhand 2.1.5-beta.53 and Companion 2.1.9-beta.9. The test character remained in Stormwind. The maximized single client had a 2560 × 1369 drawable area. Companion spanned two 2560 × 1440 displays with Mainhand on the right. The observer recorded the temporary smaller size during restore before maximizing. The run used existing layouts, the visible restore prompt, the normal map key and temporary QA bindings for editor checks, layout selection, reloads and the controlled offset replay.

| Check | Observed outcome |
| --- | --- |
| Span with the small map open | The viewport was fully covered in samples 82–91, including before and after accepting the saved HUD. |
| World map, reopen and reload | The small map hid while the world map was open (95), returned at the same zoom (96), and stayed covered through reload (97–99). DPP briefly followed a different pan during loading. |
| DaylightUI to DPP and span again | The terrain and native scroll agreed before and after approval. Both editors opened and closed twice with the viewport covered (117–126 and 128–134). The switch used Modern on single. The older 80 run had used the DaylightUI single layout. |
| Deliberate fault | The helper set the old horizontal offset only on the expected unprotected zone canvas. Samples 92 and 127 reproduced the 96 px gap. The bridge repaired it in 201 and 199 ms respectively, before the helper's two-second fallback. |
| Restore and maximize | The viewport returned to x38 on single, with its full 479 × 319 area covered and Modern active (141). |

Of the 52 selected candidate 82 snapshots, 49 had full coverage, two were deliberate faults and one was intentionally hidden. The event trace also caught one initial resize update with the entire populated window at x34 before it reached x2594 on the next update 269 ms later. The second span first read x2594. Update intervals include resize stalls. They cannot establish the visible duration or exclude a one-frame flash.

The snapshot CSV uses physical pixels, with signed overlap showing gaps as negative values. Scroll offsets are native canvas units, pan is normalized and the zoom column is the target scale. Each candidate uses its own sample IDs. QA2 accepts the restore prompt, QA3 attempts a fault replay, QA4 changes the active suite on single, and QA11 restores Modern. The timing CSV resets elapsed time for each selected interval. The snapshots omit intermediate login readings.

## Verification and cleanup

The final run passed Lua 5.1 validation of six manifests, 297 Lua suites, 18 compatibility checker tests and four bridge audit tests. The [focused regression](../tests/bridge-dpp-small-map.lua) covers delayed offsets, native and displayed drift independently, a hidden scroll frame, zooming, prolonged panning, ignored writes, rounding, user placement and restore. Other display configurations received offline coverage only. Combat, gamepad, other zones and other map owners were outside this live pass. OpenMap and Questie were disabled. Previous backpack and workspace restart release receipts still require retesting.

The checked client logs contained no Lua error lines. All five starting layout exports matched at the end. WoW was closed, the helper was removed, and all 82 backed-up settings files matched their original hashes. Offhand and DPP remained enabled. The private candidate was verified against the installed addon with the normal generated state exclusions.

Branch `codex/dpp-display-change`, candidate `hud-recovery-82`, ZIP SHA-256 `E13187230A319A316521352D0BC6080B69E0E3E3569E9F120D68800DD677152D`.
