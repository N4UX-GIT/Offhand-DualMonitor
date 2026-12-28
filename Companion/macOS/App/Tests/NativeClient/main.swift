import AppKit

// A separate AppKit application, compiled only on the disposable Mac runner.
final class ClientView: NSView {
    var systemEvents: [ProbeInput] = []
    var systemReceiptTimes: [UInt64] = []
    var systemLocations: [CGPoint] = []
    var replayEvents: [ProbeInput] = []
    private var replaying = false
    var animated = false
    var scene: SceneRenderer?
    var sceneStart: Double?
    var controlStart: Double?
    var submissions: [Double] = []

    func startScene() {
        scene = SceneRenderer(view: self)
        sceneStart = ProcessInfo.processInfo.systemUptime
        let animation = Timer(timeInterval: 1.0 / 46, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.renderScene() }
        }
        RunLoop.main.add(animation, forMode: .common)
    }

    private func renderScene() {
        guard let sceneStart else { return }
        let now = ProcessInfo.processInfo.systemUptime
        // Positive control only. Do not block the event loop or Companion.
        if let controlStart, now - controlStart >= 3,
           (now - controlStart).truncatingRemainder(dividingBy: 3) < 0.28 { return }
        if let scene {
            if scene.render(now - sceneStart, size: bounds.size) {
                submissions.append(ProcessInfo.processInfo.systemUptime)
            }
        } else { needsDisplay = true }
    }
    private var shade: UInt8 = 0
    var draws = 0, longDrawGaps = 0
    var lastDraw: TimeInterval?
    var peakDrawGap: TimeInterval = 0

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let now = ProcessInfo.processInfo.systemUptime
        if let sceneStart {
            if scene == nil {
                SceneRenderer.drawFallback(now - sceneStart, bounds: bounds)
                submissions.append(ProcessInfo.processInfo.systemUptime)
            }
            return
        }
        if let lastDraw {
            peakDrawGap = max(peakDrawGap, now - lastDraw)
            if now - lastDraw >= 0.050 { longDrawGaps += 1 }
        }
        lastDraw = now
        draws += 1
        let halves = bounds.divided(atDistance: bounds.midX, from: .minXEdge)
        NSColor.blue.setFill()
        halves.slice.fill()
        NSColor.red.setFill()
        halves.remainder.fill()
        if animated {
            // Coalesced timer ticks must not redraw identical pixels. Keep
            // the sequence independent of observation counter resets.
            shade &+= 97
            NSColor(deviceWhite: CGFloat(shade) / 255, alpha: 1).setFill()
            NSRect(x: 20, y: 20, width: 80, height: 80).fill()
            NSRect(x: bounds.maxX - 100, y: 20, width: 80, height: 80).fill()
        }
        NSColor.green.setFill()
        bounds.divided(atDistance: 28, from: .maxYEdge).slice.fill()
    }

    private func record(_ event: NSEvent) {
        guard let cg = event.cgEvent, let window else { return }
        let point: CGPoint
        if event.window == window {
            point = convert(event.locationInWindow, from: nil)
        } else {
            point = convert(window.convertPoint(fromScreen: event.locationInWindow), from: nil)
        }
        let wheel = event.type == .scrollWheel
        let receipt = ProbeInput(type: cg.type.rawValue, point: point,
            vertical: wheel ? Int32(cg.getIntegerValueField(.scrollWheelEventDeltaAxis1)) : 0,
            horizontal: wheel ? Int32(cg.getIntegerValueField(.scrollWheelEventDeltaAxis2)) : 0)
        if replaying { replayEvents.append(receipt) }
        else {
            systemReceiptTimes.append(DispatchTime.now().uptimeNanoseconds)
            systemLocations.append(cg.location)
            systemEvents.append(receipt)
        }
    }

    override func mouseDown(with event: NSEvent) { record(event) }
    override func mouseUp(with event: NSEvent) { record(event) }
    override func mouseDragged(with event: NSEvent) { record(event) }
    override func rightMouseDown(with event: NSEvent) { record(event) }
    override func rightMouseDragged(with event: NSEvent) { record(event) }
    override func rightMouseUp(with event: NSEvent) { record(event) }
    override func scrollWheel(with event: NSEvent) { record(event) }

    // Cooperative delivery is deliberately local to this window. Only native
    // AppKit callbacks outside this method can count as system-delivered input.
    func replay(_ input: ProbeInput) {
        guard let window, let primary = NSScreen.screens.first(where: { $0.frame.origin == .zero }),
              let type = CGEventType(rawValue: input.type) else { return }
        let quartz = input.point
        let local = window.convertPoint(fromScreen: CGPoint(x: quartz.x, y: primary.frame.height - quartz.y))
        guard bounds.contains(local) else { return }
        replaying = true
        defer { replaying = false }
        if type == .scrollWheel {
            guard let wheel = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2,
                                      wheel1: input.vertical, wheel2: input.horizontal, wheel3: 0) else { return }
            wheel.location = quartz
            if let event = NSEvent(cgEvent: wheel) { scrollWheel(with: event) }
            return
        }
        guard let kind = NSEvent.EventType(rawValue: UInt(input.type)),
              let event = NSEvent.mouseEvent(with: kind, location: local, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 1, clickCount: 1, pressure: 1) else { return }
        switch kind {
        case .leftMouseDown: mouseDown(with: event)
        case .leftMouseDragged: mouseDragged(with: event)
        case .leftMouseUp: mouseUp(with: event)
        case .rightMouseDown: rightMouseDown(with: event)
        case .rightMouseUp: rightMouseUp(with: event)
        default: break
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let directory = Bundle.main.bundleURL.deletingLastPathComponent()
let reply = directory.appendingPathComponent("observation.json")
let request = directory.appendingPathComponent("command.json")
let window = NSWindow(contentRect: CGRect(x: 80, y: 80, width: 640, height: 360),
                      styleMask: .borderless, backing: .buffered, defer: false)
window.hasShadow = false
let view = ClientView(frame: window.frame)
window.contentView = view
window.orderFrontRegardless()

// Change pixels independently of Companion and its event loop.
if CommandLine.arguments.contains("--animate") {
    // Limit only the Intel fixture's redraw demand. The real stream
    // configuration and validation deadlines are unchanged.
    #if arch(x86_64)
    let rate = 30.0
    #else
    let rate = 60.0
    #endif
    let animation = Timer(timeInterval: 1.0 / rate, repeats: true) { _ in
        MainActor.assumeIsolated {
            view.animated = true
            view.setNeedsDisplay(NSRect(x: 20, y: 20, width: 80, height: 80))
            view.setNeedsDisplay(NSRect(x: view.bounds.maxX - 100, y: 20, width: 80, height: 80))
        }
    }
    RunLoop.main.add(animation, forMode: .common)
}

var sequence = 0
let runScene = CommandLine.arguments.contains("--scene")
let deadline = ProcessInfo.processInfo.systemUptime + (runScene || CommandLine.arguments.contains("--animate") ? 250 : 60)
@MainActor func poll() {
    if ProcessInfo.processInfo.systemUptime > deadline || !FileManager.default.fileExists(atPath: directory.path) {
        NSApp.terminate(nil)
        return
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) { poll() }
    guard let bytes = try? Data(contentsOf: request),
          let command = try? JSONDecoder().decode(ProbeCommand.self, from: bytes),
          command.sequence > sequence else { return }
    sequence = command.sequence
    if let frame = command.frame {
        window.setFrame(frame, display: true)
        window.orderFrontRegardless()
        if runScene && view.sceneStart == nil { view.startScene() }
    }
    if command.control { view.controlStart = ProcessInfo.processInfo.systemUptime }
    command.replay.forEach(view.replay)
    let report = ProbeReply(sequence: command.sequence, pid: ProcessInfo.processInfo.processIdentifier,
        windowID: UInt32(window.windowNumber), frame: window.frame, cursor: NSEvent.mouseLocation,
        pressedButtons: NSEvent.pressedMouseButtons,
        systemEvents: view.systemEvents, systemReceiptTimes: view.systemReceiptTimes,
        systemLocations: view.systemLocations, replayEvents: view.replayEvents,
        renderer: runScene ? (view.scene == nil ? "AppKit" : "Metal") : "patch",
        submissions: view.submissions, draws: view.draws, peakDrawGapMS: Int((view.peakDrawGap * 1000).rounded()), longDrawGaps: view.longDrawGaps)
    view.submissions.removeAll(keepingCapacity: true)
    view.draws = 0
    view.longDrawGaps = 0
    view.peakDrawGap = 0
    view.lastDraw = nil
    do {
        try JSONEncoder().encode(report).write(to: reply, options: .atomic)
    } catch { fatalError("Cannot publish client observation: \(error)") }
}
DispatchQueue.main.async { poll() }
app.run()
