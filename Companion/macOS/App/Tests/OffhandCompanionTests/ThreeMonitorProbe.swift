import AppKit
import CoreMedia
import ScreenCaptureKit
import OffhandCore
import WorkspaceProjection
import XCTest
@testable import OffhandCompanion

/// Extra screens exist only on the disposable registration runner. Its real
/// display stays primary, above the translated copy of the reported desktop.
@MainActor
final class ThreeMonitorProbe {
    private var displays: [NativeVirtualDisplay] = []
    private let defaults = UserDefaults.standard
    private let keys = ["projection.Mainhand.screen", "projection.Workspace.screen",
                        "projection.Mainhand.frame", "projection.Workspace.frame", ProjectionSides.defaultsKey,
                        "projection.borderless", "projection.pointerOverlay"]

    enum GestureSuite { case validation, restart, removeOutput, removeSource, removeUnverified, removeThenMove }

    #if DEBUG
    func runGestures(bundle: URL, suite: GestureSuite) async throws {
        try await withDisplays { ids in
            try await arrange(ids, left: -603)
            try await exercise(ids, bundle: bundle, width: 3840, gestures: suite)
        }
    }
    #endif

    func run(bundle: URL) async throws {
        try await withDisplays { ids in
            // Earlier successful session, then both later 11-point shortfalls.
            for (left, width) in [(1994, 3834), (1905, 3829), (-631, 3829)] {
                print("DESKTOP-PROBE lowerLeft=\(left) measured=\(width)x1108")
                try await arrange(ids, left: CGFloat(left))
                try await exercise(ids, bundle: bundle, width: width)
            }
            #if DEBUG
            // Reuse the verified left-hand source with a fresh process.
            if ProcessInfo.processInfo.environment["OFFHAND_SCENE_OUTPUT"] != nil {
                try await pause(750)
                try await exercise(ids, bundle: bundle, width: 3829, scene: true)
            }
            #endif
            try await pause(750)
            try await arrange(ids, left: -603)
            let fixture = NativeGameFixture()
            defer { fixture.window.close() }
            try await fixture.checkAspectPlacement(upperID: ids[0], sourceID: ids[3])
            if #available(macOS 15, *) {
                try await checkSwappedSides(ids, fixture: fixture)
            }
        }
    }

    @available(macOS 15, *)
    private func checkSwappedSides(_ ids: [UInt32], fixture: NativeGameFixture) async throws {
        let source = ids[3]
        let original = ["Mainhand": ids[2], "Workspace": ids[1]]
        let swapped = ["Mainhand": ids[1], "Workspace": ids[2]]
        let saved = ["projection.Mainhand.screen", "projection.Workspace.screen"].map { defaults.string(forKey: $0) }
        XCTAssertNotNil(saved[0])
        XCTAssertNotNil(saved[1])
        XCTAssertNotEqual(saved[0], saved[1])
        let settings = WorkspaceProjector()
        func selected(_ projector: WorkspaceProjector) throws -> [UInt32] {
            let available = projector.nonSourceScreens(excluding: source)
            return try projector.chooseScreens(from: available).compactMap { ProjectionSides.displayID($0) }
        }
        XCTAssertNil(settings.outputSides)
        XCTAssertEqual(try selected(settings), [ids[2], ids[1]])
        settings.setOutputSide(.right, source: source, allowed: {})
        XCTAssertEqual(settings.outputSides?.mainhand, .right, settings.status)
        XCTAssertEqual(try selected(settings), [ids[2], ids[1]])
        try await fixture.checkSideProjection(source: source, expected: original, preview: false)

        // Swap the actual Quartz IDs occupying the two lower desktop slots.
        // Keep both previously saved UUIDs, the upper screen and the source.
        try await arrange([ids[0], ids[2], ids[1], source], left: -603)
        XCTAssertEqual(CGDisplayBounds(ids[1]).minX, 1317)
        XCTAssertEqual(CGDisplayBounds(ids[2]).minX, -603)
        let reopened = WorkspaceProjector()
        XCTAssertEqual(try selected(reopened), [ids[1], ids[2]])
        try await fixture.checkSideProjection(source: source, expected: swapped, preview: true)
        XCTAssertEqual(["projection.Mainhand.screen", "projection.Workspace.screen"].map { defaults.string(forKey: $0) }, saved)
        reopened.setOutputSide(.left, source: source, allowed: {})
        defaults.set(false, forKey: "projection.borderless")
        try await fixture.checkSideProjection(source: source, expected: original, preview: false)
        reopened.setOutputSide(nil, source: source, allowed: {})
        XCTAssertNil(ProjectionSides.saved())
        XCTAssertEqual(try selected(WorkspaceProjector()), [ids[2], ids[1]])
        print("SIDES-PROBE saved screens restored, left=\(ids[2]) right=\(ids[1])")
    }

    // Track every object before registration so failed reconnects are also
    // covered by the outer cleanup. WindowServer supplies the actual ID.
    func connectFixtureDisplay(_ display: NativeVirtualDisplay, width: Int) async throws -> UInt32 {
        let mode = try SourceDisplayMode(width: width, height: width == 3840 ? 1108 : 1080)
        displays.append(display)
        return try await Task.detached {
            try display.connect(mode, ready: { id, mode in
                DispatchQueue.main.sync { VirtualSourceController.matches(id, mode) }
            }, configureDisplay: { id, mode in
                DispatchQueue.main.sync { VirtualSourceController.applyLoDPIMode(id, mode) }
            }, inspect: { id in
                DispatchQueue.main.sync { VirtualSourceController.inspectDisplay(id) }
            }, pause: Self.waitForDisplayEvents)
        }.value
    }

    func withDisplays(_ exercise: ([UInt32]) async throws -> Void) async throws {
        let initial = Set(Screens.read().map(\.id))
        let preferences = keys.map { defaults.object(forKey: $0) }
        let cursor = try XCTUnwrap(CGEvent(source: nil)?.location)
        defer {
            for (key, value) in zip(keys, preferences) { defaults.set(value, forKey: key) }
            _ = CGWarpMouseCursorPosition(cursor)
        }
        defaults.removeObject(forKey: ProjectionSides.defaultsKey)
        do {
            var ids: [UInt32] = []
            let initialDisplays = [
                NativeVirtualDisplay(displayName: "Probe Upper", serial: 101),
                NativeVirtualDisplay(displayName: "Probe Left", serial: 102),
                NativeVirtualDisplay(displayName: "Probe Right", serial: 103),
                NativeVirtualDisplay()
            ]
            for (display, width) in zip(initialDisplays, [2560, 1920, 1920, 3840]) {
                let id = try await connectFixtureDisplay(display, width: width)
                guard !initial.contains(id), !ids.contains(id) else { throw ProjectionError("Display identity collision") }
                ids.append(id)
            }
            try await exercise(ids)
            print("DESKTOP-PROBE waiting for fixture windows to close")
            try await pause(750)
        } catch {
            print("DESKTOP-PROBE exercise failed before cleanup: \(error)")
            try await removeDisplays()
            throw error
        }
        try await removeDisplays()
        XCTAssertEqual(Set(Screens.read().map(\.id)), initial)
        print("DESKTOP-PROBE restored original display inventory")
    }

    // XCTest has no NSApplication.run() loop. On a cold launch Quartz can
    // already see the display while AppKit still has its notification queued.
    nonisolated private static func waitForDisplayEvents() {
        for _ in 0..<5 {
            Thread.sleep(forTimeInterval: 0.1)
            DispatchQueue.main.sync { NativeRegistrationTests.pumpEvents() }
        }
    }

    // Only release an object owned by this fixture. Simulate unexpected loss
    // without going through the UI's deliberate occupied-source protection.
    func removeFixtureDisplay(_ id: CGDirectDisplayID) async throws {
        guard id != CGMainDisplayID(), let display = displays.first(where: { $0.currentDisplayID == id }) else {
            throw ProjectionError("Not an owned test display \(id)")
        }
        try await Task.detached {
            try display.disconnect(checkRemoval: { current in
                guard current == id else { throw ProjectionError("Fixture display changed") }
            }, online: { current in
                DispatchQueue.main.sync { VirtualSourceController.stillListed(current) }
            }, pause: Self.waitForDisplayEvents)
        }.value
        guard !VirtualSourceController.stillListed(id) else {
            throw ProjectionError("Fixture display \(id) still listed")
        }
        print("DESKTOP-PROBE disconnected fixture display \(id)")
    }

    private func removeDisplays() async throws {
        var failure: Error?
        for display in displays.reversed() {
            guard let id = display.currentDisplayID else { continue }
            do { try await removeFixtureDisplay(id) }
            catch {
                print("DESKTOP-PROBE disconnect failed: \(error)")
                failure = error
            }
        }
        if let failure { throw failure }
    }

    func arrange(_ ids: [UInt32], left: CGFloat) async throws {
        let base = CGDisplayBounds(CGMainDisplayID()).maxY
        let onLeft = left < 0
        let rects = [
            CGRect(x: 0, y: base, width: 2560, height: 1080),
            CGRect(x: left, y: base + 1080, width: 1920, height: 1080),
            CGRect(x: left + 1920, y: base + 1080, width: 1920, height: 1080),
            CGRect(x: onLeft ? left - 3840 : 2560, y: base - 28, width: 3840, height: 1108)
        ]
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { throw ProjectionError("Begin arrangement") }
        for (id, rect) in zip(ids, rects) {
            guard CGConfigureDisplayOrigin(config, id, Int32(rect.minX), Int32(rect.minY)) == .success else {
                CGCancelDisplayConfiguration(config)
                throw ProjectionError("Arrange probe screen \(id)")
            }
        }
        guard CGCompleteDisplayConfiguration(config, .forSession) == .success else { throw ProjectionError("Commit arrangement") }
        for _ in 0..<50 {
            try await pause(100)
            let screens = Screens.read()
            if zip(ids, rects).allSatisfy({ id, rect in
                guard let d = screens.first(where: { $0.id == id }), d.scale == 1 else { return false }
                let r = d.frame.topLeft(primaryHeight: Screens.primaryHeight)
                return CGDisplayBounds(id) == rect && CGRect(x: r.x, y: r.y, width: r.width, height: r.height) == rect
            }) {
                print("DESKTOP-PROBE sourceLeft=\(onLeft) verified Quartz/AppKit \(rects)")
                return
            }
        }
        throw ProjectionError("Expected \(rects), actual \(ids.map { CGDisplayBounds($0) })")
    }

    func pause(_ milliseconds: UInt64) async throws {
        try await Task.sleep(nanoseconds: milliseconds * 1_000_000)
        NativeRegistrationTests.pumpEvents()
    }

    @available(macOS 14, *)
    func startProjection(_ projector: WorkspaceProjector, game: ProjectedGame,
                         source: CGDirectDisplayID, client: ClientProcess) async throws {
        projector.start(game: game, source: source, selectionCurrent: { !client.process.isTerminated })
        // The first callback may precede startCapture returning. Wait
        // for both presentation and publication of the active stream.
        for _ in 0..<100 {
            if !projector.running || (projector.ready && projector.timingSnapshot != nil) { break }
            try await pause(100)
        }
        guard projector.ready, projector.cursorBridgeActive, projector.timingSnapshot != nil else {
            throw ProjectionError(projector.diagnosticDetail)
        }
    }

    private func exercise(_ ids: [UInt32], bundle: URL, width: Int, scene: Bool = false, gestures: GestureSuite? = nil) async throws {
        let displays = Screens.read()
        let source = try XCTUnwrap(displays.first { $0.id == ids[3] })
        let desired = try Planner.plan(displays: displays, mainhand: source.number, workspace: source.number,
                                       titleBar: 28, layout: .split(gameOnLeft: false))
        var measured = source.frame
        measured.width = Double(width)
        let plan = try desired.readingWindow(measured, on: displays, workAreas: [source.id: source.frame],
                                            nativeSourceID: source.id)
        let fm = FileManager.default
        let directory = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        let layout = directory.appendingPathComponent("Interface/AddOns/Offhand/Core/CompanionTopology.lua")
        try fm.createDirectory(at: layout.deletingLastPathComponent(), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: directory) }
        let app = directory.appendingPathComponent(bundle.lastPathComponent)
        try fm.copyItem(at: bundle, to: app)
        let executable = app.appendingPathComponent("Contents/MacOS/ProjectionClient")
        let data = Data(TopologyWriter.lua(plan, generatedAt: TopologyWriter.timestamp()).utf8)
        try data.write(to: layout, options: .atomic)
        let client = try await ClientProcess(app: app, directory: directory, animate: true, scene: scene)
        defer { client.stop() }
        let frame = CGRect(x: measured.x, y: measured.y, width: measured.width, height: measured.height)
        let moved = try await client.observe(frame: frame)
        XCTAssertEqual(moved.frame, frame)
        try await pause(250)
        let game = try ProjectedGame(contents: data, layoutURL: layout, pid: moved.pid, windowID: moved.windowID,
            displayID: source.id, width: width, height: 1080,
            game: CGRect(x: width / 2, y: 0, width: width - width / 2, height: 1080),
            work: CGRect(x: 0, y: 0, width: width / 2, height: 1080),
            isGame: { URL(fileURLWithPath: $0).resolvingSymlinksInPath() == executable.resolvingSymlinksInPath() })
        defaults.set(true, forKey: "projection.borderless")
        defaults.set(false, forKey: "projection.pointerOverlay")
        for (role, id) in [("Mainhand", ids[2]), ("Workspace", ids[1])] {
            let screen = try XCTUnwrap(NSScreen.screens.first {
                ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == id
            })
            defaults.set(try XCTUnwrap(WorkspaceProjector.screenIdentifier(screen)), forKey: "projection.\(role).screen")
        }
        guard #available(macOS 14, *) else { throw ProjectionError("Requires ScreenCaptureKit") }
        #if DEBUG
        if let gestures {
            try await gestureDelays(gestures, game: game, source: source.id, client: client)
            return
        }
        #endif
        // Rotate the previous release candidate, tap-only change and both
        // changes across the three layouts. Retain the old synchronous
        // validation control separately at the end of each trial.
        #if DEBUG
        let order: [Path] = [.baseline, .tapWorker, .combined]
        let offset = width == 3834 ? 0 : (measured.x < 0 ? 2 : 1)
        let modes = Array(order.dropFirst(offset)) + Array(order.prefix(offset)) + [.synchronous]
        #else
        let modes: [Path] = [.combined]
        #endif
        // Use a separate stream for the forced delay. Alternate the two
        // Quartz reads only within the sustained debug benchmark.
        #if DEBUG
        let trials: [Path] = scene ? [.sceneDefault, .sceneSystem] :
            (width == 3834 ? [.validationDelays, .capture, .recovery, .sustained, .automatic] + modes :
                (measured.x < 0 ? [.armedDelays, .cagedDelay] + modes : modes))
        #else
        let trials: [Path] = width == 3834 ? [.sustained] + modes : modes
        #endif
        for mode in trials {
            defaults.set(false, forKey: "projection.pointerOverlay")
            let model = AppModel(demo: false)
            let projector = model.projector
            XCTAssertFalse(projector.systemCaptureRate)
            let systemRate = mode == .automatic || mode == .recovery || mode == .sceneSystem
            projector.setSystemCaptureRate(systemRate)
            #if DEBUG
            projector.synchronousProbe = mode == .synchronous
            projector.mainTapProbe = mode == .baseline || mode == .synchronous
            projector.previousDeliveryProbe = mode == .baseline || mode == .synchronous || mode == .tapWorker
            projector.compareWindowReads = mode.sustainedRun
            #endif
            defer { projector.stop() }
            try await startProjection(projector, game: game, source: source.id, client: client)
            projector.setSystemCaptureRate(!systemRate)
            XCTAssertEqual(projector.systemCaptureRate, systemRate, "Cannot change pacing during projection")
            XCTAssertTrue(projector.diagnosticDetail.contains(systemRate ? "captureRate=system" : "captureRate=60fps"))
            defer {
                // Capture failures even when a stopped stream has no live snapshot.
                print("PHASE-PROBE mode=\(mode.rawValue) width=\(width) \(projector.validationSummary)")
            }
            #if DEBUG
            if scene {
                if systemRate {
                    try await measureScene(model, client: client, frame: frame, name: "systemQuiet", poll: false)
                    try await measureScene(model, client: client, frame: frame, name: "systemPoll", poll: true)
                    try await measureScene(model, client: client, frame: frame, name: "control", poll: false, control: true)
                } else {
                    try await measureScene(model, client: client, frame: frame, name: "defaultPoll", poll: true)
                    try await measureScene(model, client: client, frame: frame, name: "defaultQuiet", poll: false)
                }
                projector.stop()
                try await pause(300)
                continue
            }
            if mode == .cagedDelay {
                try await cagedDelay(projector, client: client, game: game)
                continue
            }
            if mode == .validationDelays || mode == .armedDelays {
                try await validationDelays(projector, pid: game.pid, layout: layout, contents: data,
                                           armed: mode == .armedDelays)
                projector.stop()
                try await pause(300)
                continue
            }
            if mode == .capture {
                try await compareCapture(projector, client: client, frame: frame)
                projector.stop()
                try await pause(300)
                continue
            }
            if mode == .recovery {
                try await delayedLookup(projector, client: client, frame: frame)
                projector.stop()
                try await pause(300)
                continue
            }
            #endif
            try await measure(model, client: client, pid: moved.pid, width: width, mode: mode)
            if mode == .combined {
                #if DEBUG
                // The normal callback may re-enable the tap before the first poll.
                projector.setTapForProbe(enabled: false)
                XCTAssertFalse(projector.tapEnabledForProbe)
                for _ in 0..<20 {
                    try await pause(100)
                    if projector.tapEnabledForProbe { break }
                }
                XCTAssertTrue(projector.tapEnabledForProbe, projector.diagnosticDetail)
                print("TAP-PROBE normal \(projector.tapDetailForProbe) repairs=\(projector.tapRepairs)")
                // Now suppress just that callback repair to exercise the fallback.
                let repairs = projector.tapRepairs
                projector.setTapForProbe(enabled: false, deferToWatchdog: true)
                XCTAssertFalse(projector.tapEnabledForProbe)
                for _ in 0..<40 where projector.tapRepairs == repairs { try await pause(75) }
                XCTAssertGreaterThan(projector.tapRepairs, repairs, projector.diagnosticDetail)
                XCTAssertTrue(projector.tapEnabledForProbe, projector.diagnosticDetail)
                projector.resumeCallbackForProbe()
                print("TAP-PROBE watchdog \(projector.tapDetailForProbe) \(projector.watchdogSummary)")
                #endif
                try await checkPointer(projector, client: client, game: game, ids: ids)
                print("POINTER-PROBE " + projector.diagnosticDetail)
                // Superseding a digest must invalidate pending work. Then
                // exercise an actual failure with the same window still open.
                let updated = data + Data("\n".utf8)
                try updated.write(to: layout, options: .atomic)
                projector.updateLayout(contents: updated)
                try await pause(1100)
                XCTAssertTrue(projector.ready, projector.diagnosticDetail)
                try data.write(to: layout, options: .atomic)
                for _ in 0..<40 where projector.running { try await pause(100) }
                XCTAssertFalse(projector.running, "Changed file must stop projection")
                XCTAssertTrue(projector.status.contains("Reload the layout"), projector.diagnosticDetail)
                print("VALIDATION-PROBE current digest accepted, stale layout stopped projection")
                game.updateLayout(contents: data)
            }
            projector.stop()
            try await pause(250)
        }
    }

    private enum Path: String {
        case synchronous, baseline, tapWorker, combined, sustained, automatic, recovery, capture
        case sceneDefault, sceneSystem, validationDelays, armedDelays, cagedDelay
        var sustainedRun: Bool { self == .sustained || self == .automatic }
    }

    #if DEBUG
    // Keep both halves of each pacing comparison on the same SCStream.
    // The production watchdog stays active, including during quiet intervals.
    private func measureScene(_ model: AppModel, client: ClientProcess, frame: CGRect,
                              name: String, poll: Bool, control: Bool = false) async throws {
        let projector = model.projector
        let clock = ProcessInfo.processInfo
        try await pause(1200)
        let before = try await client.observe(control: control)
        projector.resetCaptureProbeTiming(trace: true)
        let start = clock.systemUptime
        let duration = control ? 17.0 : 30.0
        var polls: [[Double]] = []
        var next = start + 2
        while clock.systemUptime < start + duration {
            guard projector.running else { throw ProjectionError(projector.diagnosticDetail) }
            if poll && clock.systemUptime >= next {
                let began = clock.systemUptime
                model.pollStatus()
                // The demo model skips addon writes. Exercise its coverage
                // request explicitly against the external simulation PID.
                projector.requestCoverage { result in
                    if let result { XCTAssertEqual(result.pid, before.pid) }
                }
                polls.append([began, clock.systemUptime])
                next += 2
            }
            try await pause(10)
        }
        let sample = try XCTUnwrap(projector.timingSnapshot, projector.diagnosticDetail)
        let stop = clock.systemUptime
        let trace = try XCTUnwrap(sample.probeFrames)
        let source = try await client.observe()
        let draws = source.submissions.filter { $0 >= start && $0 <= stop }
        let events = trace.map { $0[0] }
        let large = zip(events, events.dropFirst()).filter { $0.1 - $0.0 >= 0.1 }
        let sourceHolds = zip(draws, draws.dropFirst()).filter { $0.1 - $0.0 >= 0.25 }
        let directory = try XCTUnwrap(ProcessInfo.processInfo.environment["OFFHAND_SCENE_OUTPUT"])
        let file = URL(fileURLWithPath: directory).appendingPathComponent("scene-\(name).json")
        let record: [String: Any] = [
            "name": name, "renderer": source.renderer, "systemRate": projector.systemCaptureRate,
            "control": control, "width": frame.width, "start": start, "stop": stop,
            "submissions": draws, "polls": polls, "frames": trace,
            "columns": ["dequeue", "firstCallback", "firstSourceStep", "pending", "latest", "arrivals"],
            "summary": sample.summary
        ]
        try JSONSerialization.data(withJSONObject: record).write(to: file, options: .atomic)
        print("SCENE-PROBE \(name) renderer=\(source.renderer) draws=\(draws.count) polls=\(polls.count) gaps100=\(large.count) holds250=\(sourceHolds.count) \(sample.summary)")
        XCTAssertEqual(source.frame, frame)
        XCTAssertEqual(source.windowID, before.windowID)
        XCTAssertEqual(trace.count, sample.delivered)
        XCTAssertGreaterThan(draws.count, 50)
        XCTAssertGreaterThan(trace.count, 50)
        XCTAssertTrue(projector.running && projector.ready, projector.diagnosticDetail)
        if poll { XCTAssertGreaterThanOrEqual(polls.count, 13) }
        if control {
            // Require the independent source pauses as well as real delivery gaps.
            XCTAssertGreaterThanOrEqual(sourceHolds.count, 4)
            XCTAssertGreaterThanOrEqual(large.count, 4)
        }
    }

    @available(macOS 14.0, *)
    private func compareCapture(_ projector: WorkspaceProjector, client: ClientProcess, frame: CGRect) async throws {
        // Change one setting at a time. Reverse the order for a second
        // pass so progressive host load does not always favor one setting.
        let settings = [(5, false), (3, false), (8, false), (5, true)]
        let clock = ProcessInfo.processInfo
        let capped = WorkspaceProjector.captureConfiguration(width: 3834, height: 1108)
        let automatic = WorkspaceProjector.captureConfiguration(width: 3834, height: 1108, systemRate: true)
        XCTAssertEqual(capped.minimumFrameInterval.seconds, 1.0 / 60, accuracy: 0.000001)
        XCTAssertEqual(automatic.minimumFrameInterval.seconds, 0)
        XCTAssertEqual(capped.queueDepth, 5)
        XCTAssertEqual(automatic.queueDepth, 5)
        for pass in 1...2 {
            for (depth, uncapped) in pass == 1 ? settings : Array(settings.reversed()) {
                try await projector.configureCaptureProbe(depth: depth, uncapped: uncapped)
                try await pause(1000)
                _ = try await client.observe()
                projector.resetCaptureProbeTiming()
                let start = clock.systemUptime
                while clock.systemUptime - start < 6 { try await pause(20) }
                let sample = try XCTUnwrap(projector.timingSnapshot, projector.diagnosticDetail)
                let ms = Int(((clock.systemUptime - start) * 1000).rounded())
                let source = try await client.observe()
                print("CAPTURE-PROBE pass=\(pass) depth=\(depth) cap=\(uncapped ? 0 : 60) ms=\(ms) draws=\(source.draws) drawGap=\(source.peakDrawGapMS)ms/\(source.longDrawGaps) \(sample.summary)")
                XCTAssertEqual(source.frame, frame)
                XCTAssertTrue(projector.ready && projector.cursorBridgeActive, projector.diagnosticDetail)
                XCTAssertGreaterThan(source.draws, 5)
                XCTAssertGreaterThan(sample.delivered, 5)
                XCTAssertLessThanOrEqual(sample.delivered, sample.captured)
            }
        }
    }

    func armOnPhysicalScreen(_ projector: WorkspaceProjector) async throws {
        let primary = CGDisplayBounds(CGMainDisplayID())
        _ = CGWarpMouseCursorPosition(CGPoint(x: primary.midX, y: primary.midY))
        let before = try XCTUnwrap(projector.timingSnapshot).delivered
        // A delivery counter can advance just before the runner stalls. Wait
        // for a fresh presentation before the one explicit enable command.
        for _ in 0..<200 {
            guard projector.running, projector.ready, !projector.verifyingWindow else { break }
            if let delivered = projector.timingSnapshot?.delivered, delivered > before,
               projector.deadlineForProbe == nil, projector.freshForInputProbe {
                projector.toggleInput()
                break
            }
            try await pause(20)
        }
        guard projector.inputEnabled, projector.cursorBridgeActive, !projector.cagedForProbe else {
            throw ProjectionError("Could not arm idle projection. \(projector.diagnosticDetail)")
        }
    }

    private func cagedDelay(_ projector: WorkspaceProjector, client: ClientProcess, game: ProjectedGame) async throws {
        let view = try XCTUnwrap(projector.projectionTargets().first)
        let point = CGPoint(x: view.imageRect.midX, y: view.imageRect.midY)
        _ = CGWarpMouseCursorPosition(point)
        try await pause(150)
        projector.toggleInput()
        XCTAssertTrue(projector.cagedForProbe)
        var withdrawals = 0
        projector.withdrawCoverage = { withdrawals += 1 }
        let hold = DispatchGroup()
        hold.enter()
        defer { hold.leave() }
        projector.delayNextLookup = hold
        for _ in 0..<160 where projector.running { try await pause(25) }
        XCTAssertFalse(projector.running, projector.diagnosticDetail)
        XCTAssertFalse(projector.inputEnabled || projector.verifyingWindow)
        XCTAssertEqual(projector.viewOnlyEntries, 0)
        XCTAssertEqual(withdrawals, 1)
        XCTAssertTrue(projector.status.contains("too long"))
        let cursor = try await client.observe().cursor
        let returned = CGPoint(x: cursor.x, y: Screens.primaryHeight - cursor.y)
        XCTAssertTrue(view.imageRect.contains(returned), "\(returned)")
        XCTAssertFalse(game.displayFrame.contains(returned))
        print("ARMED-PROBE caged timeout stopped projection, cursor returned, coverage withdrawn")
    }

    private static func blockPastDeadline() { Thread.sleep(forTimeInterval: 1.15) }

    private func blockedMainWithInput(_ projector: WorkspaceProjector) async throws {
        try await armOnPhysicalScreen(projector)
        let previous = projector.freshRecoveries
        let view = try XCTUnwrap(projector.projectionTargets().first)
        var submitted = false
        for _ in 0..<120 {
            if projector.startCheckForProbe() { submitted = true; break }
            try await pause(10)
        }
        guard submitted else { throw ProjectionError("No validation launched for main-queue probe") }
        // Neither the timeout nor the reply can run until the main loop resumes.
        // Exercise the production warp guard before yielding to either.
        Self.blockPastDeadline()
        _ = CGWarpMouseCursorPosition(CGPoint(x: view.imageRect.midX, y: view.imageRect.midY))
        XCTAssertNil(projector.tryWarpForProbe())
        XCTAssertFalse(projector.cagedForProbe)
        let stale = DispatchTime.now().uptimeNanoseconds
        for _ in 0..<200 where projector.running && projector.freshRecoveries == previous { try await pause(25) }
        XCTAssertEqual(projector.freshRecoveries, previous + 1, projector.diagnosticDetail)
        XCTAssertTrue(projector.running && projector.ready)
        XCTAssertFalse(projector.inputEnabled)
        projector.requestInput(true, timestamp: stale)
        XCTAssertFalse(projector.inputEnabled, "A queued command must not re-arm after verification")
        try await armOnPhysicalScreen(projector)
        projector.requestInput(false, timestamp: stale)
        XCTAssertTrue(projector.inputEnabled, "Old release cannot affect a subsequent arm")
        projector.disarm()
        print("ARMED-PROBE blocked main, expired warp refused, stale commands ignored, fresh re-arm accepted \(projector.validationSummary)")
    }

    // Reproduce the elapsed validation times of both failures while the
    // independent client continues rendering. Only the worker is held.
    private func validationDelays(_ projector: WorkspaceProjector, pid: pid_t,
                                  layout: URL, contents: Data, armed: Bool) async throws {
        if armed { try await blockedMainWithInput(projector) }
        let holds: [(CaptureCheck.Phase, Int)] = [(.windowInfo, 3177), (.layoutRead, 2660)]
        var withdrawals = 0
        projector.withdrawCoverage = { withdrawals += 1 }
        for (phase, milliseconds) in holds {
            if armed { try await armOnPhysicalScreen(projector) }
            let prior = projector.freshRecoveries
            let previousWithdrawals = withdrawals
            let gate = DispatchGroup()
            gate.enter()
            projector.delayNextPhase = phase
            projector.delayNextLookup = gate
            var denied = 0
            projector.requestCoverage { result in
                XCTAssertNil(result)
                denied += 1
            }
            for _ in 0..<160 where projector.running && projector.delayNextLookup != nil { try await pause(25) }
            guard projector.running, projector.delayNextLookup == nil else {
                gate.leave()
                throw ProjectionError(projector.diagnosticDetail)
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(milliseconds)) { gate.leave() }
            for _ in 0..<160 where projector.running && !projector.verifyingWindow { try await pause(25) }
            guard projector.verifyingWindow else { throw ProjectionError(projector.diagnosticDetail) }
            XCTAssertEqual(denied, 1)
            XCTAssertEqual(withdrawals, previousWithdrawals + 1)
            XCTAssertFalse(projector.inputEnabled)
            XCTAssertNil(projector.validatedCoverage(pid: pid))
            projector.toggleInput()
            XCTAssertFalse(projector.inputEnabled)
            let before = try XCTUnwrap(projector.timingSnapshot).delivered
            for _ in 0..<220 where projector.verifyingWindow { try await pause(25) }
            guard projector.ready, projector.running else { throw ProjectionError(projector.diagnosticDetail) }
            XCTAssertEqual(projector.freshRecoveries, prior + 1)
            XCTAssertFalse(projector.inputEnabled)
            XCTAssertEqual(denied, 1)
            XCTAssertGreaterThan(try XCTUnwrap(projector.timingSnapshot).delivered, before)
            let report = projector.validationSummary
            XCTAssertTrue(report.contains("expiredDuring=\(phase.rawValue)"), report)
            var measured = false
            projector.requestCoverage { measured = $0?.pid == pid }
            for _ in 0..<100 where !measured { try await pause(25) }
            XCTAssertTrue(measured)
            print("DELAY-PROBE armed=\(armed) \(phase.rawValue) hold=\(milliseconds)ms fresh=true input=false coverageRestored=\(measured) \(report)")
        }

        // Delay the open, then replace the real file. A stale digest still
        // ends the stream even though the time limit allows a second read.
        if armed { try await armOnPhysicalScreen(projector) }
        let changed = DispatchGroup()
        changed.enter()
        projector.delayNextPhase = .layout
        projector.delayNextLookup = changed
        for _ in 0..<160 where projector.running && !projector.verifyingWindow { try await pause(25) }
        guard projector.verifyingWindow else {
            changed.leave()
            throw ProjectionError(projector.diagnosticDetail)
        }
        do { try (contents + Data("\n".utf8)).write(to: layout, options: .atomic) }
        catch { changed.leave(); throw error }
        changed.leave()
        for _ in 0..<120 where projector.running { try await pause(25) }
        XCTAssertFalse(projector.running || projector.inputEnabled)
        XCTAssertTrue(projector.status.contains("Reload the layout"), projector.diagnosticDetail)
        try contents.write(to: layout, options: .atomic)
        print("DELAY-PROBE armed=\(armed) changed layout stopped projection: \(projector.status)")
    }

    private func delayedLookup(_ projector: WorkspaceProjector, client: ClientProcess, frame: CGRect) async throws {
        let pid = client.process.processIdentifier
        var withdrawals = 0
        projector.withdrawCoverage = { withdrawals += 1 }
        let primary = CGDisplayBounds(CGMainDisplayID())
        _ = CGWarpMouseCursorPosition(CGPoint(x: primary.midX, y: primary.midY))
        try await pause(150)
        projector.toggleInput()
        guard projector.inputEnabled else { throw ProjectionError(projector.diagnosticDetail) }
        let gate = DispatchGroup()
        gate.enter()
        projector.delayNextLookup = gate
        for _ in 0..<160 where projector.running && !projector.verifyingWindow { try await pause(25) }
        guard projector.verifyingWindow else {
            gate.leave()
            throw ProjectionError("Delayed check did not suspend input. \(projector.diagnosticDetail)")
        }
        let before = try XCTUnwrap(projector.timingSnapshot).delivered
        XCTAssertFalse(projector.inputEnabled)
        XCTAssertEqual(withdrawals, 1)
        XCTAssertNil(projector.validatedCoverage(pid: pid))
        projector.toggleInput()
        XCTAssertFalse(projector.inputEnabled)
        var refused = false
        projector.requestCoverage { refused = $0 == nil }
        XCTAssertTrue(refused)
        try await pause(150)
        gate.leave()
        for _ in 0..<100 where projector.verifyingWindow { try await pause(25) }
        guard projector.ready, projector.running else { throw ProjectionError(projector.diagnosticDetail) }
        XCTAssertEqual(projector.freshRecoveries, 1)
        XCTAssertFalse(projector.inputEnabled)
        var confirmed = false
        projector.requestCoverage { confirmed = $0?.pid == pid }
        for _ in 0..<100 where !confirmed { try await pause(25) }
        XCTAssertTrue(confirmed)
        XCTAssertGreaterThan(try XCTUnwrap(projector.timingSnapshot).delivered, before)
        print("RECOVERY-PROBE input disarmed, coverage withdrawn, same stream recovered after fresh read \(projector.validationSummary)")

        let blocked = DispatchGroup()
        blocked.enter()
        projector.delayNextLookup = blocked
        for _ in 0..<160 where projector.running && !projector.verifyingWindow { try await pause(25) }
        XCTAssertTrue(projector.verifyingWindow, projector.diagnosticDetail)
        let moved = try await client.observe(frame: frame.offsetBy(dx: 2, dy: 0))
        XCTAssertNotEqual(moved.frame, frame)
        blocked.leave()
        for _ in 0..<120 where projector.running { try await pause(25) }
        XCTAssertFalse(projector.running, projector.diagnosticDetail)
        XCTAssertFalse(projector.inputEnabled)
        XCTAssertEqual(projector.freshRecoveries, 1)
        XCTAssertTrue(projector.status.contains("window changed"), projector.diagnosticDetail)
        let restored = try await client.observe(frame: frame)
        XCTAssertEqual(restored.frame, frame)
        print("RECOVERY-PROBE moved window rejected \(projector.status)")
    }
    #endif

    private func measure(_ model: AppModel, client: ClientProcess, pid: pid_t, width: Int, mode: Path) async throws {
        _ = try await client.observe()
        let projector = model.projector
        var replies = 0
        let worker = PassiveWindowPoll()
        let clock = ProcessInfo.processInfo
        let start = clock.systemUptime
        // Use the external client's PID explicitly. It is deliberately not
        // registered as a game or permitted to touch an installed addon.
        // The Intel host draws the 4K scene at a much lower cadence.
        // Extend every comparison equally, preserving the frame requirement.
        #if arch(x86_64)
        let pollCount = mode.sustainedRun ? 15 : 7
        #else
        let pollCount = mode.sustainedRun ? 15 : 5
        #endif
        for index in 1...pollCount {
            let deadline = start + Double(index) * 2
            while clock.systemUptime < deadline { try await pause(20) }
            let began = clock.systemUptime
            guard projector.running else { throw ProjectionError("\(mode.rawValue) before poll \(index) \(projector.diagnosticDetail)") }
            model.pollStatus()
            guard projector.running else { throw ProjectionError("\(mode.rawValue) poll \(index) \(projector.diagnosticDetail)") }
            if mode == .synchronous {
                let coverage = try XCTUnwrap(projector.validatedCoverage(pid: pid), projector.diagnosticDetail)
                XCTAssertEqual(coverage.frame.width, Double(width))
                replies += 1
            } else {
                projector.requestCoverage { coverage in
                    if coverage == nil && projector.verifyingWindow {
                        XCTAssertFalse(projector.inputEnabled)
                        print("COVERAGE-PROBE withheld during view-only verification")
                        replies += 1
                        return
                    }
                    XCTAssertEqual(coverage?.pid, pid)
                    XCTAssertEqual(coverage?.frame.width, Double(width))
                    XCTAssertEqual(coverage?.title, 28)
                    replies += 1
                }
            }
            let elapsed = (clock.systemUptime - began) * 1000
            let sample = try XCTUnwrap(projector.timingSnapshot, "\(mode.rawValue) poll \(index) \(projector.diagnosticDetail)")
            print("CADENCE-PROBE poll=\(index) elapsedMs=\(elapsed) delivered=\(sample.delivered) replaced=\(sample.replaced) longPending=\(sample.longPendingCount)")
            if mode.sustainedRun && index.isMultiple(of: 3) {
                print("LOAD-PROBE mode=\(mode.rawValue) elapsed=\(clock.systemUptime - start) \(sample.summary) \(projector.validationSummary)")
            }
            if index == 2 && !mode.sustainedRun {
                worker.start(read: { Thread.sleep(forTimeInterval: 1.04); return nil }) { _ in }
            }
        }
        let baseline = try XCTUnwrap(projector.timingSnapshot)
        XCTAssertFalse(worker.busy)
        if !mode.sustainedRun { XCTAssertGreaterThanOrEqual(worker.peak, 1) }
        XCTAssertGreaterThan(baseline.delivered, 50, "Moving client must supply a sustained stream")
        let watchdog = projector.watchdogSummary
        let source = try await client.observe()
        XCTAssertGreaterThan(source.draws, 50)
        XCTAssertGreaterThan(projector.tapChecks, 0)
        print("PAIRED-PROBE mode=\(mode.rawValue) width=\(width) draws=\(source.draws) drawGap=\(source.peakDrawGapMS)ms/\(source.longDrawGaps) \(baseline.summary) \(watchdog)")
        print("MEASURED-PHASE mode=\(mode.rawValue) width=\(width) \(projector.validationSummary)")
        for _ in 0..<80 where replies < pollCount && projector.running { try await pause(25) }
        XCTAssertEqual(replies, pollCount, projector.diagnosticDetail)
        // A withheld final poll counts as a reply, not successful recovery.
        for _ in 0..<210 where projector.verifyingWindow { try await pause(25) }
        XCTAssertTrue(projector.running && projector.ready && !projector.verifyingWindow, projector.diagnosticDetail)
        if mode != .combined { return }
        // Positive control, separate from baseline. A blocked UI queue should
        // age the pending delivery while the capture worker replaces frames.
        var exercised = false
        for _ in 0..<3 {
            let before = try XCTUnwrap(projector.timingSnapshot)
            Self.simulateStall()
            let during = try XCTUnwrap(projector.timingSnapshot)
            try await pause(500)
            let blocked = try XCTUnwrap(projector.timingSnapshot)
            let arrivals = during.captured - before.captured
            print("CADENCE-PROBE 300ms arrived=\(arrivals) after control \(blocked.summary)")
            // With fewer than two arrivals there is nothing to replace.
            guard arrivals >= 2 else { continue }
            exercised = true
            XCTAssertGreaterThan(blocked.longPendingCount, before.longPendingCount)
            XCTAssertGreaterThan(during.replaced, before.replaced)
            break
        }
        XCTAssertTrue(exercised, "No stall received enough frames to exercise replacement")
        XCTAssertTrue(projector.ready, projector.diagnosticDetail)
    }

    private static func simulateStall() { Thread.sleep(forTimeInterval: 0.3) }

    // Inspect the actual projected panel with screenshot cursor compositing off.
    // The center of this fixture is flat blue, and animation is confined to corners.
    @available(macOS 14, *)
    private func workspacePixels() async throws -> [UInt8] {
        let panel = try XCTUnwrap(NSApp.windows.first { $0.title.hasSuffix(" Workspace") && $0.isVisible })
        let inventory = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        let target = try XCTUnwrap(inventory.windows.first { $0.windowID == CGWindowID(panel.windowNumber) })
        let config = WorkspaceProjector.captureConfiguration(width: 1920, height: 1080)
        config.showsCursor = false
        let image = try await SCScreenshotManager.captureImage(
            contentFilter: SCContentFilter(desktopIndependentWindow: target), configuration: config)
        let center = try XCTUnwrap(image.cropping(to: CGRect(x: 920, y: 500, width: 80, height: 80)))
        var bytes = [UInt8](repeating: 0, count: 80 * 80 * 4)
        try bytes.withUnsafeMutableBytes { raster in
            let context = try XCTUnwrap(CGContext(data: raster.baseAddress, width: 80, height: 80,
                bitsPerComponent: 8, bytesPerRow: 320, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(center, in: CGRect(x: 0, y: 0, width: 80, height: 80))
        }
        XCTAssertGreaterThan(bytes[2], 150, "No blue Workspace image in the projected panel")
        return bytes
    }

    private func changedPixels(_ baseline: [UInt8], _ sample: [UInt8]) -> Int {
        stride(from: 0, to: baseline.count, by: 4).filter { offset in
            (0..<3).contains { abs(Int(baseline[offset + $0]) - Int(sample[offset + $0])) > 48 }
        }.count
    }

    @available(macOS 14, *)
    private func checkPointer(_ projector: WorkspaceProjector, client: ClientProcess,
                              game: ProjectedGame, ids: [UInt32]) async throws {
        let targets = projector.projectionTargets()
        let left = try XCTUnwrap(targets.first { $0.role == "Workspace" })
        let right = try XCTUnwrap(targets.first { $0.role == "Mainhand" })
        for (target, id) in [(left, ids[1]), (right, ids[2])] {
            let bounds = CGDisplayBounds(id)
            XCTAssertEqual(target.imageRect.midX, bounds.midX, accuracy: 1)
            XCTAssertEqual(target.imageRect.midY, bounds.midY, accuracy: 1)
        }
        let source = CGEventSource(stateID: .hidSystemState)
        source?.localEventsSuppressionInterval = 0
        func move(_ x: CGFloat, _ y: CGFloat, until arrived: (CGPoint) -> Bool) async throws -> CGPoint {
            let event = try XCTUnwrap(CGEvent(mouseEventSource: source, mouseType: .mouseMoved,
                                              mouseCursorPosition: CGPoint(x: x, y: y), mouseButton: .left))
            event.setIntegerValueField(.mouseEventDeltaX, value: 1)
            event.post(tap: .cghidEventTap)
            try await pause(130)
            // A slow WindowServer can return the pre-event position. Never
            // repost the event. Verify the result in the other process.
            let deadline = ProcessInfo.processInfo.systemUptime + 1.5
            while true {
                let seen = try await client.observe().cursor
                let point = CGPoint(x: seen.x, y: Screens.primaryHeight - seen.y)
                if arrived(point) || ProcessInfo.processInfo.systemUptime >= deadline { return point }
                try await pause(40)
            }
        }
        func overlays() -> [String] {
            NSApp.windows.filter { panel in
                panel.isVisible && panel.title.hasPrefix("Offhand") &&
                panel.contentView?.layer?.sublayers?.contains(where: { $0 is CAShapeLayer && !$0.isHidden }) == true
            }.compactMap { $0.title.components(separatedBy: " ").last }
        }
        let upper = CGDisplayBounds(ids[0])
        _ = CGWarpMouseCursorPosition(CGPoint(x: upper.midX, y: upper.midY))
        // Require a new delivered frame after the blocking tap query and warp.
        let delivered = try XCTUnwrap(projector.timingSnapshot).delivered
        for _ in 0..<100 where projector.timingSnapshot?.delivered == delivered { try await pause(20) }
        XCTAssertGreaterThan(try XCTUnwrap(projector.timingSnapshot).delivered, delivered)
        projector.toggleInput()
        guard projector.inputEnabled else { throw ProjectionError(projector.diagnosticDetail) }
        let empty = try await workspacePixels()
        let entry = try await move(left.imageRect.midX, left.imageRect.midY) { left.sourceRect.contains($0) }
        XCTAssertTrue(left.sourceRect.contains(entry), "\(entry)")
        XCTAssertTrue(overlays().isEmpty)
        let native = try await workspacePixels()
        projector.togglePointerOverlay()
        try await pause(100)
        XCTAssertEqual(overlays(), ["Workspace"])
        let overlay = try await workspacePixels()
        let difference = changedPixels(native, overlay)
        print("POINTER-PROBE center pixels changed native=\(changedPixels(empty, native)) overlay=\(changedPixels(empty, overlay)) addedByToggle=\(difference) atRest=\(overlays())")
        XCTAssertGreaterThan(changedPixels(empty, overlay), 8, "Pointer overlay must be visible in the rendered panel")
        for target in [left, right, left] {
            let x = target.role == "Mainhand" ? target.sourceRect.minX + 3 : target.sourceRect.maxX - 3
            let observed = try await move(x, target.sourceRect.midY) {
                abs($0.x - x) <= 1 && overlays() == [target.role]
            }
            XCTAssertEqual(observed.x, x, accuracy: 1)
            XCTAssertEqual(overlays(), [target.role])
            print("POINTER-PROBE seam \(observed) overlay=\(overlays())")
        }
        let content = game.contentQuartzFrame
        let bottom = try await move(content.midX, content.maxY - 1) { abs($0.y - (content.maxY - 1)) <= 1 }
        XCTAssertEqual(bottom.y, content.maxY - 1, accuracy: 1)
        let beyond = try await move(right.imageRect.midX, right.imageRect.minY + 8) {
            content.contains($0) && abs($0.y - bottom.y) <= 1
        }
        XCTAssertTrue(content.contains(beyond))
        XCTAssertEqual(beyond.y, bottom.y, accuracy: 1)
        let released = try await move(content.midX, content.minY - 5) {
            !game.displayFrame.contains($0) && overlays().isEmpty
        }
        XCTAssertFalse(game.displayFrame.contains(released))
        XCTAssertFalse(targets.contains { $0.imageRect.contains(released) })
        XCTAssertTrue(overlays().isEmpty)
        print("POINTER-PROBE bottom \(bottom) held \(beyond) top release \(released)")
        try await pause(550)
        let reentered = try await move(right.imageRect.midX, right.imageRect.midY) {
            right.sourceRect.contains($0) && overlays() == ["Mainhand"]
        }
        XCTAssertTrue(right.sourceRect.contains(reentered))
        XCTAssertEqual(overlays(), ["Mainhand"])
        projector.disarm()
        try await pause(100)
        let cursor = try await client.observe().cursor
        let returned = CGPoint(x: cursor.x, y: Screens.primaryHeight - cursor.y)
        XCTAssertTrue(right.imageRect.contains(returned))
        XCTAssertTrue(overlays().isEmpty)
        let drift = try await move(content.midX, content.maxY - 4) { !game.displayFrame.contains($0) }
        XCTAssertFalse(game.displayFrame.contains(drift))
        print("POINTER-PROBE reentry \(reentered) disarm \(returned) disarmed drift \(drift)")
    }
}
