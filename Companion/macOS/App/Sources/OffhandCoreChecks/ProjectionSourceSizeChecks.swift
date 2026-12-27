import Foundation
import OffhandCore

func checkProjectionSourceSizing() {
    func monitor(_ id: UInt32, _ frame: ScreenRect, scale: Double = 1) -> Display {
        Display(number: Int(id), id: id, name: "Panel", frame: frame, scale: scale, isPrimary: id == 1)
    }
    let left = monitor(2, ScreenRect(x: -641, y: -1080, width: 1920, height: 1080))
    let right = monitor(3, ScreenRect(x: 1279, y: -1080, width: 1920, height: 1080))
    let ultra = monitor(1, ScreenRect(x: 0, y: 0, width: 3440, height: 1440))
    let offset = monitor(2, ScreenRect(x: -1920, y: 154, width: 1920, height: 1080))

    func verify(_ outputs: [Display], main: UInt32, work: UInt32, sourceWidth: Int,
                gameWidth: Int, workspaceWidth: Int, equal: Bool) throws {
        let size = try ProjectionSourceSize(displays: outputs, mainhandID: main, workspaceID: work, titleBar: 32)
        check(size.mode.width == sourceWidth && size.mode.height == 1112, "size from selected output pixels")
        check(size.workspaceWidth == workspaceWidth && !size.gameOnLeft, "preserve the two role widths and game side")
        check(size.setupInstructions.contains(equal ? "Split a display" : "Part of a display"), "matching Setup mode")
        let frame = ScreenRect(x: 6000, y: 180, width: Double(size.mode.width), height: Double(size.mode.height))
        let source = monitor(4, frame)
        let layout: SpanLayout = equal ? .split(gameOnLeft: size.gameOnLeft) :
            .partial(occupiedWidth: size.mode.width, workspaceWidth: size.workspaceWidth, occupiedRight: false, gameOnLeft: size.gameOnLeft)
        let plan = try Planner.plan(displays: outputs + [source], mainhand: 4, workspace: 4, titleBar: 32, layout: layout)
        let readback = try plan.readingWindow(frame, on: outputs + [source], workAreas: [source.id: frame])
        check(readback.physicalWidth == sourceWidth && readback.physicalHeight == 1080, "1x source canvas excludes the title bar")
        check(readback.game == PixelRect(x: workspaceWidth, y: 0, width: gameWidth, height: 1080) &&
              readback.workspaceRect == PixelRect(x: 0, y: 0, width: workspaceWidth, height: 1080), "both projector crops")
    }
    do {
        let upper = monitor(1, ScreenRect(x: 0, y: 0, width: 2560, height: 1080))
        let native = monitor(4, ScreenRect(x: 2560, y: 0, width: 3840, height: 1108))
        let screens = [upper, native]
        let areas = [native.id: native.frame]
        let split = try Planner.plan(displays: screens, mainhand: 4, workspace: 4, titleBar: 28,
                                     layout: .split(gameOnLeft: false))
        let observed = ScreenRect(x: 2560, y: 0, width: 3834, height: 1108)
        let measured = try split.readingWindow(observed, on: screens, workAreas: areas, nativeSourceID: native.id)
        check(split.alreadyPlaced(observed, on: screens, workAreas: areas, nativeSourceID: native.id),
              "a second direct span or test reuses a valid 3834-wide native window")
        check(!split.alreadyPlaced(observed, on: screens, workAreas: areas, nativeSourceID: nil),
              "a physical split cannot reuse a six-point shortfall")
        let reserved = ScreenRect(x: 2560, y: 0, width: 3840, height: 1077)
        let clipped = ScreenRect(x: 2560, y: 0, width: 3724, height: 1077)
        let hint = split.nativeMenuHint(workArea: reserved, sourceID: native.id)
        check(hint?.contains("31 pt") == true && hint?.contains("Always") == true,
              "offer menu bar guidance for a top inset on the native source")
        check(split.nativeMenuHint(workArea: reserved, sourceID: nil) == nil &&
              split.nativeMenuHint(workArea: native.frame, sourceID: native.id) == nil,
              "no menu bar warning on physical or full-height areas")
        check(!split.alreadyPlaced(clipped, on: screens, workAreas: [native.id: reserved], nativeSourceID: native.id) &&
              (try? split.readingWindow(clipped, on: screens, workAreas: [native.id: reserved], nativeSourceID: native.id)) == nil,
              "a 3724x1077 window is still unsafe to publish")
        check(measured.frame == observed && measured.mainhand == native &&
              measured.physicalWidth == 3834 && measured.physicalHeight == 1080,
              "native split keeps the source identity and measured drawable size")
        check(measured.game == PixelRect(x: 1917, y: 0, width: 1917, height: 1080) &&
              measured.workspaceRect == PixelRect(x: 0, y: 0, width: 1917, height: 1080),
              "both crops end inside the measured game window")
        let lua = TopologyWriter.lua(measured, generatedAt: "test")
        check(lua.contains("physicalWidth = 3834, physicalHeight = 1080") &&
              lua.contains("game = { x = 1917, y = 0, width = 1917, height = 1080 }"),
              "publish measured geometry to the addon and input helper")
        check((try? split.readingWindow(observed, on: screens, workAreas: areas)) == nil,
              "physical splits still require the requested width")
        for x in [2560.0, -4471.0] {
            let source = monitor(4, ScreenRect(x: x, y: 0, width: 3840, height: 1108))
            let monitors = [upper, source]
            let work = [source.id: source.frame]
            let plan = try Planner.plan(displays: monitors, mainhand: 4, workspace: 4, titleBar: 28,
                                        layout: .split(gameOnLeft: false))
            for gap in 1...16 {
                let width = 3840 - gap
                let rect = ScreenRect(x: x, y: 0, width: Double(width), height: 1108)
                let read = try plan.readingWindow(rect, on: monitors, workAreas: work, nativeSourceID: 4)
                check(read.physicalWidth == width && read.physicalHeight == 1080 &&
                      read.workspaceRect == PixelRect(x: 0, y: 0, width: width / 2, height: 1080) &&
                      read.game == PixelRect(x: width / 2, y: 0, width: width - width / 2, height: 1080),
                      "measured native split covers every column once")
                check(plan.alreadyPlaced(rect, on: monitors, workAreas: work, nativeSourceID: 4),
                      "repeat placement accepts the same measured width")
                if gap == 11 {
                    let file = TopologyWriter.lua(read, generatedAt: TopologyWriter.timestamp())
                    check(file.contains("physicalWidth = 3829, physicalHeight = 1080") &&
                          file.contains("game = { x = 1914, y = 0, width = 1915, height = 1080 }"),
                          "odd native window publishes measured canvas and seam")
                }
            }
        }
        for bad in [ScreenRect(x: 2560, y: 0, width: 3823, height: 1108),
                    ScreenRect(x: 2560, y: 0, width: 3829.5, height: 1108),
                    ScreenRect(x: 2560, y: 0, width: 3724, height: 1077),
                    ScreenRect(x: 2561, y: 0, width: 3834, height: 1108),
                    ScreenRect(x: 2560, y: 0, width: 3834, height: 1070)] {
            check((try? split.readingWindow(bad, on: screens, workAreas: areas, nativeSourceID: native.id)) == nil,
                  "native split rejects a larger shortfall, shift or height change")
        }
        let partial = try Planner.plan(displays: screens, mainhand: 4, workspace: 4, titleBar: 28,
            layout: .partial(occupiedWidth: 3840, workspaceWidth: 1920, occupiedRight: false, gameOnLeft: false))
        check((try? partial.readingWindow(observed, on: screens, workAreas: areas, nativeSourceID: native.id)) == nil,
              "a fixed-width native layout still requires its configured pixels")
        func prepared(_ height: Double, x: Double = 0, plan: SpanPlan? = nil, id: UInt32? = 4,
                      screen: Display? = nil, work: ScreenRect? = nil) -> ScreenRect? {
            (plan ?? split).nativeAspectPreparation(
                beforeAX: ScreenRect(x: x, y: 152, width: 2560, height: height), primaryHeight: 1080,
                displays: [screen ?? upper, native], workArea: work ?? native.frame, sourceID: id)
        }
        check(prepared(777) == ScreenRect(x: 0, y: 152, width: 2560, height: 748),
              "trim only the height of the 2560x777 start, preserving its AX origin")
        // The upper display starts at x=0. There is a 603-point gap to
        // the virtual source, with two physical displays below the gap.
        let virtual = monitor(4, ScreenRect(x: -4443, y: 0, width: 3840, height: 1108))
        let desktop = [upper, monitor(2, ScreenRect(x: -603, y: -1080, width: 1920, height: 1080)),
                       monitor(3, ScreenRect(x: 1317, y: -1080, width: 1920, height: 1080)), virtual]
        let nativePlan = try Planner.plan(displays: desktop, mainhand: 4, workspace: 4, titleBar: 28,
                                          layout: .split(gameOnLeft: false))
        var skipReason: String?
        func edgeStart(_ x: Double, y: Double = 196, width: Double = 2560,
                       extra: [Display] = []) -> ScreenRect? {
            let start = ScreenRect(x: x, y: y, width: width, height: 777)
            skipReason = nil
            return nativePlan.nativeAspectPreparation(beforeAX: start.topLeft(primaryHeight: 1080),
                primaryHeight: 1080, displays: desktop + extra, workArea: virtual.frame,
                sourceID: virtual.id, skipped: { skipReason = $0 })
        }
        check(edgeStart(-11) == ScreenRect(x: -11, y: 107, width: 2560, height: 748) && skipReason == nil,
              "preserve the starting AX position when the left edge is over empty space")
        check(edgeStart(-16) != nil && edgeStart(16) != nil && edgeStart(-17) == nil && edgeStart(17) == nil,
              "allow only small horizontal overhangs on either side")
        check(edgeStart(-11, y: -1) == nil && edgeStart(-11, y: 304) == nil &&
              edgeStart(-11, width: 2559) == nil && edgeStart(-11, width: 2561) == nil,
              "do not relax vertical bounds or accept a different window width")
        let adjacent = monitor(5, ScreenRect(x: -603, y: 0, width: 603, height: 1080), scale: 2)
        let original = ScreenRect(x: -11, y: 196, width: 2560, height: 777)
        check(edgeStart(-11, extra: [adjacent]) == nil && skipReason?.contains("edges") == true &&
              original.nativeStartDisplay(in: desktop) == upper &&
              original.nativeStartDisplay(in: desktop + [adjacent]) == nil,
              "a newly occupied gap blocks preparation and reuse of the overhanging original")
        check([748.0, 749, 750, 751].allSatisfy { prepared($0) == nil },
              "skip exact and already tolerated native drawable ratios")
        check(prepared(777, plan: partial) == nil && prepared(777, id: nil) == nil &&
              prepared(777, work: reserved) == nil && prepared(777, id: upper.id) == nil,
              "only full managed splits without a menu inset can prepare")
        check(prepared(777, x: 1) == nil && prepared(777, x: 2560) == nil &&
              prepared(777, screen: monitor(1, upper.frame, scale: 2)) == nil,
              "no preparation across screens, on the source or from Retina")
        check(prepared(900) == nil && prepared(730) == nil,
              "no large height adjustments or window growth")
        try verify([upper, left, right], main: 3, work: 2, sourceWidth: 3840, gameWidth: 1920, workspaceWidth: 1920, equal: true)
        try verify([ultra, offset], main: 1, work: 2, sourceWidth: 4500, gameWidth: 2580, workspaceWidth: 1920, equal: false)
        let retina = monitor(3, ScreenRect(x: 0, y: 0, width: 1720, height: 720), scale: 2)
        let reversed = try ProjectionSourceSize(displays: [offset, retina], mainhandID: 2, workspaceID: 3, titleBar: 0)
        check(reversed.gameOnLeft && reversed.workspaceWidth == 2580 && reversed.mode.resolution == "4500x1080",
              "mixed backing scales, reversed roles and a borderless window")
    } catch { check(false, "unexpected projection sizing error: \(error)") }

    func rejects(_ screens: [Display], main: UInt32, work: UInt32) -> Bool {
        (try? ProjectionSourceSize(displays: screens, mainhandID: main, workspaceID: work, titleBar: 32)) == nil
    }
    check(rejects([left], main: 3, work: 2), "disconnected Mainhand")
    check(rejects([right], main: 3, work: 2), "disconnected Workspace")
    check(rejects([left], main: 2, work: 2), "same monitor in both roles")
    check(rejects([left, monitor(3, left.frame)], main: 2, work: 3), "overlapping monitor frames")
    let wide = monitor(3, ScreenRect(x: 1300, y: -1080, width: 16000, height: 1080))
    check(rejects([left, wide], main: 3, work: 2), "provider size limit")
}
