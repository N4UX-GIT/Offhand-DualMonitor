// `swift run OffhandCoreChecks` (build-app.sh runs it first): the Swift core must give exactly what the tested
// JavaScript core gives (tests/mac-helper.test.js keeps tests/fixtures/mac-helper current, and
// tests/mac-helper-topology.lua runs those files through the addon's own Viewport).
import Foundation
import OffhandCore

var failures = 0
var passes = 0
func check(_ ok: Bool, _ what: String) {
    if ok { passes += 1 } else { failures += 1; print("FAIL: \(what)") }
}

// the repo: Sources/OffhandCoreChecks/main.swift -> App -> macOS -> Companion -> repo
var repo = URL(fileURLWithPath: #filePath)
for _ in 0..<6 { repo.deleteLastPathComponent() }
func read(_ path: String) -> String? {
    (try? String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8))?
        .replacingOccurrences(of: "\r\n", with: "\n")
}

func D(_ n: Int, _ id: UInt32, _ name: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ s: Double) -> Display {
    Display(number: n, id: id, name: name, frame: ScreenRect(x: x, y: y, width: w, height: h), scale: s, isPrimary: x == 0 && y == 0)
}
// the same layouts as tests/mac-helper.test.js
let pair = [D(1, 1, "Left", 0, 0, 1920, 1080, 1), D(2, 2, "Right", 1920, 0, 1920, 1080, 1)]
let retinaPortrait = [D(1, 69733378, "L28u-30", 0, 0, 1920, 1080, 2), D(2, 731402, "LG ULTRAGEAR", -1080, 0, 1080, 1920, 1)]
let stacked = [D(1, 10, "Main", 0, 0, 1920, 1080, 1), D(2, 11, "Top", 200, 1080, 2560, 1440, 1)]
let when = "2026-11-13T00:00:00Z"

do {
    let p = try Planner.plan(displays: pair, mainhand: 2, workspace: 1)
    check(p.physicalWidth == 3840 && p.physicalHeight == 1080, "pair: canvas 3840x1080")
    check(p.game == PixelRect(x: 1920, y: 0, width: 1920, height: 1080), "pair: game rect")
    check(p.workspaceRect == PixelRect(x: 0, y: 0, width: 1920, height: 1080), "pair: workspace rect")

    let r = try Planner.plan(displays: retinaPortrait, mainhand: 1, workspace: 2)
    check(r.scale == 2 && r.mixedScale, "retina: drawn at 2x, mixed scales flagged")
    check(r.physicalWidth == 6000 && r.physicalHeight == 3840, "retina: canvas 6000x3840")
    check(r.game == PixelRect(x: 2160, y: 0, width: 3840, height: 2160), "retina: game rect")

    let t = try Planner.plan(displays: stacked, mainhand: 1, workspace: 2, titleBar: 28)
    check(t.physicalHeight == 2492, "title bar off the top")
    check(t.workspaceRect == PixelRect(x: 200, y: 1080, width: 2560, height: 1412), "title bar: workspace's top under it")

    // where macOS really put the window (Accessibility read-back), not where asked
    let moved = try Planner.plan(displays: pair, mainhand: 1, workspace: 2, frame: ScreenRect(x: 0, y: 0, width: 3840, height: 1050))
    check(moved.physicalHeight == 1050 && moved.game.height == 1050, "a clamped window: the topology follows it")
} catch {
    check(false, "planning threw: \(error)")
}

let refusals: [(Int, Int, PlanError)] = [(1, 1, .sameDisplay), (3, 1, .noMainhand), (1, 9, .noWorkspace)]
for (mainhand, workspace, expected) in refusals {
    do {
        _ = try Planner.plan(displays: pair, mainhand: mainhand, workspace: workspace)
        check(false, "refuses \(expected)")
    } catch let e as PlanError {
        check(e == expected, "refuses \(expected)")
    } catch {
        check(false, "refuses \(expected): \(error)")
    }
}

// the files: identical to the JavaScript core's, which the addon's own validator accepts
let cases: [(String, [Display], Int, Int, Double)] = [
    ("pair", pair, 2, 1, 0),
    ("retina-portrait", retinaPortrait, 1, 2, 28),
    ("portrait-main", retinaPortrait, 2, 1, 0),
    ("stacked", stacked, 1, 2, 28),
]
for (name, displays, mainhand, workspace, bar) in cases {
    guard let fixture = read("tests/fixtures/mac-helper/\(name).lua") else {
        check(false, "fixture \(name).lua missing (run from the repo's Companion/macOS/App)")
        continue
    }
    do {
        let p = try Planner.plan(displays: displays, mainhand: mainhand, workspace: workspace, titleBar: bar)
        let lua = TopologyWriter.lua(p, generatedAt: when, version: "macOS helper 0.1.0")
        check(lua.replacingOccurrences(of: "\r\n", with: "\n") == fixture, "\(name).lua matches the JavaScript core's")
        check(!lua.replacingOccurrences(of: "\r\n", with: "").contains("\n"), "\(name).lua: CRLF throughout")
    } catch {
        check(false, "\(name): \(error)")
    }
}

check(TopologyWriter.inert.replacingOccurrences(of: "\r\n", with: "\n") == read("Core/CompanionTopology.lua"),
      "restore writes the addon's packaged inert file")
check(!TopologyWriter.looksLikeRelease(TopologyWriter.appVersion), "the app's label never reads as an old release")
check(TopologyWriter.looksLikeRelease("2.1.7") && TopologyWriter.looksLikeRelease("v2.1.5"), "release numbers recognised")
check(TopologyWriter.luaString("Dell \"U2720Q\" \\ 2") == "\"Dell \\\"U2720Q\\\" \\\\ 2\"", "Lua escaping")

// Accessibility's coordinates: from the primary display's top-left, y down
check(ScreenRect(x: -1080, y: 0, width: 3000, height: 1920).topLeft(primaryHeight: 1080) == ScreenRect(x: -1080, y: -840, width: 3000, height: 1920),
      "Accessibility coordinates")
check(ScreenRect.fromTopLeft(ScreenRect(x: -1080, y: -840, width: 3000, height: 1920), primaryHeight: 1080) == ScreenRect(x: -1080, y: 0, width: 3000, height: 1920),
      "and back")

// the addon's TOC
let toc = "## Interface: 16001\n## Version: 2.1.5\n## X-Offhand-Topology-Schemas: 1,2,3\n## X-Offhand-Max-Workspaces: 3\n"
let st = AddonInstall.status(fromTOC: toc, coreExists: true)
check(st.installed && st.version == "2.1.5" && st.schemas == [1, 2, 3] && st.maxWorkspaces == 3 && st.supportsDualDisplay, "TOC read")
check(!AddonInstall.status(fromTOC: nil, coreExists: false).installed, "not installed")
if let real = read("Offhand_Forever.toc") {
    check(AddonInstall.status(fromTOC: real, coreExists: true).supportsDualDisplay, "the repo's own Forever TOC")
}

checkSingleDisplayLayouts()
checkMultiWorkspaceLayouts()
checkMultiWorkspaceBridge()
checkLayoutPresets()
checkClientSelection()
checkWindowTrials()
checkDelayedWindowPlacement()
check(Display.colorDiagnostics(current: 1, potential: 1, colorSpace: "sRGB")
      == "AppKit EDR headroom current 1.0x, potential 1.0x, screen color space sRGB", "standard display headroom")
check(Display.colorDiagnostics(current: 1, potential: 4, colorSpace: nil)
      == "AppKit EDR headroom current 1.0x, potential 4.0x, screen color space unavailable",
      "available headroom can be lower than a display's potential")
check(Display.colorDiagnostics(current: 1.25, potential: 4, colorSpace: "Display P3")
      .contains("current 1.25x, potential 4.0x"), "available extended display headroom")
check(Display.colorDiagnostics(current: .nan, potential: 0, colorSpace: " ")
      == "AppKit EDR headroom current unavailable, potential unavailable, screen color space unavailable",
      "unusable display readings stay unknown")
check(Display.colorDiagnostics(current: 1, potential: .infinity, colorSpace: nil)
      .contains("current 1.0x, potential unavailable"), "one unusable reading preserves the other")
checkWindowReadback()
checkWindowCoverage()
checkManagedVirtualDisplay()
checkProjectionSourceSizing()
checkProjectionTiming()
checkNativeDisplayConfirmation()
checkDisplayDisconnect()
checkForeverRecovery()
checkForeverExitWatch()
checkGraphicsRecovery()
checkManagedTopology()
check(TitleBarHeight.points(sdkName: "macosx15.2", systemStandard: 32) == 28, "macOS 15 SDK keeps 28 pt title bar on Tahoe")
check(TitleBarHeight.points(sdkName: "macosx14.5", systemStandard: 32) == 28, "macOS 14 SDK keeps 28 pt title bar on Tahoe")
check(TitleBarHeight.points(sdkName: "macosx26.0", systemStandard: 32) == 32, "macOS 26 SDK uses 32 pt title bar on Tahoe")
check(TitleBarHeight.points(sdkName: "macosx15.2", systemStandard: 28) == 28, "pre-Tahoe 28 pt system standard unchanged")
check(TitleBarHeight.points(sdkName: nil, systemStandard: 32, assumeCompatibilityWhenUnknown: true) == 28,
      "unknown SDK falls back to 28 pt compatibility chrome when requested")
check(TitleBarHeight.points(sdkName: nil, systemStandard: 32, assumeCompatibilityWhenUnknown: false) == 32,
      "unknown SDK keeps system standard when compatibility assumption is off")
print("OffhandCoreChecks: \(passes) passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
