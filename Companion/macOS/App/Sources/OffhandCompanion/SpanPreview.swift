import AppKit
import CoreMedia
import IOSurface
import OffhandCore
import QuartzCore
import ScreenCaptureKit
import WorkspaceProjection

/// One short-lived, window-only capture. No ProjectedGame, cursor bridge, saved
/// placements or layout writes until the user confirms the measured span.
@MainActor final class SpanPreview: NSObject {
    enum Decision: Equatable { case keep, undo, expired, failed(String) }
    private let id = UUID()
    private var finish: ((Decision) -> Void)?
    private var ready: ((WindowTrial) -> Void)?
    private var frames: WindowTrial
    private var timer: Timer?
    private var stream: SCStream?
    private var output: StreamOutput?
    private var sample: CMSampleBuffer?
    private var panels: [(window: NSPanel, frame: CGRect)] = []
    private var views: [ProjectionView] = []
    private let countdown = NSTextField(labelWithString: "")
    private(set) var visible = false
    private var startupDeadline: TimeInterval = 0

    init(frames: WindowTrial) {
        self.frames = frames
        super.init()
    }

    @available(macOS 14, *)
    func start(plan: SpanPlan, pid: pid_t, windowID: CGWindowID, projector: WorkspaceProjector,
               onReady: @escaping (WindowTrial) -> Void, onDecision: @escaping (Decision) -> Void) {
        finish = onDecision
        ready = onReady
        let outputs = projector.nonSourceScreens(excluding: plan.mainhand.id)
        let width = plan.physicalWidth, height = plan.physicalHeight
        let title = Int((plan.titleBar * plan.scale).rounded())
        func crop(_ r: PixelRect) -> ProjectionSurface? {
            ProjectionSurface(pixels: CGRect(x: r.x, y: r.y, width: r.width, height: r.height),
                              width: width, height: height, titlePixels: title)
        }
        guard let controls = outputs.first, let main = crop(plan.game), let work = crop(plan.workspaceRect) else {
            decide(.failed("Connect a separate output screen and select one Workspace."))
            return
        }
        let roles = ["Mainhand", "Workspace"]
        let screens: [NSScreen]
        do { screens = try projector.chooseScreens(from: outputs) }
        catch { decide(.failed(error.localizedDescription)); return }
        let size = CGSize(width: width, height: height + title)
        for (index, surface) in [main, work].enumerated() {
            var rect = screens[index].visibleFrame
            if screens[0] == screens[1] {
                rect.size.width /= 2
                if index == 1 { rect.origin.x += rect.width }
            }
            rect = rect.insetBy(dx: 20, dy: 40)
            let panel = makePanel(rect, title: "Offhand Preview · " + roles[index], borderless: true)
            let view = ProjectionView(surface: surface, bitmapSize: size, role: roles[index])
            // Leave the view's projector nil even if another projection was previously armed.
            panel.contentView = view
            views.append(view)
        }
        addControls(on: controls)
        startupDeadline = ProcessInfo.processInfo.systemUptime + 8
        let clock = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer = clock
        RunLoop.main.add(clock, forMode: .common)
        let systemRate = projector.systemCaptureRate
        Task { [weak self] in
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
                guard let self, self.finish != nil else { return }
                guard let window = content.windows.first(where: {
                    $0.windowID == windowID && $0.owningApplication?.processID == pid
                }) else { throw ProjectionError("The selected WoW window is unavailable for preview.") }
                let filter = SCContentFilter(desktopIndependentWindow: window)
                let f = self.frames.applied
                guard filter.contentRect.size == CGSize(width: f.width, height: f.height),
                      Double(filter.pointPixelScale) == plan.scale else {
                    throw ProjectionError("The WoW window size or scale changed before preview.")
                }
                let config = WorkspaceProjector.captureConfiguration(width: width, height: height + title,
                                                                     systemRate: systemRate)
                let output = StreamOutput(session: self.id, expectedWidth: width, expectedHeight: height + title,
                    onFrame: { [weak self] _, buffer, surface in self?.present(buffer, surface) },
                    onHeartbeat: { _ in }, onError: { [weak self] _, message in
                        Task { @MainActor in self?.decide(.failed(message)) }
                    })
                let stream = SCStream(filter: filter, configuration: config, delegate: output)
                try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: DispatchQueue(label: "offhand.preview"))
                self.output = output
                try await stream.startCapture()
                guard self.finish != nil else { try? await stream.stopCapture(); return }
                self.stream = stream
                self.showIfReady()
            } catch { self?.decide(.failed(error.localizedDescription)) }
        }
    }

    private func makePanel(_ rect: CGRect, title: String, borderless: Bool = false) -> NSPanel {
        // AppKit can constrain titled panels to the primary screen at creation,
        // especially for outputs below it. Use the same borderless geometry as
        // regular projection and explicitly place each panel before showing it.
        let mask: NSWindow.StyleMask = borderless ? [.borderless, .nonactivatingPanel] : [.titled, .nonactivatingPanel]
        let panel = NSPanel(contentRect: rect, styleMask: mask, backing: .buffered, defer: false)
        panel.collectionBehavior = [.fullScreenNone]
        panel.title = title
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panels.append((panel, panel.frameRect(forContentRect: rect)))
        return panel
    }

    private func addControls(on screen: NSScreen) {
        let area = screen.visibleFrame
        let panel = makePanel(CGRect(x: area.midX - 195, y: area.midY - 52, width: 390, height: 104),
                              title: "Offhand · Test WoW Span")
        panel.level = .modalPanel
        let buttons = NSStackView(views: [
            NSButton(title: "Undo Span", target: self, action: #selector(undoSpan)),
            NSButton(title: "Keep Span", target: self, action: #selector(keepSpan))
        ])
        let stack = NSStackView(views: [NSTextField(labelWithString: "View only. Keep to open projection, then /reload in WoW."),
                                        countdown, buttons])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 8
        stack.frame = panel.contentView?.bounds ?? .zero
        panel.contentView = stack
    }

    private func present(_ buffer: CMSampleBuffer, _ surface: IOSurface) {
        guard finish != nil else { return }
        sample = buffer
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for view in views { view.show(surface) }
        CATransaction.commit()
        showIfReady()
    }

    private func showIfReady() {
        guard !visible, stream != nil, sample != nil, finish != nil else { return }
        guard ProcessInfo.processInfo.systemUptime < startupDeadline else { tick(); return }
        for (panel, target) in panels {
            panel.setFrame(target, display: true)
            panel.orderFrontRegardless()
            guard panel.isVisible, panel.screen?.frame.contains(CGPoint(x: target.midX, y: target.midY)) == true else {
                decide(.failed("Could not show the preview on the selected screen. Check Displays and try again."))
                return
            }
        }
        visible = true
        frames = WindowTrial(before: frames.before, applied: frames.applied, started: Date())
        tick()
        ready?(frames)
        ready = nil
    }

    private func tick() {
        guard visible else {
            if ProcessInfo.processInfo.systemUptime >= startupDeadline {
                decide(.failed("No preview frame arrived within 8 seconds. Check Screen Recording access."))
            }
            return
        }
        let seconds = Int(ceil(frames.remaining(now: Date())))
        if seconds == 0 { decide(.expired); return }
        countdown.stringValue = "Undoing in \(seconds) seconds"
    }

    @objc private func keepSpan() {
        guard visible else { return }
        decide(frames.remaining(now: Date()) > 0 ? .keep : .expired)
    }
    @objc private func undoSpan() { decide(.undo) }

    private func decide(_ decision: Decision) {
        guard let callback = finish else { return }
        stop()
        callback(decision)
    }

    func stop() {
        finish = nil
        ready = nil
        visible = false
        timer?.invalidate()
        timer = nil
        if let stream { Task { try? await stream.stopCapture() } }
        stream = nil
        output = nil
        sample = nil
        for panel in panels { panel.window.close() }
        panels.removeAll()
        views.removeAll()
    }
}
