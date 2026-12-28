import AppKit
import Combine
import CoreMedia
import IOSurface
import OffhandCore
import QuartzCore
import ScreenCaptureKit
import WorkspaceProjection

/// Capture only the verified WoW window. Both views display crops from the same IOSurface.
@MainActor final class WorkspaceProjector: NSObject, ObservableObject {
    @Published private(set) var running = false
    @Published private(set) var ready = false
    @Published private(set) var inputEnabled = false
    // Both the tap and the UI run on the main loop. An absolute deadline
    // blocks a queued hover or command even if the timeout task is queued too.
    private var validationDeadline: DispatchTime? {
        didSet { cursorBridge?.setValidationDeadline(validationDeadline) }
    }
    private var validationExpired: Bool { validationDeadline.map { DispatchTime.now() >= $0 } ?? false }
    private var inputChangedAt = DispatchTime.now().uptimeNanoseconds
    private var inputAvailable: Bool { inputEnabled && !verifyingWindow && !validationExpired }
    @Published private(set) var verifyingWindow = false
    // Session-only experiment. Changing pacing must never reconfigure
    // the live capture while the cursor bridge is active.
    @Published private(set) var systemCaptureRate = false
    func setSystemCaptureRate(_ enabled: Bool) {
        guard !running else { return }
        systemCaptureRate = enabled
    }

    var withdrawCoverage: (() -> Void)?
    private(set) var viewOnlyEntries = 0
    private(set) var freshRecoveries = 0
    @Published private(set) var borderless = UserDefaults.standard.bool(forKey: WorkspaceProjector.borderlessDefaultsKey)
    @Published private(set) var showPointerOverlay = UserDefaults.standard.bool(forKey: WorkspaceProjector.pointerOverlayDefaultsKey)
    @Published private(set) var status = ""
    @Published private(set) var outputSides = ProjectionSides.saved()

    func setOutputSide(_ side: ProjectionSides.Side?, source: CGDirectDisplayID?,
                       allowed: @MainActor () throws -> Void) {
        guard !running else { return }
        do {
            try allowed()
            let screens = nonSourceScreens(excluding: source ?? 0)
            let choice = try side.map { try ProjectionSides.select($0, from: ProjectionSides.outputs(screens)) }
            try ProjectionSides.save(choice)
            outputSides = choice
            status = choice.map { "Mainhand will open on the \($0.mainhand.rawValue) of the matching pair." }
                ?? "Projection will use the saved screens."
        } catch { status = error.localizedDescription }
    }

    private(set) var forwardedEvents = 0
    private(set) var lastEventSummary = "none"
    private(set) var lastInputError = ""
    private(set) var lastBridgeMode = "none"
    var onLog: ((String) -> Void)?

    nonisolated private static let borderlessDefaultsKey = "projection.borderless"
    nonisolated private static let pointerOverlayDefaultsKey = "projection.pointerOverlay"

    private var target: ProjectedGame?
    private var selectionCurrent: (() -> Bool)?
    private var sourceDisplayID: CGDirectDisplayID = 0
    private var windows: [ProjectionPanel] = []
    private var views: [ProjectionView] = []
    private var roles: [String] = []
    private var savedTitledFrames: [CGRect] = []
    private var capture: Task<Void, Never>?
    private var stream: SCStream?
    private var streamOutput: StreamOutput?
    private var activeSampleBuffer: CMSampleBuffer?
    private var cursorBridge: CursorBridge?
    private var cursorReturnTask: Task<Void, Never>?
    private(set) var cursorReturnStatus = "none"
    private var watchdog: Timer?
    private var watchdogTicks = 0
    private var watchdogPeak: TimeInterval = 0
    private var lastTiming: String?
    private var frames = ProjectionFrames()
    private var localKeyMonitor: Any?
    private var globalKeyMonitor: Any?
    private var globalMouseUpMonitor: Any?
    private var uptime: TimeInterval { ProcessInfo.processInfo.systemUptime }

    // A coverage request is consumed by a check started after the request.
    // Never use a previously validated frame to authorize a new observation.
    struct Coverage {
        let pid: pid_t
        let frame: ScreenRect
        let title: Double
    }
    private var coverageRequest: (id: UUID, deliver: (Coverage?) -> Void)?
    private var reader: WatchdogReader?
    private var stagePeaks: [String: TimeInterval] = [:]
    private var completedChecks = 0
    private var slowestValidation: WatchdogTrace.Report?
    var validationSummary: String { slowestValidation?.summary ?? "no worker report" }
    private var stoppedSkips = 0
    private var uiSeconds: TimeInterval = 0
    private var launchCost: TimeInterval = 0
    #if DEBUG
    // Run the original synchronous path only during the paired runner trial.
    var synchronousProbe = false
    var mainTapProbe = false
    var previousDeliveryProbe = false
    var fixturePhysicalIDs: Set<CGDirectDisplayID>?
    var delayNextLookup: DispatchGroup?
    // The runner can synchronize native gestures with the blocked worker.
    var delayProbeSignals: (entered: DispatchSemaphore, finished: DispatchSemaphore)?
    var delayNextPhase: CaptureCheck.Phase = .windowInfo
    var compareWindowReads = false

    // Keep the window filter, targets and buffers on the same live stream.
    @available(macOS 14.0, *)
    func configureCaptureProbe(depth: Int, uncapped: Bool) async throws {
        guard let stream, let target else { throw ProjectionError("No active capture stream") }
        let config = Self.captureConfiguration(width: target.bitmapWidth, height: target.bitmapHeight,
                                               systemRate: uncapped)
        config.queueDepth = depth
        try await stream.updateConfiguration(config)
    }

    func resetCaptureProbeTiming(trace: Bool = false) { streamOutput?.resetProbeTiming(trace: trace) }

    func setTapForProbe(enabled: Bool, deferToWatchdog: Bool = false) {
        cursorBridge?.deferTapRepairForProbe = deferToWatchdog
        if let tap = cursorBridge?.currentTap { CGEvent.tapEnable(tap: tap.port, enable: enabled) }
    }

    func resumeCallbackForProbe() { cursorBridge?.deferTapRepairForProbe = false }

    var deadlineForProbe: DispatchTime? { validationDeadline }
    var freshForInputProbe: Bool { !validationExpired && frames.allowsInput(at: uptime) }

    var cagedForProbe: Bool { cursorBridge?.isCaged == true }

    // Force the normal tick immediately so a blocked main loop cannot deliver
    // the worker's completion or the timeout until after the input deadline.
    func startCheckForProbe() -> Bool {
        guard let session = frames.session, reader?.busy == false else { return false }
        tick(session: session)
        return reader?.busy == true
    }

    func tryWarpForProbe() -> String? { cursorBridge?.warpImmediatelyIfInsideProjection() }

    var tapDetailForProbe: String { cursorBridge?.diagnosticDetail ?? "missing bridge" }

    var tapEnabledForProbe: Bool {
        cursorBridge?.currentTap?.enabled == true
    }
    #endif

    private let tapQueue = DispatchQueue(label: "Offhand.CursorTapHealth", qos: .userInitiated)
    private var tapPending = false
    private(set) var tapChecks = 0
    private(set) var tapRepairs = 0

    // Only query the port off-main. The callback and any repairs stay on
    // the same run loop as installation and teardown.
    private func checkTap(session: UUID) {
        guard !tapPending, let tap = cursorBridge?.currentTap else { return }
        #if DEBUG
        if mainTapProbe {
            tapChecks += 1
            if !tap.enabled { CGEvent.tapEnable(tap: tap.port, enable: true) }
            return
        }
        #endif
        tapPending = true
        tapQueue.async { [weak self] in
            let start = ProcessInfo.processInfo.systemUptime
            let enabled = tap.enabled
            let elapsed = ProcessInfo.processInfo.systemUptime - start
            DispatchQueue.main.async { [weak self] in
                guard let self, self.frames.session == session else { return }
                let resumed = self.uptime
                defer { self.uiSeconds += self.uptime - resumed }
                self.tapPending = false
                guard self.cursorBridge?.currentTap?.port === tap.port else { return }
                self.tapChecks += 1
                self.peak("tapReadWorker", elapsed)
                guard !enabled, CFMachPortIsValid(tap.port) else { return }
                let repair = self.uptime
                CGEvent.tapEnable(tap: tap.port, enable: true)
                self.tapRepairs += 1
                self.peak("tapRepair", self.uptime - repair)
            }
        }
    }

    func requestCoverage(_ completion: @escaping (Coverage?) -> Void) {
        guard running, ready, !verifyingWindow, reader != nil else { completion(nil); return }
        coverageRequest = (UUID(), completion)
    }

    private func peak(_ name: String, _ seconds: TimeInterval) {
        stagePeaks[name] = max(stagePeaks[name] ?? 0, seconds)
    }

    var watchdogSummary: String {
        let fields = stagePeaks.keys.sorted().map { key in
            "\(key)=\(String(format: "%.2f", (stagePeaks[key] ?? 0) * 1000))"
        }
        return "Watchdog (ms): checks=\(completedChecks) skipped=\(reader?.skipped ?? stoppedSkips) tapChecks=\(tapChecks) tapRepairs=\(tapRepairs) mainTotal=\(Int((uiSeconds * 1000).rounded())) peaks " + fields.joined(separator: " ")
    }

    private func recordCheck(_ durations: CaptureCheck.Durations) {
        peak("process", durations.process)
        peak("window", durations.window)
        peak("display", durations.display)
        peak("layout", durations.layout)
    }

    // A fallback gesture is tracked by ProjectedGame. With the native tap,
    // mouse buttons go straight to the OS. Sample both held buttons and
    // complete clicks that may arrive while the main queue is blocked.
    struct InputSnapshot: Equatable {
        let changedAt: UInt64
        let bridgeRevision: UInt64?
        let buttonDowns: [UInt32]

        init?(changedAt: UInt64, enabled: Bool, dragging: Bool, bridgeRevision: UInt64?,
              buttons: Int, buttonDowns: [UInt32]) {
            guard !dragging, !enabled || (bridgeRevision != nil && buttons == 0) else { return nil }
            self.changedAt = changedAt
            self.bridgeRevision = enabled ? bridgeRevision : nil
            self.buttonDowns = enabled ? buttonDowns : []
        }
    }

    private func recoverySnapshot() -> InputSnapshot? {
        guard let target else { return nil }
        let revision = inputEnabled ? cursorBridge?.idleRevision : nil
        let counters: [UInt32] = revision == nil ? [] :
            [CGEventType.leftMouseDown, .rightMouseDown, .otherMouseDown].map {
                CGEventSource.counterForEventType(.combinedSessionState, eventType: $0)
            }
        return InputSnapshot(changedAt: inputChangedAt, enabled: inputEnabled, dragging: target.isDragging,
                             bridgeRevision: revision, buttons: inputEnabled ? NSEvent.pressedMouseButtons : 0,
                             buttonDowns: counters)
    }

    private func canSuspendInput(since snapshot: InputSnapshot?) -> Bool {
        guard let snapshot, recoverySnapshot() == snapshot else { return false }
        guard inputEnabled else { return true }
        // Check the port only at expiry. Do not add a blocking tap health
        // query to every normal validation on the main thread.
        guard cursorBridge?.currentTap?.enabled == true, let game = target,
              let cursor = CGEvent(source: nil)?.location, !game.displayFrame.contains(cursor) else { return false }
        return recoverySnapshot() == snapshot
    }

    // The stream is still bound to the original SCWindow. Keep its panels
    // visible, but relinquish cursor control and all window measurement claims.
    private func waitForWindow(_ report: WatchdogTrace.Report) -> Bool {
        guard running, ready, streamOutput != nil, let game = target,
              !game.isDragging, selectionCurrent?() == true else { return false }
        verifyingWindow = true
        viewOnlyEntries += 1
        slowestValidation = report
        disarm(statusMessage: "Checking the WoW window and layout. Projection is view only until the check finishes.")
        let pending = coverageRequest
        coverageRequest = nil
        pending?.deliver(nil)
        withdrawCoverage?()
        return running && verifyingWindow
    }

    private func tick(session: UUID) {
        guard frames.session == session, let reader else { return }
        let started = uptime
        watchdogTicks += 1
        checkTap(session: session)
        peak("tap", uptime - started)
        guard ready, let game = target else {
            if frames.timedOut(at: uptime) {
                stop("WoW capture stopped updating. Check the window and start again.")
            }
            return
        }
        do {
            let selectionStart = uptime
            try checkSelection()
            peak("selection", uptime - selectionStart)
            let refresh = watchdogTicks % 4 == 0
            #if DEBUG
            if synchronousProbe {
                recordCheck(try game.captureCheck().readSynchronously())
                let scaleStart = uptime
                try game.validateScreenScale()
                peak("scale", uptime - scaleStart)
                completeTick(session: session, refresh: refresh, mainStart: started, launchCost: 0)
                return
            }
            #endif
            let snapshot = try game.captureCheck()
            let launched = uptime
            let requestID = coverageRequest?.id
            guard !reader.busy else { reader.recordSkippedTick(); return }
            let input = recoverySnapshot()
            if inputEnabled { peak("inputSnapshot", uptime - launched) }
            #if DEBUG
            let hold = delayNextLookup
            let phaseToDelay = delayNextPhase
            let signals = hold == nil ? nil : delayProbeSignals
            let alternate = compareWindowReads && (1...2).contains((watchdogTicks - 1) % 4)
            #endif
            let accepted = reader.submit(extendedRecovery: input != nil, onWindowDelay: { [weak self] report in
                guard let self, self.frames.session == session, self.target === game,
                      self.canSuspendInput(since: input) else { return false }
                return self.waitForWindow(report)
            }, read: { trace in
                #if DEBUG
                defer { signals?.finished.signal() }
                return try snapshot.read(byID: alternate) { phase in
                    trace.enter(phase)
                    if phase == phaseToDelay, let hold {
                        signals?.entered.signal()
                        _ = hold.wait(timeout: .now() + 5)
                    }
                }
                #else
                return try snapshot.read(stage: trace.enter)
                #endif
            }) { [weak self] result in
                guard let self, self.frames.session == session, self.target === game else { return }
                let resumed = self.uptime
                #if DEBUG
                if self.compareWindowReads, let report = reader.lastReport {
                    print("LOOKUP-PROBE path=\(alternate ? "id" : "list") \(report.summary)")
                }
                #endif
                if let delayed = reader.delayedRead { self.slowestValidation = delayed }
                if let report = reader.lastReport,
                   report.expired || report.elapsed > (self.slowestValidation?.elapsed ?? 0) {
                    self.slowestValidation = report
                }
                do {
                    let durations = try result.get()
                    self.peak("workerRoundTrip", resumed - launched)
                    self.recordCheck(durations)
                    try self.checkSelection()
                    let scaleStart = self.uptime
                    try game.validateScreenScale()
                    self.validationDeadline = nil
                    if self.verifyingWindow {
                        self.inputChangedAt = DispatchTime.now().uptimeNanoseconds
                        self.verifyingWindow = false
                        self.freshRecoveries += 1
                        self.status = "WoW window verified. Choose Enable Input to resume control."
                    }
                    self.peak("scale", self.uptime - scaleStart)
                    self.completeTick(session: session, refresh: refresh,
                                      mainStart: resumed, launchCost: self.launchCost)
                    if let pending = self.coverageRequest, pending.id == requestID {
                        self.coverageRequest = nil
                        let r = game.frame
                        pending.deliver(Coverage(pid: game.pid,
                            frame: ScreenRect(x: r.minX, y: r.minY, width: r.width, height: r.height),
                            title: game.contentQuartzFrame.minY - r.minY))
                    }
                } catch {
                    self.stop(error.localizedDescription, validationTimeout: error is WatchdogReader.Timeout)
                }
            }
            if accepted {
                validationDeadline = reader.initialDeadline
                #if DEBUG
                delayNextLookup = nil
                delayNextPhase = .windowInfo
                #endif
                launchCost = uptime - started
            }
        } catch { stop(error.localizedDescription) }
    }

    private func completeTick(session: UUID, refresh: Bool,
                              mainStart: TimeInterval, launchCost: TimeInterval) {
        _ = frames.presented(for: session, at: uptime)
        let validated = uptime
        if refresh { refreshBridgeGeometry() }
        let end = uptime
        completedChecks += 1
        if refresh { peak("geometry", end - validated) }
        let cost = end - mainStart + launchCost
        uiSeconds += cost
        watchdogPeak = max(watchdogPeak, cost)
        // Keep the session clock at actual completion, excluding worker wait.
        streamOutput?.recordWatchdog(started: mainStart - launchCost, validated: validated,
                                     refreshed: refresh ? end : nil)
    }

    var cursorBridgeActive: Bool { cursorBridge?.isActive == true }

    func validatedCoverage(pid: pid_t) -> (frame: ScreenRect, title: Double)? {
        guard running, ready, !verifyingWindow, !validationExpired, let target, target.pid == pid else { return nil }
        do {
            try checkSelection()
            try target.validateCapture()
        } catch { return nil }
        let r = target.frame
        return (ScreenRect(x: r.minX, y: r.minY, width: r.width, height: r.height),
                target.contentQuartzFrame.minY - r.minY)
    }

    func recordStatusPoll(started: TimeInterval) {
        streamOutput?.recordStatusPoll(started: started, ended: uptime)
    }

    static func normalizedContentsRect(crop: CGRect, bitmapSize: CGSize) -> CGRect {
        guard bitmapSize.width > 0, bitmapSize.height > 0 else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        return CGRect(
            x: crop.minX / bitmapSize.width,
            y: (bitmapSize.height - crop.maxY) / bitmapSize.height,
            width: crop.width / bitmapSize.width,
            height: crop.height / bitmapSize.height
        )
    }

    var timingSnapshot: ProjectionTiming? { streamOutput?.timingSnapshot }

    var diagnosticDetail: String {
        let err = lastInputError.isEmpty ? "none" : lastInputError
        let msg = status.isEmpty ? "idle" : status
        let bridgeDesc = running
            ? (cursorBridge?.isActive == true ? "tap" : "fallback")
            : "idle(last=\(lastBridgeMode))"
        let caged = cursorBridge?.isCaged == true ? "yes" : "no"
        let rate = systemCaptureRate ? "system" : "60fps"
        let overlay = showPointerOverlay ? "on" : "off"
        let placement = outputSides.map { "Mainhand \($0.mainhand.rawValue) by desktop position" } ?? "saved screens"
        let timing = (streamOutput?.timingSummary ?? lastTiming).map {
            "\n" + $0 + " watchdogPeak=\(Int((watchdogPeak * 1000).rounded()))ms"
        } ?? ""
        return "Projection: running=\(running ? "yes" : "no"), ready=\(ready ? "yes" : "no"), input=\(inputEnabled ? "on" : "off"), bridge=\(bridgeDesc), caged=\(caged), cursorReturn=\(cursorReturnStatus), borderless=\(borderless ? "yes" : "no"), overlay=\(overlay), captureRate=\(rate), forwarded=\(forwardedEvents), lastEvent=\(lastEventSummary), lastInputError=\(err), verifyingWindow=\(verifyingWindow), viewOnly=\(viewOnlyEntries), recovered=\(freshRecoveries), status=\(msg)" + timing
            + "\nProjection outputs: " + placement
            + (cursorBridge.map { "\n" + $0.diagnosticDetail } ?? "")
            + (completedChecks > 0 || slowestValidation != nil ? "\n" + watchdogSummary : "")
            + (slowestValidation == nil ? "" : "\n" + validationSummary)
    }

    nonisolated override init() { super.init() }

    func beginProjection(game: ProjectedGame, source: CGDirectDisplayID, selectionCurrent: @escaping () -> Bool) -> UUID? {
        stop()
        cursorReturnStatus = "none"
        let physicalScreens = nonSourceScreens(excluding: source)
        guard !physicalScreens.isEmpty else {
            status = "Connect an output display separate from the WoW source display."
            return nil
        }
        let chosen: [NSScreen]
        do { chosen = try chooseScreens(from: physicalScreens) }
        catch { status = error.localizedDescription; return nil }
        target = game
        sourceDisplayID = source
        self.selectionCurrent = selectionCurrent
        running = true
        inputChangedAt = DispatchTime.now().uptimeNanoseconds
        forwardedEvents = 0
        lastEventSummary = "none"
        lastInputError = ""
        status = "Waiting for the first WoW frame..."
        let current = frames.begin(at: uptime)
        watchdogTicks = 0
        watchdogPeak = 0
        tapPending = false
        tapChecks = 0
        tapRepairs = 0
        completedChecks = 0
        stoppedSkips = 0
        viewOnlyEntries = 0
        freshRecoveries = 0
        slowestValidation = nil
        uiSeconds = 0
        stagePeaks.removeAll()
        lastTiming = nil
        let bitmapSize = CGSize(width: game.bitmapWidth, height: game.bitmapHeight)
        open("Mainhand", surface: game.mainhand, bitmapSize: bitmapSize, screen: chosen[0])
        open("Workspace", surface: game.workspace, bitmapSize: bitmapSize, screen: chosen[1])
        if outputSides != nil, !zip(windows, chosen).allSatisfy({ $0.0.screen == $0.1 }) {
            stop("Could not place both projection windows on their assigned sides. Check macOS Displays.")
            return nil
        }
        return current
    }

    @available(macOS 14.0, *)
    func start(game: ProjectedGame, source: CGDirectDisplayID, selectionCurrent: @escaping () -> Bool) {
        guard let current = beginProjection(game: game, source: source, selectionCurrent: selectionCurrent) else { return }
        installBridge()
        reader = WatchdogReader()
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick(session: current) }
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
                let config = Self.captureConfiguration(width: game.bitmapWidth, height: game.bitmapHeight,
                                                       systemRate: self.systemCaptureRate)
                let output = StreamOutput(
                    session: current,
                    expectedWidth: game.bitmapWidth,
                    expectedHeight: game.bitmapHeight,
                    previousDelivery: self.previousDelivery,
                    onFrame: { [weak self] session, sampleBuffer, surface in
                        self?.present(session: session, sampleBuffer: sampleBuffer, surface: surface)
                    },
                    onHeartbeat: { [weak self] session in
                        guard let self, self.frames.session == session else { return }
                        _ = self.frames.presented(for: session, at: self.uptime)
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

    @available(macOS 14.0, *)
    static func captureConfiguration(width: Int, height: Int, systemRate: Bool = false) -> SCStreamConfiguration {
        let config = SCStreamConfiguration()
        config.width = width
        config.height = height
        config.minimumFrameInterval = systemRate ? .zero : CMTime(value: 1, timescale: 60)
        config.queueDepth = 5
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.ignoreShadowsSingleWindow = true
        config.showsCursor = true
        return config
    }

    func updateLayout(contents: Data) {
        if verifyingWindow || validationExpired {
            stop("The layout changed while checking the WoW window. Start projection again.")
            return
        }
        reader?.invalidate()
        target?.updateLayout(contents: contents)
    }

    func nonSourceScreens(excluding source: CGDirectDisplayID) -> [NSScreen] {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return NSScreen.screens.filter { screen in
            guard let id = (screen.deviceDescription[key] as? NSNumber)?.uint32Value else { return false }
            return id != source
        }
    }

    /// Report where the panels actually landed, including manual moves.
    func diagnosticRoles(nativeSource: CGDirectDisplayID?) -> [CGDirectDisplayID: [String]] {
        var result: [CGDirectDisplayID: [String]] = [:]
        if sourceDisplayID != 0 { result[sourceDisplayID] = ["source"] }
        if let nativeSource { result[nativeSource] = ["native-source"] }
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        for (window, role) in zip(windows, roles) {
            if let id = (window.screen?.deviceDescription[key] as? NSNumber)?.uint32Value {
                result[id, default: []].append(role)
            }
        }
        return result
    }

    static func screenIdentifier(_ screen: NSScreen) -> String? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        guard let id = (screen.deviceDescription[key] as? NSNumber)?.uint32Value else { return nil }
        if let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() {
            return CFUUIDCreateString(nil, uuid) as String
        }
        return screen.localizedName
    }

    /// Shared by the view-only preview and the interactive handoff.
    func chooseScreens(from available: [NSScreen]) throws -> [NSScreen] {
        if let outputSides {
            let pair = try outputSides.resolve(ProjectionSides.outputs(available))
            return try [pair.main, pair.work].map { id in
                guard let screen = available.first(where: { ProjectionSides.displayID($0) == id })
                else { throw ProjectionError("The output screens changed. Try projection again.") }
                return screen
            }
        }
        guard !available.isEmpty else { throw ProjectionError("Connect a separate output screen.") }
        let roleNames = ["Mainhand", "Workspace"]
        // Prefer non-main physical displays when multiple monitors exist so menu bars stay untouched.
        let nonMain = available.filter { $0.frame.origin != .zero }
        let orderedDefaults = nonMain.count >= roleNames.count ? nonMain : (nonMain + available.filter { $0.frame.origin == .zero })
        var result: [NSScreen] = []
        for (index, role) in roleNames.enumerated() {
            if let savedID = UserDefaults.standard.string(forKey: "projection.\(role).screen"),
               let matched = available.first(where: { Self.screenIdentifier($0) == savedID || $0.localizedName == savedID }) {
                result.append(matched)
            } else {
                result.append(orderedDefaults[min(index, orderedDefaults.count - 1)])
            }
        }
        return result
    }

    private func defaultTitledRect(role: String, screen: NSScreen) -> CGRect {
        let area = screen.visibleFrame
        let offset = role == "Workspace"
        return CGRect(x: area.minX + (offset ? 32 : 12), y: area.minY + (offset ? 22 : 52),
                      width: min(area.width * 0.8, 960), height: min(area.height * 0.7, 600))
    }

    private func savedTitledFrame(role: String, on screen: NSScreen) -> CGRect? {
        guard let array = UserDefaults.standard.array(forKey: "projection.\(role).frame") as? [Double],
              array.count == 4 else { return nil }
        let rect = CGRect(x: array[0], y: array[1], width: array[2], height: array[3])
        guard rect.width >= 200, rect.height >= 150, screen.visibleFrame.intersects(rect) else { return nil }
        return rect.intersection(screen.frame)
    }

    private func persistWindowPlacement(at index: Int) {
        guard index < windows.count, index < roles.count else { return }
        let window = windows[index]
        let role = roles[index]
        // Keep the user's ordinary placement intact while a side override is active.
        if outputSides == nil, let screen = window.screen, let sid = Self.screenIdentifier(screen) {
            UserDefaults.standard.set(sid, forKey: "projection.\(role).screen")
        }
        if window.styleMask.contains(.titled) {
            let f = window.frame
            if index < savedTitledFrames.count { savedTitledFrames[index] = f }
            guard outputSides == nil else { return }
            UserDefaults.standard.set([Double(f.minX), Double(f.minY), Double(f.width), Double(f.height)],
                                      forKey: "projection.\(role).frame")
        }
    }

    func present(session: UUID, sampleBuffer: CMSampleBuffer, surface: IOSurface) {
        guard frames.session == session, target != nil else { return }
        do {
            try checkSelection()
        } catch {
            stop(error.localizedDescription)
            return
        }
        guard frames.presented(for: session, at: uptime), views.count >= 2 else { return }
        displayFrame(sampleBuffer, surface: surface)
        if !ready {
            ready = true
            refreshBridgeGeometry()
            status = "Projecting WoW. Enable Projection Input (or press Ctrl+Option+Cmd+O) to play."
            onLog?("Ready.")
        }
    }

    private var previousDelivery: Bool {
        #if DEBUG
        return previousDeliveryProbe
        #else
        return false
        #endif
    }

    private func displayFrame(_ sampleBuffer: CMSampleBuffer, surface: IOSurface) {
        activeSampleBuffer = sampleBuffer
        #if DEBUG
        if previousDelivery {
            for view in views {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                view.show(surface)
                CATransaction.commit()
            }
            return
        }
        #endif
        // Submit both crops together while retaining the same backing frame.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for view in views { view.show(surface) }
        CATransaction.commit()
    }

    private func borderlessTargetFrame(for screen: NSScreen) -> CGRect {
        screen.frame.origin == .zero ? screen.visibleFrame : screen.frame
    }

    private func open(_ role: String, surface: ProjectionSurface, bitmapSize: CGSize, screen: NSScreen) {
        let saved = outputSides == nil ? savedTitledFrame(role: role, on: screen) : nil
        let titledRect = saved ?? defaultTitledRect(role: role, screen: screen)
        let initialMask: NSWindow.StyleMask = borderless
            ? [.borderless, .nonactivatingPanel]
            : [.titled, .resizable, .closable, .nonactivatingPanel]
        let initialRect = borderless ? borderlessTargetFrame(for: screen) : titledRect
        let window = ProjectionPanel(contentRect: initialRect,
                                     styleMask: initialMask,
                                     backing: .buffered, defer: false)
        window.isFloatingPanel = false
        window.hidesOnDeactivate = false
        window.acceptsMouseMovedEvents = true
        window.collectionBehavior = [.fullScreenNone]
        let view = ProjectionView(surface: surface, bitmapSize: bitmapSize, role: role)
        view.projector = self
        window.contentView = view
        window.title = "Offhand · " + role
        window.isReleasedWhenClosed = false
        window.delegate = self
        windows.append(window)
        views.append(view)
        roles.append(role)
        savedTitledFrames.append(titledRect)
        if outputSides != nil {
            // Titled windows created below the primary can be constrained to it.
            window.setFrame(window.frameRect(forContentRect: initialRect), display: true)
        }
        window.orderFront(nil)
    }

    func toggleBorderless() {
        borderless.toggle()
        UserDefaults.standard.set(borderless, forKey: Self.borderlessDefaultsKey)
        for index in windows.indices {
            let window = windows[index]
            let role = roles[index]
            let screen = window.screen ?? nonSourceScreens(excluding: sourceDisplayID).first ?? NSScreen.main
            if borderless {
                if window.styleMask.contains(.titled) {
                    persistWindowPlacement(at: index)
                }
                window.styleMask = [.borderless, .nonactivatingPanel]
                if let screen {
                    window.setFrame(borderlessTargetFrame(for: screen), display: true)
                }
            } else {
                window.styleMask = [.titled, .resizable, .closable, .nonactivatingPanel]
                window.title = "Offhand · " + role
                let targetFrame = (index < savedTitledFrames.count ? savedTitledFrames[index] : nil)
                    ?? screen.map { defaultTitledRect(role: role, screen: $0) }
                if let targetFrame {
                    window.setFrame(targetFrame, display: true)
                }
            }
            views[index].updatePointerDisplay()
        }
        refreshBridgeGeometry()
    }

    func togglePointerOverlay() {
        showPointerOverlay.toggle()
        UserDefaults.standard.set(showPointerOverlay, forKey: Self.pointerOverlayDefaultsKey)
        cursorBridge?.setShowMirroredPointer(showPointerOverlay)
        if !showPointerOverlay { clearMirroredPointers() }
        views.forEach { $0.updatePointerDisplay() }
    }

    private func projectionQuartzFrames() -> [CGRect] {
        let primaryHeight = Screens.primaryHeight
        return windows.map { window in
            let f = window.frame
            return CGRect(x: f.minX, y: primaryHeight - f.maxY, width: f.width, height: f.height)
        }
    }

    private func installBridge() {
        let session = frames.session
        let bridge = CursorBridge(
            onToggleInput: { [weak self] enable, timestamp in
                Task { @MainActor in
                    guard let self, self.frames.session == session else { return }
                    self.requestInput(enable, timestamp: timestamp)
                }
            },
            onExitToPhysical: { [weak self] reason in
                Task { @MainActor in
                    guard let self, self.frames.session == session, self.inputAvailable else { return }
                    self.clearMirroredPointers()
                    if let reason {
                        self.disarm(statusMessage: reason, warpBack: false)
                    }
                }
            },
            onEnterVirtual: { [weak self] role, targetPoint in
                Task { @MainActor in
                    guard let self, self.frames.session == session, self.inputAvailable,
                          self.cursorBridge?.isCaged == true else { return }
                    self.activateGameApp()
                    self.forwardedEvents += 1
                    self.lastEventSummary = "\(role) bridge (\(Int(targetPoint.x)),\(Int(targetPoint.y)))"
                }
            },
            onMirroredPointer: { [weak self] role, normalized in
                Task { @MainActor in
                    guard let self, self.frames.session == session, self.inputAvailable else { return }
                    self.updateMirroredPointer(role: role, normalized: normalized)
                }
            }
        )
        let started = bridge.start()
        lastBridgeMode = started ? "tap" : "fallback"
        bridge.setShowMirroredPointer(showPointerOverlay)
        cursorBridge = bridge
        refreshBridgeGeometry()
    }

    private func clearMirroredPointers() {
        for view in views { view.setMirroredNormalized(nil) }
    }

    private func updateMirroredPointer(role: String?, normalized: CGPoint?) {
        for (index, view) in views.enumerated() {
            if let role, index < roles.count, roles[index] == role {
                view.setMirroredNormalized(normalized)
            } else {
                view.setMirroredNormalized(nil)
            }
        }
    }

    private func activateGameApp() {
        guard let target, let app = NSRunningApplication(processIdentifier: target.pid), !app.isActive else { return }
        if #available(macOS 14.0, *) { NSApp?.yieldActivation(to: app) }
        app.activate(options: [])
    }

    func projectionTargets() -> [CursorBridge.ProjectionTarget] {
        guard let target else { return [] }
        let primaryHeight = Screens.primaryHeight
        let contentFrame = target.contentQuartzFrame
        let scale = target.scale
        let canvasHeight = Double(contentFrame.height) * scale
        return zip(roles, views).compactMap { role, view in
            guard let window = view.window else { return nil }
            let fitted = view.surface.fitted(in: view.bounds)
            guard fitted.width > 0, fitted.height > 0 else { return nil }
            let winRect = view.convert(fitted, to: nil)
            let appKitScreenRect = window.convertToScreen(winRect)
            let imgQuartz = CGRect(x: appKitScreenRect.minX,
                                   y: primaryHeight - appKitScreenRect.maxY,
                                   width: appKitScreenRect.width,
                                   height: appKitScreenRect.height)
            let px = view.surface.pixels
            let srcQuartz = CGRect(
                x: contentFrame.minX + px.minX / scale,
                y: contentFrame.minY + (canvasHeight - px.maxY) / scale,
                width: px.width / scale,
                height: px.height / scale
            )
            return CursorBridge.ProjectionTarget(role: role, imageRect: imgQuartz, sourceRect: srcQuartz)
        }
    }

    private func refreshBridgeGeometry() {
        guard let target, let bridge = cursorBridge else { return }
        let primaryHeight = Screens.primaryHeight
        let contentFrame = target.contentQuartzFrame
        let entries = projectionTargets()
        let physicalScreens = nonSourceScreens(excluding: sourceDisplayID)
        let nonMainPhysical = physicalScreens.first(where: { $0.frame.origin != .zero })
        let fallbackScreen = nonMainPhysical ?? physicalScreens.first ?? NSScreen.main
        let exitQuartz: CGPoint = {
            if let firstWindow = windows.first {
                let wf = firstWindow.frame
                let f = CGRect(x: wf.minX, y: primaryHeight - wf.maxY, width: wf.width, height: wf.height)
                return CGPoint(x: f.midX, y: f.midY)
            }
            if let screen = fallbackScreen {
                let sf = screen.frame
                let f = CGRect(x: sf.minX, y: primaryHeight - sf.maxY, width: sf.width, height: sf.height)
                return CGPoint(x: f.midX, y: f.midY)
            }
            return CGPoint(x: 100, y: 100)
        }()

        // Pick a point outside projection imageRects when top-edge exit returns to a physical monitor.
        let nonProjScreen = physicalScreens.first { screen in
            let sf = screen.frame
            let sq = CGRect(x: sf.minX, y: primaryHeight - sf.maxY, width: sf.width, height: sf.height)
            return !entries.contains(where: { $0.imageRect.width * $0.imageRect.height > sq.width * sq.height * 0.85 && sq.intersects($0.imageRect) })
        }
        let topExitPoint: CGPoint? = nonProjScreen.map { screen in
            let sf = screen.frame
            return CGPoint(x: sf.midX, y: primaryHeight - sf.midY)
        } ?? windows.first.flatMap { window -> CGPoint? in
            guard window.styleMask.contains(.titled) else { return nil }
            let wf = window.frame
            return CGPoint(x: wf.midX, y: primaryHeight - wf.maxY + 12)
        }

        bridge.updateGeometry(
            virtualScreen: target.displayFrame,
            wowContent: contentFrame,
            defaultExit: exitQuartz,
            topExitPoint: topExitPoint,
            projections: entries,
            inputEnabled: inputEnabled,
            showMirroredPointer: showPointerOverlay
        )
    }

    private func installFallbackMonitors() {
        removeFallbackMonitors()
        let armedAt = inputChangedAt
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if Self.matchesToggleHotkey(event) || Self.matchesReleaseHotkey(event) {
                Task { @MainActor in
                    guard let self, self.inputChangedAt == armedAt, self.inputEnabled else { return }
                    self.disarm()
                }
                return nil
            }
            return event
        }
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard Self.matchesToggleHotkey(event) || Self.matchesReleaseHotkey(event) else { return }
            Task { @MainActor in
                guard let self, self.inputChangedAt == armedAt, self.inputEnabled else { return }
                self.disarm()
            }
        }
        globalMouseUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp, .rightMouseUp]) { [weak self] event in
            guard event.cgEvent?.getIntegerValueField(.eventSourceUserData) != ProjectedGame.syntheticEventTag else { return }
            Task { @MainActor in
                guard let self, self.inputChangedAt == armedAt, self.inputEnabled, self.target?.isDragging == true else { return }
                self.target?.release(forbiddenFrames: self.projectionQuartzFrames())
            }
        }
    }

    private func removeFallbackMonitors() {
        if let localKeyMonitor { NSEvent.removeMonitor(localKeyMonitor); self.localKeyMonitor = nil }
        if let globalKeyMonitor { NSEvent.removeMonitor(globalKeyMonitor); self.globalKeyMonitor = nil }
        if let globalMouseUpMonitor { NSEvent.removeMonitor(globalMouseUpMonitor); self.globalMouseUpMonitor = nil }
    }

    private static func matchesToggleHotkey(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.control, .option, .command, .shift])
        return !event.isARepeat && event.keyCode == 31 && flags == [.control, .option, .command]
    }

    private static func matchesReleaseHotkey(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.control, .option, .command, .shift])
        return !event.isARepeat && event.keyCode == 53 && flags.contains(.option) && !flags.contains(.command) && !flags.contains(.control)
    }

    private func checkSelection() throws {
        guard selectionCurrent?() == true else { throw ProjectionError("The selected game or layout changed.") }
    }

    func toggleInput() {
        requestInput(!inputEnabled, timestamp: DispatchTime.now().uptimeNanoseconds)
    }

    // Resolve the intent when the event occurs. An old release is never an
    // enable request, even if verification finishes before its task runs.
    func requestInput(_ enable: Bool, timestamp: UInt64) {
        guard timestamp > inputChangedAt, enable != inputEnabled, !verifyingWindow else { return }
        if !enable { disarm(); return }
        guard ready, !validationExpired, let target else { return }
        do {
            try checkSelection()
            try target.authorizeInput()
            guard frames.allowsInput(at: uptime) else { throw ProjectionError("Wait for a fresh WoW frame and try again.") }
            refreshBridgeGeometry()
            guard !validationExpired else { return }
            inputChangedAt = DispatchTime.now().uptimeNanoseconds
            inputEnabled = true
            lastInputError = ""
            if cursorBridge?.isActive == true {
                cursorBridge?.setInputEnabled(true)
                if let role = cursorBridge?.warpImmediatelyIfInsideProjection() {
                    activateGameApp()
                    forwardedEvents += 1
                    lastEventSummary = "\(role) bridge active"
                }
            } else {
                installFallbackMonitors()
            }
            views.forEach { $0.updatePointerDisplay() }
            status = "Projection input on. Hover a projection window to control WoW; press Ctrl+Opt+Cmd+O or Option+Esc to release."
        } catch {
            lastInputError = error.localizedDescription
            status = error.localizedDescription
        }
    }

    func pointer(_ phase: ButtonPhase, button: MouseButton, role: String,
                 pixel: (x: Int, y: Int)?, modifiers: CGEventFlags, returnCursor: CGPoint?) {
        guard inputAvailable, cursorBridge?.isActive != true, let target else { return }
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
            disarm(statusMessage: "Projection input paused: \(error.localizedDescription)")
            onLog?("Input paused: \(error.localizedDescription)")
        }
    }

    func scroll(role: String, pixel: (x: Int, y: Int)?, deltaY: Int32, deltaX: Int32,
                modifiers: CGEventFlags, returnCursor: CGPoint?) {
        guard inputAvailable, cursorBridge?.isActive != true, let target, let pixel, !target.isDragging else { return }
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
            disarm(statusMessage: "Projection input paused: \(error.localizedDescription)")
            onLog?("Input paused: \(error.localizedDescription)")
        }
    }

    func disarm(statusMessage: String? = nil, warpBack: Bool = true, validationTimeout: Bool = false) {
        if let task = cursorReturnTask {
            task.cancel()
            cursorReturnTask = nil
            cursorReturnStatus = "cancelled"
        }
        inputChangedAt = DispatchTime.now().uptimeNanoseconds
        removeFallbackMonitors()
        let held = NSEvent.pressedMouseButtons != 0
        let entry = cursorBridge?.setInputEnabled(false, warpBack: warpBack && !held)
        if validationTimeout, inputEnabled, warpBack, held, let entry, let target,
           let pending = DeferredCursorReturn(entry: entry, sourceID: sourceDisplayID,
                                              sourceFrame: target.displayFrame,
                                              panelIDs: Set(windows.compactMap {
                                                  ($0.screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
                                              })) {
            cursorReturnStatus = "waiting"
            cursorReturnTask = Task { @MainActor [weak self] in
                var pending = pending
                #if DEBUG
                pending.fixturePhysicalIDs = self?.fixturePhysicalIDs
                #endif
                while self != nil {
                    do { try await Task.sleep(nanoseconds: 25_000_000) } catch { return }
                    guard !Task.isCancelled, let self, !self.running else { return }
                    let result = pending.poll()
                    if result == .waiting { continue }
                    self.cursorReturnTask = nil
                    self.cursorReturnStatus = result.rawValue
                    return
                }
            }
        }
        target?.release(forbiddenFrames: projectionQuartzFrames())
        inputEnabled = false
        clearMirroredPointers()
        views.forEach { $0.updatePointerDisplay() }
        if let statusMessage {
            status = statusMessage
        } else if ready {
            status = "Projecting WoW. Projection input off (Ctrl+Opt+Cmd+O to enable)."
        }
    }

    func stop(_ reason: String = "", validationTimeout: Bool = false) {
        let wasActive = running || stream != nil
        let withdraw = wasActive && !verifyingWindow
        verifyingWindow = false
        #if DEBUG
        delayNextLookup = nil
        delayNextPhase = .windowInfo
        #endif
        frames.stop()
        capture?.cancel()
        capture = nil
        let activeStream = stream
        stream = nil
        if let streamOutput { lastTiming = streamOutput.timingSummary }
        streamOutput = nil
        activeSampleBuffer = nil
        Task { try? await activeStream?.stopCapture() }
        watchdog?.invalidate()
        watchdog = nil
        if let reader { stoppedSkips = reader.skipped }
        reader?.invalidate()
        reader = nil
        let pending = coverageRequest
        coverageRequest = nil
        disarm(validationTimeout: validationTimeout)
        validationDeadline = nil
        pending?.deliver(nil)
        if withdraw { withdrawCoverage?() }
        cursorBridge?.stop()
        cursorBridge = nil
        for index in windows.indices {
            persistWindowPlacement(at: index)
        }
        for window in windows { window.delegate = nil; window.close() }
        windows.removeAll()
        views.removeAll()
        roles.removeAll()
        savedTitledFrames.removeAll()
        target = nil
        selectionCurrent = nil
        sourceDisplayID = 0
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
        if let window = notification.object as? ProjectionPanel,
           let idx = windows.firstIndex(where: { $0 === window }) {
            persistWindowPlacement(at: idx)
            windows.remove(at: idx)
            views.remove(at: idx)
            roles.remove(at: idx)
            savedTitledFrames.remove(at: idx)
        }
        stop("Projection closed.")
    }

    func windowDidMove(_ notification: Notification) {
        if let window = notification.object as? ProjectionPanel,
           let idx = windows.firstIndex(where: { $0 === window }) {
            persistWindowPlacement(at: idx)
        }
        refreshBridgeGeometry()
    }

    func windowDidResignKey(_ notification: Notification) { interruptDrag() }
    func windowDidResize(_ notification: Notification) {
        interruptDrag()
        if let window = notification.object as? ProjectionPanel,
           let idx = windows.firstIndex(where: { $0 === window }) {
            persistWindowPlacement(at: idx)
        }
        refreshBridgeGeometry()
    }
    func interruptDrag() {
        if cursorBridge?.isActive != true, target?.isDragging == true { disarm() }
    }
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

@MainActor final class ProjectionView: NSView {
    let surface: ProjectionSurface
    let bitmapSize: CGSize
    let role: String
    weak var projector: WorkspaceProjector?
    private let videoLayer = CALayer()
    private let pointerLayer = CAShapeLayer()
    private var hoverPoint: CGPoint?
    private var mirroredNormalized: CGPoint?
    private var trackingArea: NSTrackingArea?

    init(surface: ProjectionSurface, bitmapSize: CGSize, role: String) {
        self.surface = surface
        self.bitmapSize = bitmapSize
        self.role = role
        super.init(frame: .zero)
        wantsLayer = true
        let root = layer ?? makeBackingLayer()
        if self.layer !== root { self.layer = root }
        root.backgroundColor = NSColor.black.cgColor
        videoLayer.contentsGravity = .resize
        videoLayer.magnificationFilter = .linear
        videoLayer.contentsRect = WorkspaceProjector.normalizedContentsRect(crop: surface.crop, bitmapSize: bitmapSize)
        root.addSublayer(videoLayer)

        pointerLayer.path = Self.makePointerPath()
        pointerLayer.fillColor = NSColor.white.cgColor
        pointerLayer.strokeColor = NSColor.black.cgColor
        pointerLayer.lineWidth = 1.5
        pointerLayer.lineJoin = .round
        pointerLayer.isHidden = true
        root.addSublayer(pointerLayer)
    }
    required init?(coder: NSCoder) { nil }
    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { projector?.inputEnabled == true }

    override func makeBackingLayer() -> CALayer {
        let backing = CALayer()
        backing.backgroundColor = NSColor.black.cgColor
        return backing
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        videoLayer.frame = surface.fitted(in: bounds)
        CATransaction.commit()
        updatePointerDisplay()
    }

    func show(_ ioSurface: IOSurface) {
        videoLayer.contents = ioSurface
    }

    func setMirroredNormalized(_ point: CGPoint?) {
        if mirroredNormalized == point { return }
        mirroredNormalized = point
        updatePointerDisplay()
    }

    func updatePointerDisplay() {
        let fitted = surface.fitted(in: bounds)
        let enabled = projector?.inputEnabled == true
        let bridgeActive = projector?.cursorBridgeActive == true
        let overlayAllowed = !bridgeActive || projector?.showPointerOverlay == true
        var pointerPoint: CGPoint?
        if enabled && overlayAllowed {
            if let norm = mirroredNormalized, fitted.width > 0, fitted.height > 0 {
                pointerPoint = CGPoint(x: fitted.minX + norm.x * fitted.width,
                                       y: fitted.maxY - norm.y * fitted.height)
            } else if !bridgeActive, let pt = hoverPoint, surface.pixel(at: pt, in: bounds) != nil {
                pointerPoint = pt
            }
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let pt = pointerPoint {
            pointerLayer.position = pt
            pointerLayer.isHidden = false
        } else {
            pointerLayer.isHidden = true
        }
        CATransaction.commit()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(rect: bounds,
                                  options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        trackingArea = area
    }

    private static func makePointerPath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: .zero)
        path.addLine(to: CGPoint(x: 0, y: -15))
        path.addLine(to: CGPoint(x: 4, y: -11.5))
        path.addLine(to: CGPoint(x: 6.5, y: -16.5))
        path.addLine(to: CGPoint(x: 8.5, y: -15.5))
        path.addLine(to: CGPoint(x: 6, y: -10.5))
        path.addLine(to: CGPoint(x: 11, y: -10.5))
        path.closeSubpath()
        return path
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
        if projector?.inputEnabled == true { updatePointerDisplay() }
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
        if projector?.inputEnabled == true { updatePointerDisplay() }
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

final class CursorBridge {
    struct ProjectionTarget {
        let role: String
        let imageRect: CGRect
        let sourceRect: CGRect

        func mapping(at point: CGPoint) -> (source: CGPoint, normalized: CGPoint)? {
            guard imageRect.contains(point) else { return nil }
            let nx = max(0, min(1, (point.x - imageRect.minX) / imageRect.width))
            let ny = max(0, min(1, (point.y - imageRect.minY) / imageRect.height))
            return (CGPoint(x: sourceRect.minX + nx * sourceRect.width,
                            y: sourceRect.minY + ny * sourceRect.height), CGPoint(x: nx, y: ny))
        }
    }

    private struct State {
        var virtualScreen: CGRect = .zero
        var wowContent: CGRect = .zero
        var defaultExit: CGPoint = CGPoint(x: 100, y: 100)
        var topExitPoint: CGPoint?
        var projections: [ProjectionTarget] = []
        var inputEnabled = false
        var validationDeadline: DispatchTime?
        var revision: UInt64 = 0
        var expired: Bool { validationDeadline.map { DispatchTime.now() >= $0 } ?? false }
        var showMirroredPointer = false
        var caged = false
        var lastInsidePos: CGPoint?
        var returnPoint: CGPoint?
        var cooldownUntil: TimeInterval = 0
        var lastOverlayUptime: TimeInterval = 0
        var lastOverlayRole: String?
        var bounces = 0
        var outsideMoves = 0
        var topReleases = 0
        var tapTimeouts = 0
        var disabledCallbacks = 0

        func overlay(at point: CGPoint) -> (String?, CGPoint?) {
            guard let pr = projections.first(where: { $0.sourceRect.contains(point) }) else { return (nil, nil) }
            return (pr.role, CGPoint(x: (point.x - pr.sourceRect.minX) / pr.sourceRect.width,
                                     y: (point.y - pr.sourceRect.minY) / pr.sourceRect.height))
        }
    }

    private let lock = NSLock()
    private var state = State()
    #if DEBUG
    // Set only by the runner on the tap's main run loop, before disabling.
    var deferTapRepairForProbe = false
    #endif
    private var machPort: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    private let onToggleInput: @Sendable (Bool, UInt64) -> Void
    private let onExitToPhysical: @Sendable (String?) -> Void
    private let onEnterVirtual: @Sendable (String, CGPoint) -> Void
    private let onMirroredPointer: @Sendable (String?, CGPoint?) -> Void

    init(onToggleInput: @escaping @Sendable (Bool, UInt64) -> Void,
         onExitToPhysical: @escaping @Sendable (String?) -> Void,
         onEnterVirtual: @escaping @Sendable (String, CGPoint) -> Void,
         onMirroredPointer: @escaping @Sendable (String?, CGPoint?) -> Void) {
        self.onToggleInput = onToggleInput
        self.onExitToPhysical = onExitToPhysical
        self.onEnterVirtual = onEnterVirtual
        self.onMirroredPointer = onMirroredPointer
    }

    deinit { stop() }

    var isActive: Bool {
        lock.lock()
        defer { lock.unlock() }
        return machPort != nil
    }

    var idleRevision: UInt64? {
        lock.lock()
        defer { lock.unlock() }
        guard machPort != nil, state.inputEnabled, !state.caged else { return nil }
        return state.revision
    }

    func setValidationDeadline(_ deadline: DispatchTime?) {
        lock.lock()
        state.validationDeadline = deadline
        lock.unlock()
    }

    var isCaged: Bool {
        lock.lock()
        defer { lock.unlock() }
        return state.caged
    }

    func start() -> Bool {
        stop()
        let mask: CGEventMask =
            (1 << CGEventType.mouseMoved.rawValue) |
            (1 << CGEventType.leftMouseDragged.rawValue) |
            (1 << CGEventType.rightMouseDragged.rawValue) |
            (1 << CGEventType.otherMouseDragged.rawValue) |
            (1 << CGEventType.keyDown.rawValue)
        let ptr = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, ref -> Unmanaged<CGEvent>? in
                guard let ref else { return Unmanaged.passUnretained(event) }
                let bridge = Unmanaged<CursorBridge>.fromOpaque(ref).takeUnretainedValue()
                return bridge.handleEvent(type: type, event: event)
            },
            userInfo: ptr
        ) else {
            return false
        }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        lock.lock()
        self.machPort = port
        self.runLoopSource = source
        lock.unlock()
        return true
    }

    func stop() {
        lock.lock()
        let port = machPort
        let source = runLoopSource
        machPort = nil
        runLoopSource = nil
        state.caged = false
        state.inputEnabled = false
        state.lastInsidePos = nil
        lock.unlock()
        if let port { CFMachPortInvalidate(port) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
    }

    // Retain the exact port during the query. Invalidation on stop is
    // independent of lifetime and a replacement gets a different identity.
    struct Tap: @unchecked Sendable {
        let port: CFMachPort
        var enabled: Bool { CFMachPortIsValid(port) && CGEvent.tapIsEnabled(tap: port) }
    }

    var currentTap: Tap? {
        lock.lock()
        defer { lock.unlock() }
        guard let machPort else { return nil }
        return Tap(port: machPort)
    }

    func updateGeometry(virtualScreen: CGRect, wowContent: CGRect, defaultExit: CGPoint,
                        topExitPoint: CGPoint?, projections: [ProjectionTarget],
                        inputEnabled: Bool, showMirroredPointer: Bool) {
        lock.lock()
        state.virtualScreen = virtualScreen
        state.wowContent = wowContent
        state.defaultExit = defaultExit
        state.topExitPoint = topExitPoint
        state.projections = projections
        state.inputEnabled = inputEnabled
        state.showMirroredPointer = showMirroredPointer
        lock.unlock()
    }

    var diagnosticDetail: String {
        lock.lock()
        defer { lock.unlock() }
        let role = state.caged ? state.lastInsidePos.flatMap { state.overlay(at: $0).0 } : nil
        return "Cursor bridge: region=\(role ?? "none") topReleases=\(state.topReleases) uncagedBounces=\(state.bounces) outsideWhileCaged=\(state.outsideMoves) tapTimeouts=\(state.tapTimeouts) disabledCallbacks=\(state.disabledCallbacks)"
    }

    func setShowMirroredPointer(_ enabled: Bool) {
        lock.lock()
        state.showMirroredPointer = enabled
        let point = enabled && state.caged ? state.lastInsidePos : nil
        let current = point.map { state.overlay(at: $0) }
        state.lastOverlayRole = current?.0
        lock.unlock()
        // A stationary cursor may not emit another move after the toggle.
        if let current { onMirroredPointer(current.0, current.1) }
    }

    // Take the original physical entry under the same lock that clears the cage.
    @discardableResult
    func setInputEnabled(_ enabled: Bool, warpBack: Bool = true) -> CGPoint? {
        lock.lock()
        state.inputEnabled = enabled
        let wasCaged = state.caged
        let entry = state.returnPoint
        let exitPt = entry ?? state.defaultExit
        if !enabled {
            state.caged = false
            state.lastInsidePos = nil
            state.returnPoint = nil
        }
        lock.unlock()
        if !enabled {
            if wasCaged && warpBack {
                _ = CGWarpMouseCursorPosition(exitPt)
            }
            onMirroredPointer(nil, nil)
        }
        return !enabled && wasCaged ? entry : nil
    }

    func warpImmediatelyIfInsideProjection() -> String? {
        guard let pos = CGEvent(source: nil)?.location else { return nil }
        lock.lock()
        guard state.inputEnabled, !state.expired, !state.caged else {
            lock.unlock()
            return nil
        }
        for pr in state.projections {
            guard let (targetPt, normalized) = pr.mapping(at: pos) else { continue }
            state.revision &+= 1
            state.caged = true
            state.lastInsidePos = targetPt
            state.lastOverlayRole = pr.role
            state.returnPoint = pos
            let showOverlay = state.showMirroredPointer
            lock.unlock()
            _ = CGWarpMouseCursorPosition(targetPt)
            if showOverlay {
                onMirroredPointer(pr.role, normalized)
            }
            return pr.role
        }
        lock.unlock()
        return nil
    }

    // WindowServer processes the returned move after this tap. Keep its absolute
    // position in sync with the warp, or it can move the pointer straight back.
    private func redirect(_ event: CGEvent, to point: CGPoint) {
        event.location = point
        _ = CGWarpMouseCursorPosition(point)
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            lock.lock()
            if type == .tapDisabledByTimeout { state.tapTimeouts += 1 }
            state.revision &+= 1
            state.disabledCallbacks += 1
            let port = machPort
            lock.unlock()
            #if DEBUG
            if deferTapRepairForProbe { return Unmanaged.passUnretained(event) }
            #endif
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return Unmanaged.passUnretained(event)
        }

        if type == .keyDown {
            let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            if !isRepeat {
                let code = event.getIntegerValueField(.keyboardEventKeycode)
                let flags = event.flags.intersection([.maskControl, .maskAlternate, .maskCommand, .maskShift])
                if code == 31 && flags == [.maskControl, .maskAlternate, .maskCommand] {
                    lock.lock()
                    let enable = !state.inputEnabled
                    let expired = state.expired
                    lock.unlock()
                    if !enable || !expired { onToggleInput(enable, event.timestamp) }
                    return nil
                }
                if code == 53 && flags.contains(.maskAlternate) && !flags.contains(.maskCommand) && !flags.contains(.maskControl) {
                    lock.lock()
                    let isActiveInput = state.inputEnabled || state.caged
                    lock.unlock()
                    if isActiveInput {
                        onToggleInput(false, event.timestamp)
                        return nil
                    }
                }
            }
            return Unmanaged.passUnretained(event)
        }

        if type == .rightMouseDragged {
            return Unmanaged.passUnretained(event)
        }

        let p = event.location
        let now = ProcessInfo.processInfo.systemUptime

        lock.lock()
        let vs = state.virtualScreen
        let wc = state.wowContent
        if vs.isEmpty || wc.isEmpty {
            lock.unlock()
            return Unmanaged.passUnretained(event)
        }

        // A restarted tap can inherit a native drag from the previous projection.
        // Only redirect free motion, never take over an uncaged drag.
        if !state.caged && type != .mouseMoved {
            lock.unlock()
            return Unmanaged.passUnretained(event)
        }
        if vs.contains(p) && !state.caged {
            state.bounces += 1
            let bounce = CGPoint(x: state.defaultExit.x, y: min(max(state.defaultExit.y - 100, p.y), state.defaultExit.y + 100))
            lock.unlock()
            redirect(event, to: bounce)
            return Unmanaged.passUnretained(event)
        }

        guard state.inputEnabled, !state.expired else {
            lock.unlock()
            return Unmanaged.passUnretained(event)
        }

        if vs.contains(p) && state.caged {
            if p.y < wc.minY {
                state.topReleases += 1
                let topExit = state.topExitPoint
                let exitPt = topExit ?? state.defaultExit
                state.caged = false
                state.lastInsidePos = nil
                state.returnPoint = nil
                state.cooldownUntil = now + 0.5
                lock.unlock()
                redirect(event, to: exitPt)
                onExitToPhysical(topExit == nil ? "Cursor released at top edge. Enable Projection Input or press Ctrl+Opt+Cmd+O to resume." : nil)
                return Unmanaged.passUnretained(event)
            }
            let cx = min(max(p.x, wc.minX + 1), wc.maxX - 2)
            let cy = min(max(p.y, wc.minY), wc.maxY - 2)
            let clamped = CGPoint(x: cx, y: cy)
            let movedBack = abs(cx - p.x) >= 1 || abs(cy - p.y) >= 1
            state.lastInsidePos = clamped
            let (matchedRole, matchedNorm) = state.showMirroredPointer ? state.overlay(at: clamped) : (nil, nil)
            // The last move of a quick crossing must reach the other panel.
            let shouldUpdateOverlay = state.showMirroredPointer &&
                (state.lastOverlayRole != matchedRole || now - state.lastOverlayUptime >= 1.0 / 60.0)
            if shouldUpdateOverlay {
                state.lastOverlayUptime = now
                state.lastOverlayRole = matchedRole
            }
            lock.unlock()
            if movedBack { redirect(event, to: clamped) }
            if shouldUpdateOverlay { onMirroredPointer(matchedRole, matchedNorm) }
            return Unmanaged.passUnretained(event)
        }

        if state.caged, let last = state.lastInsidePos {
            state.outsideMoves += 1
            lock.unlock()
            redirect(event, to: last)
            return Unmanaged.passUnretained(event)
        }

        if now >= state.cooldownUntil {
            for pr in state.projections {
                guard let (targetPt, normalized) = pr.mapping(at: p) else { continue }
                state.revision &+= 1
                state.caged = true
                state.lastInsidePos = targetPt
                state.lastOverlayRole = pr.role
                state.returnPoint = p
                let showOverlay = state.showMirroredPointer
                lock.unlock()
                redirect(event, to: targetPt)
                onEnterVirtual(pr.role, targetPt)
                if showOverlay {
                    onMirroredPointer(pr.role, normalized)
                }
                return Unmanaged.passUnretained(event)
            }
        }

        lock.unlock()
        return Unmanaged.passUnretained(event)
    }
}

final class StreamOutput: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    private let session: UUID
    private let expectedWidth: Int
    private let expectedHeight: Int
    private let lock = NSLock()
    private var pendingFrame: (CMSampleBuffer, IOSurface)?
    private var deliveryScheduled = false
    private var heartbeatScheduled = false
    private let previousDelivery: Bool
    private var timing = ProjectionTiming()

    #if DEBUG
    func resetProbeTiming(trace: Bool) {
        lock.lock()
        // Ignore any pre-interval frame already enqueued. Never flush the
        // actual pending buffer or reset the projection safety deadlines.
        timing = ProjectionTiming()
        if trace { timing.beginProbeTrace() }
        lock.unlock()
    }
    #endif

    func recordWatchdog(started: TimeInterval, validated: TimeInterval, refreshed: TimeInterval?) {
        lock.lock()
        timing.watchdog(started: started, validated: validated, refreshed: refreshed)
        lock.unlock()
    }

    func recordStatusPoll(started: TimeInterval, ended: TimeInterval) {
        lock.lock()
        timing.statusPoll(started: started, ended: ended)
        lock.unlock()
    }

    var timingSnapshot: ProjectionTiming {
        lock.lock()
        defer { lock.unlock() }
        return timing
    }

    var timingSummary: String {
        let sample = timingSnapshot
        return sample.summary + " " + sample.currentWait(at: ProcessInfo.processInfo.systemUptime)
    }
    private let onFrame: @MainActor @Sendable (UUID, CMSampleBuffer, IOSurface) -> Void
    private let onHeartbeat: @MainActor @Sendable (UUID) -> Void
    private let onError: @Sendable (UUID, String) -> Void

    init(session: UUID, expectedWidth: Int, expectedHeight: Int,
         previousDelivery: Bool = false,
         onFrame: @escaping @MainActor @Sendable (UUID, CMSampleBuffer, IOSurface) -> Void,
         onHeartbeat: @escaping @MainActor @Sendable (UUID) -> Void,
         onError: @escaping @Sendable (UUID, String) -> Void) {
        self.session = session
        self.expectedWidth = expectedWidth
        self.expectedHeight = expectedHeight
        self.onFrame = onFrame
        self.previousDelivery = previousDelivery
        self.onHeartbeat = onHeartbeat
        self.onError = onError
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sampleBuffer.isValid else { return }
        let entered = ProcessInfo.processInfo.systemUptime
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) else { return }
        let rawStatus: Int?
        if previousDelivery {
            rawStatus = (attachments as? [[String: Any]])?.first?[SCStreamFrameInfo.status.rawValue] as? Int
        } else {
            // Read just the status without bridging the whole metadata dictionary.
            let info = (attachments as NSArray).firstObject as? NSDictionary
            rawStatus = info?[SCStreamFrameInfo.status.rawValue] as? Int
        }
        guard let rawStatus, let status = SCFrameStatus(rawValue: rawStatus) else { return }
        switch status {
        case .idle, .blank, .suspended, .started:
            lock.lock()
            timing.heartbeat(at: entered, unchanged: status == .idle)
            let schedule = previousDelivery || !heartbeatScheduled
            heartbeatScheduled = true
            lock.unlock()
            if schedule {
                Task { @MainActor [weak self] in self?.drainHeartbeat() }
            }
            return
        case .stopped:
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
        guard let surfaceRef = CVPixelBufferGetIOSurface(pixelBuffer)?.takeUnretainedValue() else { return }
        let surface = unsafeBitCast(surfaceRef, to: IOSurface.self)

        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        lock.lock()
        timing.received(pts: pts, at: ProcessInfo.processInfo.systemUptime,
                        replacing: pendingFrame != nil, entered: entered)
        // A superseded buffer may release an IOSurface. Keep that out of
        // the critical section shared with the main thread.
        let replaced = previousDelivery ? nil : pendingFrame
        pendingFrame = (sampleBuffer, surface)
        let shouldSchedule = !deliveryScheduled
        if shouldSchedule { deliveryScheduled = true }
        lock.unlock()

        if shouldSchedule {
            Task { @MainActor [weak self] in
                self?.drainFrame()
            }
        }
        withExtendedLifetime(replaced) {}
    }

    @MainActor
    private func drainHeartbeat() {
        lock.lock()
        heartbeatScheduled = false
        lock.unlock()
        onHeartbeat(session)
    }

    @MainActor
    private func drainFrame() {
        lock.lock()
        let next = pendingFrame
        if next != nil { timing.dequeued(at: ProcessInfo.processInfo.systemUptime) }
        pendingFrame = nil
        deliveryScheduled = false
        lock.unlock()
        if let next {
            let start = ProcessInfo.processInfo.systemUptime
            onFrame(session, next.0, next.1)
            let end = ProcessInfo.processInfo.systemUptime
            lock.lock()
            timing.presented(started: start, ended: end)
            lock.unlock()
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: any Error) {
        onError(session, error.localizedDescription)
    }
}
