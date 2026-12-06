import AppKit
import Combine
import CoreImage
import CoreMedia
import ScreenCaptureKit
import WorkspaceProjection

/// Capture only the verified WoW window. Both views use crops from the same frame.
@MainActor final class WorkspaceProjector: NSObject, ObservableObject {
    @Published private(set) var running = false
    @Published private(set) var ready = false
    @Published private(set) var inputEnabled = false
    @Published private(set) var status = ""
    private(set) var forwardedEvents = 0
    private(set) var lastEventSummary = "none"
    private(set) var lastInputError = ""
    var onLog: ((String) -> Void)?

    private var target: ProjectedGame?
    private var selectionCurrent: (() -> Bool)?
    private var windows: [ProjectionPanel] = []
    private var views: [ProjectionView] = []
    private var capture: Task<Void, Never>?
    private var stream: SCStream?
    private var streamOutput: StreamOutput?
    private var watchdog: Timer?
    private var frames = ProjectionFrames()
    private var localKeyMonitor: Any?
    private var globalKeyMonitor: Any?
    private var globalMouseUpMonitor: Any?
    private var uptime: TimeInterval { ProcessInfo.processInfo.systemUptime }

    var diagnosticDetail: String {
        let err = lastInputError.isEmpty ? "none" : lastInputError
        let msg = status.isEmpty ? "idle" : status
        return "Projection: running=\(running ? "yes" : "no"), ready=\(ready ? "yes" : "no"), input=\(inputEnabled ? "on" : "off"), forwarded=\(forwardedEvents), lastEvent=\(lastEventSummary), lastInputError=\(err), status=\(msg)"
    }

    nonisolated override init() { super.init() }

    @available(macOS 14.0, *)
    func start(game: ProjectedGame, source: CGDirectDisplayID, selectionCurrent: @escaping () -> Bool) {
        stop()
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        let screens = NSScreen.screens.filter { screen in
            guard let id = (screen.deviceDescription[key] as? NSNumber)?.uint32Value else { return false }
            return id != source
        }
        guard let first = screens.first else {
            status = "Connect an output display separate from the WoW source display."
            return
        }
        target = game
        self.selectionCurrent = selectionCurrent
        running = true
        forwardedEvents = 0
        lastEventSummary = "none"
        lastInputError = ""
        status = "Waiting for the first WoW frame..."
        let current = frames.begin(at: uptime)
        open("Mainhand", surface: game.mainhand, screen: first)
        open("Workspace", surface: game.workspace, screen: screens.dropFirst().first ?? first)
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.frames.session == current else { return }
                if self.ready, let activeGame = self.target {
                    do {
                        try self.checkSelection()
                        try activeGame.validateCapture()
                        _ = self.frames.presented(for: current, at: self.uptime)
                    } catch {
                        self.stop(error.localizedDescription)
                    }
                    return
                }
                if self.frames.timedOut(at: self.uptime) {
                    self.stop("WoW capture stopped updating. Check the window and start again.")
                }
            }
        }
        watchdog = timer
        RunLoop.main.add(timer, forMode: .common)
        capture = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
                guard self.frames.session == current else { return }
                guard let window = content.windows.first(where: { $0.windowID == game.windowID && $0.owningApplication?.processID == game.pid })
                else { throw ProjectionError("The selected WoW window is unavailable for capture.") }
                let filter = SCContentFilter(desktopIndependentWindow: window)
                guard filter.contentRect.size == game.frame.size, Double(filter.pointPixelScale) == game.scale
                else { throw ProjectionError("The captured window size or Retina scale differs from the kept layout.") }
                let config = SCStreamConfiguration()
                config.width = game.bitmapWidth
                config.height = game.bitmapHeight
                config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
                config.queueDepth = 3
                config.pixelFormat = kCVPixelFormatType_32BGRA
                config.ignoreShadowsSingleWindow = true
                config.showsCursor = true
                let output = StreamOutput(
                    session: current,
                    expectedWidth: game.bitmapWidth,
                    expectedHeight: game.bitmapHeight,
                    mainCrop: game.mainhand.crop,
                    workCrop: game.workspace.crop,
                    onFrame: { [weak self] session, main, work in
                        Task { @MainActor in
                            self?.present(session: session, main: main, work: work)
                        }
                    },
                    onHeartbeat: { [weak self] session in
                        Task { @MainActor in
                            guard let self, self.frames.session == session else { return }
                            _ = self.frames.presented(for: session, at: self.uptime)
                        }
                    },
                    onError: { [weak self] session, message in
                        Task { @MainActor in
                            guard let self, self.frames.session == session else { return }
                            self.stop(message)
                        }
                    }
                )
                let newStream = SCStream(filter: filter, configuration: config, delegate: output)
                let queue = DispatchQueue(label: "offhand.projection.capture", qos: .userInteractive)
                try newStream.addStreamOutput(output, type: .screen, sampleHandlerQueue: queue)
                try await newStream.startCapture()
                guard self.frames.session == current else {
                    try? await newStream.stopCapture()
                    return
                }
                self.streamOutput = output
                self.stream = newStream
            } catch {
                if self.frames.session == current { self.stop(error.localizedDescription) }
            }
        }
    }

    private func present(session: UUID, main: CGImage, work: CGImage) {
        guard frames.session == session, let game = target else { return }
        do {
            try checkSelection()
            try game.validateCapture()
        } catch {
            stop(error.localizedDescription)
            return
        }
        guard frames.presented(for: session, at: uptime), views.count >= 2 else { return }
        views[0].show(main)
        views[1].show(work)
        if !ready {
            ready = true
            status = "Projecting WoW. Check both views before enabling Projection input."
            onLog?("Ready.")
        }
    }

    private func open(_ role: String, surface: ProjectionSurface, screen: NSScreen) {
        let offset = role == "Workspace"
        let area = screen.visibleFrame
        let rect = CGRect(x: area.minX + (offset ? 32 : 12), y: area.minY + (offset ? 22 : 52),
                          width: min(area.width * 0.8, 960), height: min(area.height * 0.7, 600))
        let window = ProjectionPanel(contentRect: rect,
                                     styleMask: [.titled, .resizable, .closable, .nonactivatingPanel],
                                     backing: .buffered, defer: false)
        window.isFloatingPanel = false
        window.hidesOnDeactivate = false
        window.acceptsMouseMovedEvents = true
        window.collectionBehavior = [.fullScreenNone]
        let view = ProjectionView(surface: surface, role: role)
        view.projector = self
        window.contentView = view
        window.title = "Offhand · " + role
        window.isReleasedWhenClosed = false
        window.delegate = self
        windows.append(window)
        views.append(view)
        window.orderFront(nil)
    }

    private func projectionQuartzFrames() -> [CGRect] {
        let primaryHeight = Screens.primaryHeight
        return windows.map { window in
            let f = window.frame
            return CGRect(x: f.minX, y: primaryHeight - f.maxY, width: f.width, height: f.height)
        }
    }

    private func installInputMonitors() {
        removeInputMonitors()
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                Task { @MainActor in self?.disarm() }
                return nil
            }
            return event
        }
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return }
            Task { @MainActor in
                guard let self, self.inputEnabled,
                      self.windows.contains(where: { $0.frame.contains(NSEvent.mouseLocation) }) else { return }
                self.disarm()
            }
        }
        globalMouseUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp, .rightMouseUp]) { [weak self] event in
            guard event.cgEvent?.getIntegerValueField(.eventSourceUserData) != ProjectedGame.syntheticEventTag else { return }
            Task { @MainActor in
                guard let self, self.inputEnabled, self.target?.isDragging == true else { return }
                self.target?.release(forbiddenFrames: self.projectionQuartzFrames())
            }
        }
    }

    private func removeInputMonitors() {
        if let localKeyMonitor { NSEvent.removeMonitor(localKeyMonitor); self.localKeyMonitor = nil }
        if let globalKeyMonitor { NSEvent.removeMonitor(globalKeyMonitor); self.globalKeyMonitor = nil }
        if let globalMouseUpMonitor { NSEvent.removeMonitor(globalMouseUpMonitor); self.globalMouseUpMonitor = nil }
    }

    private func checkSelection() throws {
        guard selectionCurrent?() == true else { throw ProjectionError("The selected game or layout changed.") }
    }

    func toggleInput() {
        if inputEnabled { disarm(); return }
        guard ready, let target else { return }
        do {
            try checkSelection()
            try target.authorizeInput()
            guard frames.allowsInput(at: uptime) else { throw ProjectionError("Wait for a fresh WoW frame and try again.") }
            inputEnabled = true
            lastInputError = ""
            installInputMonitors()
            views.forEach { $0.needsDisplay = true }
            status = "Projection input on (Mainhand and Workspace). Press Escape over a projection window to turn it off."
        } catch {
            lastInputError = error.localizedDescription
            status = error.localizedDescription
        }
    }

    func pointer(_ phase: ButtonPhase, button: MouseButton, role: String,
                 pixel: (x: Int, y: Int)?, modifiers: CGEventFlags, returnCursor: CGPoint?) {
        guard inputEnabled, let target else { return }
        if phase != .down && !target.isDragging { return }
        guard let pixel else {
            if target.isDragging { disarm() }
            return
        }
        do {
            try checkSelection()
            guard frames.allowsInput(at: uptime) else { throw ProjectionError("The projected frame is stale.") }
            try target.send(phase, button: button, x: pixel.x, y: pixel.y,
                            modifiers: modifiers, forbiddenFrames: projectionQuartzFrames(),
                            returnCursor: returnCursor)
            forwardedEvents += 1
            lastEventSummary = "\(role) \(button.rawValue)-\(phase.rawValue) (\(pixel.x),\(pixel.y))"
        } catch {
            lastInputError = error.localizedDescription
            disarm()
            status = "Projection input paused: \(error.localizedDescription)"
            onLog?("Input paused: \(error.localizedDescription)")
        }
    }

    func scroll(role: String, pixel: (x: Int, y: Int)?, deltaY: Int32, deltaX: Int32,
                modifiers: CGEventFlags, returnCursor: CGPoint?) {
        guard inputEnabled, let target, let pixel, !target.isDragging else { return }
        do {
            try checkSelection()
            guard frames.allowsInput(at: uptime) else { throw ProjectionError("The projected frame is stale.") }
            try target.scroll(x: pixel.x, y: pixel.y, deltaY: deltaY, deltaX: deltaX,
                              modifiers: modifiers, forbiddenFrames: projectionQuartzFrames(),
                              returnCursor: returnCursor)
            forwardedEvents += 1
            lastEventSummary = "\(role) scroll (\(pixel.x),\(pixel.y))"
        } catch {
            lastInputError = error.localizedDescription
            disarm()
            status = "Projection input paused: \(error.localizedDescription)"
            onLog?("Input paused: \(error.localizedDescription)")
        }
    }

    func disarm() {
        removeInputMonitors()
        target?.release(forbiddenFrames: projectionQuartzFrames())
        inputEnabled = false
        views.forEach { $0.needsDisplay = true }
        if ready { status = "Projecting WoW. Projection input off." }
    }

    func stop(_ reason: String = "") {
        let wasActive = running || stream != nil
        frames.stop()
        capture?.cancel()
        capture = nil
        let activeStream = stream
        stream = nil
        streamOutput = nil
        Task { try? await activeStream?.stopCapture() }
        watchdog?.invalidate()
        watchdog = nil
        disarm()
        for window in windows { window.delegate = nil; window.close() }
        windows.removeAll()
        views.removeAll()
        target = nil
        selectionCurrent = nil
        running = false
        ready = false
        status = reason
        if !reason.isEmpty && reason != "Projection closed." && (wasActive || reason.contains("Cannot") || reason.contains("Wait") || reason.contains("Allow") || reason.contains("Resume") || reason.contains("Choose")) {
            onLog?(reason)
        }
    }

}

extension WorkspaceProjector: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        // The initiating window is already closing.
        if let window = notification.object as? ProjectionPanel { windows.removeAll { $0 === window } }
        stop("Projection closed.")
    }

    func windowDidResignKey(_ notification: Notification) { interruptDrag() }
    func windowDidResize(_ notification: Notification) { interruptDrag() }
    func interruptDrag() { if target?.isDragging == true { disarm() } }
}

struct ProjectionError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

private final class ProjectionPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor private final class ProjectionView: NSView {
    let surface: ProjectionSurface
    let role: String
    weak var projector: WorkspaceProjector?
    private var image: CGImage?
    private var hoverPoint: CGPoint?
    private var trackingArea: NSTrackingArea?

    init(surface: ProjectionSurface, role: String) {
        self.surface = surface
        self.role = role
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { nil }
    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { projector?.inputEnabled == true }

    func show(_ frame: CGImage) { image = frame; needsDisplay = true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(rect: bounds,
                                  options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        trackingArea = area
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.setFillColor(NSColor.black.cgColor)
        context.fill(bounds)
        if let image { context.draw(image, in: surface.fitted(in: bounds)) }
        if projector?.inputEnabled == true, let pt = hoverPoint, surface.pixel(at: pt, in: bounds) != nil {
            drawPointer(at: pt, in: context)
        }
    }

    private func drawPointer(at pt: CGPoint, in context: CGContext) {
        let path = CGMutablePath()
        path.move(to: pt)
        path.addLine(to: CGPoint(x: pt.x, y: pt.y - 15))
        path.addLine(to: CGPoint(x: pt.x + 4, y: pt.y - 11.5))
        path.addLine(to: CGPoint(x: pt.x + 6.5, y: pt.y - 16.5))
        path.addLine(to: CGPoint(x: pt.x + 8.5, y: pt.y - 15.5))
        path.addLine(to: CGPoint(x: pt.x + 6, y: pt.y - 10.5))
        path.addLine(to: CGPoint(x: pt.x + 11, y: pt.y - 10.5))
        path.closeSubpath()
        context.saveGState()
        context.addPath(path)
        context.setFillColor(NSColor.white.cgColor)
        context.setStrokeColor(NSColor.black.cgColor)
        context.setLineWidth(1.5)
        context.setLineJoin(.round)
        context.drawPath(using: .fillStroke)
        context.restoreGState()
    }

    private func isSynthetic(_ event: NSEvent) -> Bool {
        event.cgEvent?.getIntegerValueField(.eventSourceUserData) == ProjectedGame.syntheticEventTag
    }

    private func cgModifiers(_ flags: NSEvent.ModifierFlags) -> CGEventFlags {
        var out: CGEventFlags = []
        if flags.contains(.shift) { out.insert(.maskShift) }
        if flags.contains(.control) { out.insert(.maskControl) }
        if flags.contains(.option) { out.insert(.maskAlternate) }
        if flags.contains(.command) { out.insert(.maskCommand) }
        return out
    }

    private func quartzCursorLocation(for event: NSEvent) -> CGPoint? {
        guard let window else { return nil }
        let screenPoint = window.convertPoint(toScreen: event.locationInWindow)
        return CGPoint(x: screenPoint.x, y: Screens.primaryHeight - screenPoint.y)
    }

    private func updateHover(for event: NSEvent) {
        hoverPoint = convert(event.locationInWindow, from: nil)
        if projector?.inputEnabled == true { needsDisplay = true }
    }

    private func send(_ phase: ButtonPhase, button: MouseButton, _ event: NSEvent) {
        guard !isSynthetic(event) else { return }
        updateHover(for: event)
        let allowedMask = button == .left ? 1 : 2
        guard (NSEvent.pressedMouseButtons & ~allowedMask) == 0 else { projector?.interruptDrag(); return }
        let point = convert(event.locationInWindow, from: nil)
        projector?.pointer(phase, button: button, role: role,
                           pixel: surface.pixel(at: point, in: bounds),
                           modifiers: cgModifiers(event.modifierFlags),
                           returnCursor: quartzCursorLocation(for: event))
    }

    override func mouseEntered(with event: NSEvent) { updateHover(for: event) }
    override func mouseMoved(with event: NSEvent) { updateHover(for: event) }
    override func mouseExited(with event: NSEvent) {
        hoverPoint = nil
        if projector?.inputEnabled == true { needsDisplay = true }
    }
    override func mouseDown(with event: NSEvent) { send(.down, button: .left, event) }
    override func mouseDragged(with event: NSEvent) { send(.drag, button: .left, event) }
    override func mouseUp(with event: NSEvent) { send(.up, button: .left, event) }
    override func rightMouseDown(with event: NSEvent) { send(.down, button: .right, event) }
    override func rightMouseDragged(with event: NSEvent) { send(.drag, button: .right, event) }
    override func rightMouseUp(with event: NSEvent) { send(.up, button: .right, event) }
    override func otherMouseDown(with event: NSEvent) { projector?.interruptDrag() }

    override func scrollWheel(with event: NSEvent) {
        guard !isSynthetic(event) else { return }
        func ticks(_ delta: CGFloat, precise: Bool) -> Int32 {
            guard delta != 0 else { return 0 }
            let scaled = precise ? delta / 10.0 : delta
            let rounded = Int32(scaled.rounded())
            return rounded != 0 ? rounded : (delta > 0 ? 1 : -1)
        }
        let dy = ticks(event.scrollingDeltaY, precise: event.hasPreciseScrollingDeltas)
        let dx = ticks(event.scrollingDeltaX, precise: event.hasPreciseScrollingDeltas)
        guard dy != 0 || dx != 0 else { return }
        let point = convert(event.locationInWindow, from: nil)
        projector?.scroll(role: role, pixel: surface.pixel(at: point, in: bounds),
                          deltaY: dy, deltaX: dx, modifiers: cgModifiers(event.modifierFlags),
                          returnCursor: quartzCursorLocation(for: event))
    }

    override func cancelOperation(_ sender: Any?) { projector?.disarm() }
}

private final class StreamOutput: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    private let session: UUID
    private let expectedWidth: Int
    private let expectedHeight: Int
    private let mainCrop: CGRect
    private let workCrop: CGRect
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])
    private let onFrame: @Sendable (UUID, CGImage, CGImage) -> Void
    private let onHeartbeat: @Sendable (UUID) -> Void
    private let onError: @Sendable (UUID, String) -> Void

    init(session: UUID, expectedWidth: Int, expectedHeight: Int,
         mainCrop: CGRect, workCrop: CGRect,
         onFrame: @escaping @Sendable (UUID, CGImage, CGImage) -> Void,
         onHeartbeat: @escaping @Sendable (UUID) -> Void,
         onError: @escaping @Sendable (UUID, String) -> Void) {
        self.session = session
        self.expectedWidth = expectedWidth
        self.expectedHeight = expectedHeight
        self.mainCrop = mainCrop
        self.workCrop = workCrop
        self.onFrame = onFrame
        self.onHeartbeat = onHeartbeat
        self.onError = onError
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sampleBuffer.isValid else { return }
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[String: Any]],
              let rawStatus = attachments.first?[SCStreamFrameInfo.status.rawValue] as? Int,
              let status = SCFrameStatus(rawValue: rawStatus) else { return }
        switch status {
        case .idle, .blank, .suspended, .started:
            onHeartbeat(session)
            return
        case .complete:
            break
        @unknown default:
            return
        }
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        guard width == expectedWidth, height == expectedHeight else {
            onError(session, "The captured frame does not fit the kept layout.")
            return
        }
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        guard let frame = ciContext.createCGImage(CIImage(cvPixelBuffer: pixelBuffer), from: rect),
              let main = frame.cropping(to: mainCrop),
              let work = frame.cropping(to: workCrop) else { return }
        onFrame(session, main, work)
    }

    func stream(_ stream: SCStream, didStopWithError error: any Error) {
        onError(session, error.localizedDescription)
    }
}
