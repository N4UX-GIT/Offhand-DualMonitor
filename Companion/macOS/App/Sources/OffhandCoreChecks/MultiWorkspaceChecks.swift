import Foundation
import OffhandCore

func checkMultiWorkspaceLayouts() {
    func display(_ n: Int, _ id: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ s: Double = 1) -> Display {
        Display(number: n, id: UInt32(n), name: id, frame: ScreenRect(x: x, y: y, width: w, height: h),
                scale: s, isPrimary: n == 1, persistentID: id)
    }
    func area(_ id: String, _ x: Int, _ y: Int, _ w: Int, _ h: Int) -> RegionSelection {
        RegionSelection(displayID: id, rect: PixelRect(x: x, y: y, width: w, height: h))
    }
    func make(_ game: RegionSelection, _ work: RegionSelection, id: String = "A") -> MultiWorkspaceLayout {
        MultiWorkspaceLayout(game: game, workspaces: [NamedWorkspace(id: id, area: work)], primaryWorkspace: id)
    }
    func plan(_ l: MultiWorkspaceLayout, _ ds: [Display], bar: Double = 0, scale: Double? = nil,
              frame: ScreenRect? = nil) throws -> SpanPlan {
        try Planner.plan(displays: ds, mainhand: -1, workspace: -1, titleBar: bar, scale: scale, frame: frame, layout: .regions(l))
    }
    func refuses(_ msg: String, _ operation: () throws -> SpanPlan) {
        do { _ = try operation(); check(false, "accepted " + msg) }
        catch is MultiWorkspaceLayout.Problem { check(true, "refused " + msg) }
        catch { check(false, "unexpected error for \(msg): \(error)") }
    }
    let main = display(7, "main", -1280, -200, 1280, 900, 2)
    let right = display(3, "right", 120, -200, 640, 900)
    let pair = make(RegionSelection(displayID: "main"), RegionSelection(displayID: "right"))
    let wide = display(4, "wide", -1600, 100, 1600, 1200, 1.5)
    let fractional = make(area("wide", 0, 0, 1601, 1800), area("wide", 1601, 0, 799, 1800))
    let inside = display(1, "desk", 0, 0, 2720, 960)
    let row = MultiWorkspaceLayout(game: area("desk", 80, 120, 1280, 720),
                                   workspaces: [NamedWorkspace(id: "A", area: area("desk", 1360, 120, 640, 720)),
                                                NamedWorkspace(id: "B", area: area("desk", 2000, 120, 640, 720))],
                                   primaryWorkspace: "B")
    do {
        let gap = try plan(pair, [right, main], bar: 28)
        check(gap.schema == 2 && gap.mixedScale && gap.selectedDisplays.map(\.id) == [main.id, right.id],
              "schema 2 resolves physical roles across session numbers and discovery order")
        check(gap.frame == ScreenRect(x: -1280, y: -200, width: 2040, height: 900) &&
              gap.physicalWidth == 4080 && gap.physicalHeight == 1744 && gap.workspaceRect.x == 2800,
              "mixed Retina and physical monitor void use a single drawable scale")
        let fractionalPlan = try plan(fractional, [wide], scale: 1)
        check(fractionalPlan.schema == 3 && fractionalPlan.game.width == 1067 &&
              fractionalPlan.workspaceRect.x == 1067 && fractionalPlan.workspaceRect.width == 533,
              "fractional native edges meet after common-scale rounding")
        let actual = try plan(row, [inside], bar: 28, frame: ScreenRect(x: 80, y: 140, width: 2560, height: 690))
        check(actual.schema == 3 && actual.regions.count == 2 && actual.primaryWorkspace == "B" &&
              actual.workspaceRect == actual.regions[1].rect && actual.physicalHeight == 662,
              "actual frame and title bar determine the schema 3 primary workspace")
        check(actual.selectedDisplays.count == 1 && actual.displayRect(inside) == PixelRect(x: -80, y: -140, width: 2720, height: 960),
              "shared-display metadata keeps signed monitor extents outside the cropped window")
        let requested = try plan(row, [inside], bar: 28)
        func report(_ observed: ScreenRect?) -> String {
            requested.diagnosticLines(observedFrame: observed) { try plan(row, [inside], bar: 28, frame: $0) }
                .joined(separator: "\n")
        }
        let readback = report(actual.frame)
        check(readback.contains("from the observed window") && readback.contains("2560 x 662 px at 1x")
              && readback.contains("Workspace B (primary) on display 1, x = 1920, y = 0, width = 640, height = 662"),
              "diagnostics distinguish the adjusted canvas and report the primary workspace's pixel bounds")
        let missing = report(nil)
        check(missing.contains("from the requested window") && missing.contains("2560 x 692 px")
              && !missing.contains("from the observed window"), "missing readback reports only the preview")
        let mismatch = report(ScreenRect(x: 150, y: 150, width: 1800, height: 720))
        check(mismatch.contains("Observed window cannot fit") && mismatch.contains("from the requested window"),
              "unusable readback explains why diagnostics fall back to planned regions")
        let json = try JSONEncoder().encode(SpanLayout.regions(row))
        let restored = try JSONDecoder().decode(SpanLayout.self, from: json)
        check(restored == .regions(row), "multi-workspace settings retain IDs, geometry and primary role")
    } catch { check(false, "custom planning failed: \(error)") }

    refuses("unselected desktop inside a monitor gap") {
        try plan(pair, [main, right, display(8, "unselected", 0, -200, 120, 900)])
    }
    refuses("desktop hole between regions on a real display") {
        try plan(make(area("desk", 0, 0, 1280, 960), area("desk", 1300, 0, 640, 960)), [inside])
    }
    refuses("overlapping workspace and game") {
        try plan(make(area("desk", 0, 0, 1280, 960), area("desk", 1200, 0, 640, 960)), [inside])
    }
    refuses("unreadable or ambiguous persistent display identity") {
        try plan(pair, [main, right, display(8, "right", 4000, 1000, 600, 900)])
    }
    refuses("horizontal clamp") { try plan(row, [inside], frame: ScreenRect(x: 81, y: 120, width: 2559, height: 720)) }
    refuses("readback extending into the desktop") { try plan(row, [inside], frame: ScreenRect(x: 80, y: 119, width: 2560, height: 721)) }
    refuses("workspace with under 600 drawable pixels after title bar") { try plan(row, [inside], bar: 121) }
    refuses("custom span exceeding the addon area budget") {
        try plan(make(area("x", 0, 0, 960, 600), area("x", 960, 0, 3000, 600)), [display(6, "x", 0, 0, 3960, 600)])
    }
    refuses("reserved region ID") { try plan(make(area("desk", 0, 0, 1280, 960), area("desk", 1280, 0, 640, 960), id: "game"), [inside]) }
    refuses("unbounded saved rectangle") { try plan(make(area("desk", Int.max, 0, 1280, 960), area("desk", 1280, 0, 640, 960)), [inside]) }
    var bad = row
    bad.primaryWorkspace = "unknown"
    refuses("missing primary") { try plan(bad, [inside]) }
    bad = row
    bad.workspaces[1].id = "A"
    refuses("duplicate ID") { try plan(bad, [inside]) }
    bad = row
    bad.workspaces += row.workspaces
    refuses("more than three workspaces") { try plan(bad, [inside]) }
}
