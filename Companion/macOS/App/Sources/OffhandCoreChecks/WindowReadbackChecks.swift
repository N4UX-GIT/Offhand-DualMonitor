import OffhandCore

func checkWindowReadback() {
    checkStackedWindowReadback()
    let left = Display(number: 1, id: 42, name: "Left", frame: ScreenRect(x: -1280, y: 0, width: 1280, height: 900),
                       scale: 1, isPrimary: false, persistentID: "left")
    let right = Display(number: 2, id: 54, name: "Right", frame: ScreenRect(x: 0, y: 0, width: 1920, height: 900),
                        scale: 1, isPrimary: true, persistentID: "right")
    let screens = [left, right]
    let areas = [
        left.id: ScreenRect(x: -1280, y: 32, width: 1280, height: 844),
        right.id: ScreenRect(x: 0, y: 32, width: 1920, height: 844)
    ]
    do {
        let desired = try Planner.plan(displays: screens, mainhand: 2, workspace: 1, titleBar: 22)
        check(desired.pixelSummary.contains("1.67x Mainhand"), "canvas to Mainhand area")
        check(desired.windowComparison(frame: right.frame, displays: screens)?.contains("1123840 pixels") == true,
              "planned change uses drawable areas")
        let shifted = ScreenRect(x: desired.frame.x + 12, y: desired.frame.y,
                                 width: desired.frame.width - 12, height: desired.frame.height - 8)
        let report = desired.diagnosticLines(observedFrame: shifted) { _ in throw PlanError.windowCoverage }
        check(report.contains(where: { $0.contains("12/8/0/0 px") }), "signed desktop edge shortfalls")
        let dockAdjusted = ScreenRect(x: -1280, y: 32, width: 3200, height: 844)
        let result = try desired.readingWindow(dockAdjusted, on: screens, workAreas: areas)
        check(result.frame == dockAdjusted && result.physicalWidth == 3200 && result.physicalHeight == 822 &&
              result.game == PixelRect(x: 1280, y: 0, width: 1920, height: 822) &&
              result.workspaceRect == PixelRect(x: 0, y: 0, width: 1280, height: 822),
              "manual readback uses the observed frame and title bar")

        let regions = MultiWorkspaceLayout(game: RegionSelection(displayID: "right"), workspaces: [
            NamedWorkspace(id: "A", area: RegionSelection(displayID: "left", rect: PixelRect(x: 0, y: 0, width: 640, height: 900))),
            NamedWorkspace(id: "B", area: RegionSelection(displayID: "left", rect: PixelRect(x: 640, y: 0, width: 640, height: 900)))
        ], primaryWorkspace: "B")
        var custom = try Planner.plan(displays: screens, mainhand: 2, workspace: 1, titleBar: 22, layout: .regions(regions))
        custom.profileID = "00112233445566778899aabbccddeeff"
        custom.profileName = "MacBook"
        let measured = try custom.readingWindow(dockAdjusted, on: screens, workAreas: areas)
        check(measured.schema == 3 && measured.profileID == custom.profileID && measured.profileName == custom.profileName &&
              measured.primaryWorkspace == "B" && measured.regions.map(\.id) == ["A", "B"] &&
              measured.regions.allSatisfy { $0.rect.height == 822 },
              "measured custom layout keeps both workspaces, primary and saved profile")

        func refuses(_ observed: ScreenRect, _ available: [Display], _ visible: [UInt32: ScreenRect], _ reason: String) {
            do {
                _ = try desired.readingWindow(observed, on: available, workAreas: visible)
                check(false, reason)
            } catch PlanError.windowCoverage { check(true, reason) }
            catch { check(false, "Unexpected readback error for \(reason): \(error)") }
        }
        refuses(ScreenRect(x: -5, y: 32, width: 1925, height: 844), screens, areas, "refuse a sliver of a workspace")
        refuses(ScreenRect(x: -2000, y: 32, width: 3920, height: 844), screens, areas, "refuse a frame outside selected bounds")
        refuses(dockAdjusted, screens, [right.id: areas[right.id]!], "refuse a missing work area")
        refuses(dockAdjusted, [right], areas, "refuse a disconnected selected display")
    } catch { check(false, "window readback failed: \(error)") }
}

private func checkStackedWindowReadback() {
    // Synthetic desktop: the upper monitor is slightly taller than the Retina panel below it.
    // Its title bar reverses which screen holds most of the drawable content. A third display is beside them.
    let laptop = Display(number: 1, id: 11, name: "Laptop", frame: ScreenRect(x: 0, y: 0, width: 1728, height: 1080),
                         scale: 2, isPrimary: true, persistentID: "lower")
    let upper = Display(number: 2, id: 22, name: "External", frame: ScreenRect(x: 0, y: 1080, width: 1728, height: 1090),
                        scale: 1, isPrimary: false, persistentID: "upper")
    let tablet = D(3, 33, "Side display", 1728, 0, 1024, 768, 2)
    let displays = [laptop, upper, tablet]
    let workAreas = [laptop.id: ScreenRect(x: 0, y: 24, width: 1728, height: 1056),
                     upper.id: ScreenRect(x: 0, y: 1080, width: 1728, height: 1066)]
    do {
        let borderless = try Planner.plan(displays: displays, mainhand: 2, workspace: 1)
        let desired = try Planner.plan(displays: displays, mainhand: 2, workspace: 1, titleBar: 32)
        check(borderless.scale == 1 && desired.scale == 2 && desired.physicalWidth == 3456 && desired.physicalHeight == 4276,
              "stacked estimate follows the display holding most drawable content")
        check(desired.frame.topLeft(primaryHeight: laptop.frame.height) == ScreenRect(x: 0, y: -1090, width: 1728, height: 2170),
              "a span above the primary has a negative AX y in points")
        let config = MultiWorkspaceLayout(game: RegionSelection(displayID: "upper"),
                                          workspaces: [NamedWorkspace(id: "A", area: RegionSelection(displayID: "lower"))],
                                          primaryWorkspace: "A")
        let custom = try Planner.plan(displays: displays, mainhand: 2, workspace: 1, titleBar: 32, layout: .regions(config))
        check(custom.scale == desired.scale && custom.game == desired.game && custom.workspaceRect == desired.workspaceRect,
              "named and standard vertical workspaces agree on mixed-scale pixels")
        check(desired.windowComparison(frame: desired.frame, displays: displays)?.contains("Planned change: 0 pixels.") == true
              && WindowCoverage.fields(outer: desired.frame, titleBar: 32, displays: displays)?.hasPrefix("width=3456,height=4276,") == true,
              "window coverage and diagnostics use the same measured drawable area")
        let measured = try desired.readingWindow(ScreenRect(x: 0, y: 24, width: 1728, height: 2122), on: displays, workAreas: workAreas)
        check(measured.scale == 2 && measured.physicalHeight == 4180 &&
              measured.workspaceRect == PixelRect(x: 0, y: 0, width: 3456, height: 2112) &&
              measured.game == PixelRect(x: 0, y: 2112, width: 3456, height: 2068),
              "stacked readback accounts for Dock and menu bar at the outer edges")
        for frame in [laptop.frame, upper.frame, ScreenRect(x: 0, y: 1060, width: 1728, height: 1090)] {
            do {
                _ = try desired.readingWindow(frame, on: displays, workAreas: workAreas)
                check(false, "a window snapped to one stacked display must not publish the dual layout")
            } catch PlanError.windowCoverage {
                check(true, "refuse a single-display window or a narrow strip across the vertical seam")
            }
        }
    } catch { check(false, "stacked readback failed: \(error)") }
}
