import AppKit
import Darwin
import OffhandCore

// Use a real AppKit window and a synthetic desktop large enough for all four roles
// even on a small CI screen. No other application's window is involved.
func verifyWindow() throws {
    _ = NSApplication.shared
    let screens = NSScreen.screens
    precondition(!screens.isEmpty, "Native AppKit display checks require a screen.")
    for (index, screen) in screens.enumerated() {
        let report = Display.colorDiagnostics(current: Double(screen.maximumExtendedDynamicRangeColorComponentValue),
                                              potential: Double(screen.maximumPotentialExtendedDynamicRangeColorComponentValue),
                                              colorSpace: screen.colorSpace?.localizedName)
        print("Hosted screen \(index + 1). \(report)")
    }
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 480),
                          styleMask: [.titled, .resizable, .closable], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let original = window.frame
    defer { window.setFrame(original, display: false); window.close() }
    // Ask unmodified AppKit what a normal titled, resizable window would be
    // allowed on this screen. WoW can supply its own window policy.
    let screen = screens[0]
    let work = screen.visibleFrame
    let horizontal = NSRect(x: work.minX, y: work.minY, width: work.width * 2, height: work.height)
    let vertical = NSRect(x: work.minX, y: work.minY, width: work.width, height: screen.frame.height * 2)
    let wide = window.constrainFrameRect(horizontal, to: screen)
    let tall = window.constrainFrameRect(vertical, to: screen)
    print("AppKit single-screen constraint, horizontal requested \(horizontal), returned \(wide); vertical requested \(vertical), returned \(tall).")
    // AppKit's result varies by host. Exercise Companion's coverage decision
    // with the returned bounds and two adjacent synthetic display work areas.
    for (request, result, sideBySide) in [(horizontal, wide, true), (vertical, tall, false)] {
        let halves = request.divided(atDistance: sideBySide ? request.width / 2 : request.height / 2,
                                    from: sideBySide ? .minXEdge : .minYEdge)
        func points(_ rect: NSRect) -> ScreenRect {
            ScreenRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height)
        }
        let panels = [halves.slice, halves.remainder].enumerated().map { index, area in
            Display(number: index + 1, id: UInt32(index + 1), name: "Fixture panel",
                    frame: points(area), scale: 1, isPrimary: index == 0)
        }
        let proposed = try Planner.plan(displays: panels, mainhand: 1, workspace: 2)
        let workAreas = Dictionary(uniqueKeysWithValues: panels.map { ($0.id, $0.frame) })
        let measured = points(result)
        precondition(measured.isUsable)
        if result == request {
            let accepted = try proposed.readingWindow(measured, on: panels, workAreas: workAreas)
            precondition(accepted.frame == measured)
        } else if abs(result.width - request.width) > 4 || abs(result.height - request.height) > 4
                    || abs(result.minX - request.minX) > 4 || abs(result.minY - request.minY) > 4 {
            do {
                _ = try proposed.readingWindow(measured, on: panels, workAreas: workAreas)
                preconditionFailure("An adjusted window was accepted despite missing or exceeding the full layout.")
            } catch PlanError.windowCoverage {
                print("PASS: coverage rejected the adjusted AppKit frame.")
            }
        }
    }
    let target = window.frameRect(forContentRect: NSRect(x: 0, y: 0, width: 1920, height: 1280))
    let bar = target.height - window.contentRect(forFrameRect: target).height
    let scale = window.backingScaleFactor
    let desktop = Display(number: 1, id: 1, name: "Window fixture",
                          frame: ScreenRect(x: target.minX, y: target.minY, width: target.width, height: target.height),
                          scale: scale, isPrimary: true, persistentID: "fixture-panel")
    func area(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> RegionSelection {
        RegionSelection(displayID: "fixture-panel", rect: PixelRect(x: Int(x * scale), y: Int(y * scale),
                         width: Int(width * scale), height: Int(height * scale)))
    }
    let config = MultiWorkspaceLayout(game: area(0, 0, 960, target.height), workspaces: [
        NamedWorkspace(id: "A", area: area(960, 0, 480, target.height)),
        NamedWorkspace(id: "B", area: area(1440, 0, 480, 640)),
        NamedWorkspace(id: "C", area: area(1440, 640, 480, target.height - 640))], primaryWorkspace: "B")
    let desired = try Planner.plan(displays: [desktop], mainhand: 1, workspace: 1,
                                   titleBar: bar, layout: .regions(config))
    window.setFrame(NSRect(x: desired.frame.x, y: desired.frame.y, width: desired.frame.width,
                           height: desired.frame.height), display: false)
    let actual = window.frame
    let readback = ScreenRect(x: actual.minX, y: actual.minY, width: actual.width, height: actual.height)
    let plan = try desired.readingWindow(readback, on: [desktop], workAreas: [desktop.id: desktop.frame])
    guard let view = window.contentView else { fatalError("Missing native content view") }
    let backing = view.convertToBacking(view.bounds)
    precondition(readback.matches(desired.frame) && plan.schema == 3 && plan.primaryWorkspace == "B")
    precondition(plan.physicalWidth == Int(backing.width) && plan.physicalHeight == Int(backing.height))
    let regions = [plan.game] + plan.regions.map { $0.rect }
    let expected = [
        NSRect(x: 0, y: 0, width: 960, height: view.bounds.height),
        NSRect(x: 960, y: 0, width: 480, height: view.bounds.height),
        NSRect(x: 1440, y: 0, width: 480, height: 640),
        NSRect(x: 1440, y: 640, width: 480, height: view.bounds.height - 640),
    ]
    precondition(regions.count == expected.count)
    for (rect, native) in zip(regions, expected.map({ view.convertToBacking($0) })) {
        precondition(rect == PixelRect(x: Int(native.minX), y: Int(native.minY),
                                        width: Int(native.width), height: Int(native.height)))
    }
    func observedFrame() -> ScreenRect? {
        let frame = window.frame
        return ScreenRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
    }
    let originalFrame = ScreenRect(x: original.minX, y: original.minY, width: original.width, height: original.height)
    guard let recovery = GraphicsResetRecovery(original: originalFrame, target: readback) else { fatalError("Missing recovery baseline") }
    recovery.observe(observedFrame(), now: 0)
    recovery.observe(observedFrame(), now: 2)
    window.setFrame(original, display: false)
    recovery.observe(observedFrame(), now: 4)
    recovery.observe(observedFrame(), now: 6)
    precondition(recovery.state == .offered && window.frame == original)
    // Stand in for the player's acceptance and the native setter. Observation alone made no move.
    let recovered = recovery.reapply(now: 7, read: observedFrame) { requested in
        window.setFrame(NSRect(x: requested.x, y: requested.y, width: requested.width, height: requested.height), display: false)
    }
    precondition(recovered && view.convertToBacking(view.bounds) == backing)
    recovery.observe(observedFrame(), now: 17)
    precondition(recovery.state == .armed)
    window.setFrame(original, display: false)
    precondition(window.frame == original)
    print("PASS: AppKit window shrink, user-confirmed graphics recovery, drawable readback and cooldown.")
    print("PASS: AppKit readback, title bar, four drawable regions and original frame (synthetic desktop).")
}

do {
    let args = CommandLine.arguments
    if args.count == 3 && args[1] == "--interrupted-trial-writer" {
        try runInterruptedTrialWriter(in: URL(fileURLWithPath: args[2], isDirectory: true))
    } else {
        try verifyWindow()
        try verifyInterruptedTrial()
    }
}
catch { print("FAIL: native window fixture: \(error)"); exit(1) }
