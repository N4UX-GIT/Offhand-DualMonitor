import AppKit
import Darwin
import ObjectiveC.runtime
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

private func probeNativeVirtualDisplay() {
    guard let descCls = NSClassFromString("CGVirtualDisplayDescriptor"),
          let modeCls = NSClassFromString("CGVirtualDisplayMode"),
          let settingsCls = NSClassFromString("CGVirtualDisplaySettings"),
          let dispCls = NSClassFromString("CGVirtualDisplay") else {
        print("INFO: CGVirtualDisplay probe skipped (classes unavailable)")
        return
    }
    typealias AllocFn = @convention(c) (AnyClass, Selector) -> Unmanaged<AnyObject>?
    typealias InitFn = @convention(c) (Unmanaged<AnyObject>, Selector) -> Unmanaged<AnyObject>?
    typealias InitObjFn = @convention(c) (Unmanaged<AnyObject>, Selector, AnyObject) -> Unmanaged<AnyObject>?
    typealias InitModeFn = @convention(c) (Unmanaged<AnyObject>, Selector, UInt32, UInt32, Double) -> Unmanaged<AnyObject>?
    typealias VoidObjFn = @convention(c) (AnyObject, Selector, AnyObject) -> Void
    typealias VoidU32Fn = @convention(c) (AnyObject, Selector, UInt32) -> Void
    typealias VoidSizeFn = @convention(c) (AnyObject, Selector, CGSize) -> Void
    typealias VoidPointFn = @convention(c) (AnyObject, Selector, CGPoint) -> Void
    typealias BoolObjFn = @convention(c) (AnyObject, Selector, AnyObject) -> ObjCBool
    typealias GetU32Fn = @convention(c) (AnyObject, Selector) -> UInt32

    func alloc(_ c: AnyClass) -> Unmanaged<AnyObject>? {
        let s = NSSelectorFromString("alloc")
        guard let m = class_getClassMethod(c, s) else { return nil }
        return unsafeBitCast(method_getImplementation(m), to: AllocFn.self)(c, s)
    }
    func newPlain(_ c: AnyClass) -> AnyObject? {
        guard let a = alloc(c) else { return nil }
        let s = NSSelectorFromString("init")
        guard let m = class_getInstanceMethod(c, s) else { _ = a.takeRetainedValue(); return nil }
        return unsafeBitCast(method_getImplementation(m), to: InitFn.self)(a, s)?.takeRetainedValue()
    }
    guard let desc = newPlain(descCls), let settings = newPlain(settingsCls),
          let modeAlloc = alloc(modeCls),
          let modeInitM = class_getInstanceMethod(modeCls, NSSelectorFromString("initWithWidth:height:refreshRate:")),
          let modeObj = unsafeBitCast(method_getImplementation(modeInitM), to: InitModeFn.self)(
              modeAlloc, NSSelectorFromString("initWithWidth:height:refreshRate:"), 3840, 1108, 60.0)?.takeRetainedValue() else {
        print("INFO: CGVirtualDisplay probe skipped (init failure)")
        return
    }
    func setU32(_ t: AnyObject, _ name: String, _ v: UInt32) {
        let s = NSSelectorFromString(name)
        guard let c = object_getClass(t), let m = class_getInstanceMethod(c, s) else { return }
        unsafeBitCast(method_getImplementation(m), to: VoidU32Fn.self)(t, s, v)
    }
    func setObj(_ t: AnyObject, _ name: String, _ v: AnyObject) {
        let s = NSSelectorFromString(name)
        guard let c = object_getClass(t), let m = class_getInstanceMethod(c, s) else { return }
        unsafeBitCast(method_getImplementation(m), to: VoidObjFn.self)(t, s, v)
    }
    func setPt(_ t: AnyObject, _ name: String, _ v: CGPoint) {
        let s = NSSelectorFromString(name)
        guard let c = object_getClass(t), let m = class_getInstanceMethod(c, s) else { return }
        unsafeBitCast(method_getImplementation(m), to: VoidPointFn.self)(t, s, v)
    }
    setObj(desc, "setName:", "Offhand Probe" as NSString)
    setU32(desc, "setMaxPixelsWide:", 3840)
    setU32(desc, "setMaxPixelsHigh:", 1108)
    if let c = object_getClass(desc), let m = class_getInstanceMethod(c, NSSelectorFromString("setSizeInMillimeters:")) {
        unsafeBitCast(method_getImplementation(m), to: VoidSizeFn.self)(desc, NSSelectorFromString("setSizeInMillimeters:"), CGSize(width: 1075, height: 310))
    }
    setPt(desc, "setRedPrimary:", CGPoint(x: 0.6400, y: 0.3300))
    setPt(desc, "setGreenPrimary:", CGPoint(x: 0.3000, y: 0.6000))
    setPt(desc, "setBluePrimary:", CGPoint(x: 0.1500, y: 0.0600))
    setPt(desc, "setWhitePoint:", CGPoint(x: 0.3127, y: 0.3290))
    setU32(desc, "setVendorID:", 0x4E34)
    setU32(desc, "setProductID:", 0x0F4D)
    setU32(desc, "setSerialNum:", 0x0002)
    setU32(desc, "setSerialNumber:", 0x0002)
    let q = DispatchQueue(label: "offhand.virtual-display.probe")
    setObj(desc, "setDispatchQueue:", q as AnyObject)
    setObj(desc, "setQueue:", q as AnyObject)
    guard let dAlloc = alloc(dispCls),
          let dInitM = class_getInstanceMethod(dispCls, NSSelectorFromString("initWithDescriptor:")),
          let disp = unsafeBitCast(method_getImplementation(dInitM), to: InitObjFn.self)(
              dAlloc, NSSelectorFromString("initWithDescriptor:"), desc)?.takeRetainedValue() else {
        print("INFO: CGVirtualDisplay probe skipped (display init nil)")
        return
    }
    setU32(settings, "setHiDPI:", 0)
    setObj(settings, "setModes:", [modeObj] as NSArray)
    let applySel = NSSelectorFromString("applySettings:")
    let idSel = NSSelectorFromString("displayID")
    let applied = class_getInstanceMethod(object_getClass(disp), applySel).map {
        unsafeBitCast(method_getImplementation($0), to: BoolObjFn.self)(disp, applySel, settings).boolValue
    } ?? false
    let did = class_getInstanceMethod(object_getClass(disp), idSel).map {
        unsafeBitCast(method_getImplementation($0), to: GetU32Fn.self)(disp, idSel)
    } ?? 0
    var onlineVal = 0
    var activeVal = 0
    var mirrorVal = 0
    var cgSize = "0x0"
    var nsSummary = "none"
    var expectedScreen = false
    var modeCount = 0
    withExtendedLifetime(disp) {
        if applied && did != 0 {
            for i in 0..<6 {
                if CGDisplayIsInMirrorSet(did) != 0 {
                    var cfg: CGDisplayConfigRef?
                    if CGBeginDisplayConfiguration(&cfg) == .success, let cfg {
                        CGConfigureDisplayMirrorOfDisplay(cfg, did, kCGNullDirectDisplay)
                        CGCompleteDisplayConfiguration(cfg, .forSession)
                    }
                }
                let opts = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary
                if let modes = CGDisplayCopyAllDisplayModes(did, opts) as? [CGDisplayMode],
                   let chosen = modes.first(where: { $0.width == 3840 && $0.height == 1108 && $0.pixelWidth == 3840 && $0.pixelHeight == 1108 }) {
                    _ = CGDisplaySetDisplayMode(did, chosen, nil)
                }
                if CGDisplayIsActive(did) != 0 && CGDisplayIsInMirrorSet(did) == 0 { break }
                if i < 5 { RunLoop.main.run(until: Date().addingTimeInterval(0.5)) }
            }
        }
        onlineVal = CGDisplayIsOnline(did) != 0 ? 1 : 0
        activeVal = CGDisplayIsActive(did) != 0 ? 1 : 0
        mirrorVal = CGDisplayIsInMirrorSet(did) != 0 ? 1 : 0
        cgSize = "\(CGDisplayPixelsWide(did))x\(CGDisplayPixelsHigh(did))"
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        let nsMatch = NSScreen.screens.first(where: { ($0.deviceDescription[key] as? NSNumber)?.uint32Value == did })
        expectedScreen = nsMatch?.frame.size == CGSize(width: 3840, height: 1108) && nsMatch?.backingScaleFactor == 1
        nsSummary = nsMatch.map { "\(Int($0.frame.width))x\(Int($0.frame.height))@\($0.backingScaleFactor)x" } ?? "none"
        modeCount = (CGDisplayCopyAllDisplayModes(did, [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary) as? [CGDisplayMode])?.count ?? 0
    }
    let visible = applied && onlineVal != 0 && activeVal != 0 && mirrorVal == 0 && expectedScreen && modeCount > 0
    print("INFO: CGVirtualDisplay probe desktop=\(visible ? "confirmed" : "unconfirmed") applied=\(applied) id=\(did) online=\(onlineVal) active=\(activeVal) mirror=\(mirrorVal) cg=\(cgSize) ns=\(nsSummary) modes=\(modeCount)")
    fflush(stdout)
}

do {
    let args = CommandLine.arguments
    if args.count == 3 && args[1] == "--interrupted-trial-writer" {
        try runInterruptedTrialWriter(in: URL(fileURLWithPath: args[2], isDirectory: true))
    } else {
        try verifyWindow()
        try verifyInterruptedTrial()
        probeNativeVirtualDisplay()
    }
}
catch { print("FAIL: native window fixture: \(error)"); exit(1) }
