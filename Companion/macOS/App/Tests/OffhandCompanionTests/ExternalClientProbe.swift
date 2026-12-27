import AppKit
import OffhandCore
import ScreenCaptureKit
import WorkspaceProjection
import XCTest
@testable import OffhandCompanion

@MainActor
final class ClientProcess {
    let process: NSRunningApplication
    private let commands: URL
    private let reply: URL
    private var sequence = 0

    init(app: URL, directory: URL, animate: Bool = false, scene: Bool = false) async throws {
        commands = directory.appendingPathComponent("command.json")
        reply = directory.appendingPathComponent("observation.json")
        // LaunchServices supplies the bundle and launch date used by GameWindow.
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        if scene { config.arguments = ["--scene"] }
        else if animate { config.arguments = ["--animate"] }
        process = try await NSWorkspace.shared.openApplication(at: app, configuration: config)
        print("CLIENT-PROBE launched \(process.processIdentifier) bundle=\(String(describing: process.bundleURL)) date=\(String(describing: process.launchDate))")
    }

    func stop() {
        if !process.isTerminated { process.terminate() }
    }

    func observe(frame: CGRect? = nil, replay: [ProbeInput] = [], control: Bool = false) async throws -> ProbeReply {
        sequence += 1
        let request = ProbeCommand(sequence: sequence, frame: frame, control: control, replay: replay)
        try JSONEncoder().encode(request).write(to: commands, options: .atomic)
        let limit = ProcessInfo.processInfo.systemUptime + 5
        while !process.isTerminated && ProcessInfo.processInfo.systemUptime < limit {
            NativeRegistrationTests.pumpEvents()
            if let bytes = try? Data(contentsOf: reply),
               let observation = try? JSONDecoder().decode(ProbeReply.self, from: bytes),
               observation.sequence == sequence, observation.pid == process.processIdentifier {
                return observation
            }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        throw ProjectionError("Separate AppKit client did not acknowledge command \(sequence)")
    }
}

extension NativeGameFixture {
    @available(macOS 15, *)
    func verifyExternalClient(bundle: URL, plan: SpanPlan, projector: WorkspaceProjector, events: [CGEvent]) async throws {
        let files = FileManager.default
        let directory = files.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: directory) }
        let app = directory.appendingPathComponent(bundle.lastPathComponent)
        try files.copyItem(at: bundle, to: app)
        let executable = app.appendingPathComponent("Contents/MacOS/ProjectionClient")
        let layout = directory.appendingPathComponent("Interface/AddOns/Offhand/Core/CompanionTopology.lua")
        try files.createDirectory(at: layout.deletingLastPathComponent(), withIntermediateDirectories: true)
        let bytes = Data(TopologyWriter.lua(plan, generatedAt: TopologyWriter.timestamp()).utf8)
        try bytes.write(to: layout, options: .atomic)
        let client = try await ClientProcess(app: app, directory: directory)
        defer { client.stop() }
        let original = try await client.observe()
        XCTAssertNotEqual(original.pid, ProcessInfo.processInfo.processIdentifier)
        let frame = CGRect(x: plan.frame.x, y: plan.frame.y, width: plan.frame.width, height: plan.frame.height)
        let moved = try await client.observe(frame: frame)
        XCTAssertEqual(moved.frame, frame)
        XCTAssertEqual(moved.windowID, original.windowID)
        let ax = AXIsProcessTrusted()
        let post = CGPreflightPostEventAccess()
        let capture = CGPreflightScreenCaptureAccess()
        print("CLIENT-PROBE pid=\(original.pid) window=\(moved.windowID) width=\(plan.physicalWidth) AX=\(ax) post=\(post) capture=\(capture)")
        let expected = plan.frame.topLeft(primaryHeight: Screens.primaryHeight)
        for _ in 0..<40 {
            if WindowIdentity.visibleID(ownerPID: moved.pid, frame: expected) == moved.windowID { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(WindowIdentity.visibleID(ownerPID: moved.pid, frame: expected), moved.windowID)
        func rect(_ r: PixelRect) -> CGRect { CGRect(x: r.x, y: r.y, width: r.width, height: r.height) }
        let game = try ProjectedGame(contents: bytes, layoutURL: layout, pid: moved.pid, windowID: moved.windowID,
            displayID: plan.mainhand.id, width: plan.physicalWidth, height: plan.physicalHeight,
            game: rect(plan.game), work: rect(plan.workspaceRect),
            isGame: { URL(fileURLWithPath: $0).resolvingSymlinksInPath() == executable.resolvingSymlinksInPath() })
        try game.validateCapture()
        #if DEBUG
        let direct = try game.captureCheck()
        _ = try await Task.detached { try direct.read(byID: true) }.value
        #endif
        if capture {
            let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            let clientWindow = try XCTUnwrap(content.windows.first {
                $0.windowID == moved.windowID && $0.owningApplication?.processID == moved.pid
            })
            let config = WorkspaceProjector.captureConfiguration(width: game.bitmapWidth, height: game.bitmapHeight)
            let image = try await SCScreenshotManager.captureImage(
                contentFilter: SCContentFilter(desktopIndependentWindow: clientWindow), configuration: config)
            XCTAssertEqual(image.width, game.bitmapWidth)
            XCTAssertEqual(image.height, game.bitmapHeight)
            print("CLIENT-PROBE captured external window \(image.width)x\(image.height)")
        }

        let targets = projector.projectionTargets()
        XCTAssertEqual(targets.count, 2)
        try await checkCursor(client: client, game: game, targets: targets)
        XCTAssertEqual(events.count, 26)
        let inputs = events.map { event in
            ProbeInput(type: event.type.rawValue, point: event.location,
                vertical: event.type == .scrollWheel ? Int32(event.getIntegerValueField(.scrollWheelEventDeltaAxis1)) : 0,
                horizontal: event.type == .scrollWheel ? Int32(event.getIntegerValueField(.scrollWheelEventDeltaAxis2)) : 0)
        }
        let relayed = try await client.observe(replay: inputs)
        XCTAssertEqual(relayed.replayEvents.count, inputs.count)
        XCTAssertTrue(relayed.systemEvents.isEmpty)
        for (actual, sent) in zip(relayed.replayEvents, inputs) {
            XCTAssertEqual(actual.type, sent.type)
            XCTAssertEqual(actual.point.x, sent.point.x - game.frame.minX, accuracy: 0.01)
            XCTAssertEqual(actual.point.y, game.frame.maxY - sent.point.y, accuracy: 0.01)
            XCTAssertEqual(actual.vertical, sent.vertical)
            XCTAssertEqual(actual.horizontal, sent.horizontal)
        }
        print("CLIENT-PROBE cooperative AppKit replay=\(relayed.replayEvents.count) width=\(plan.physicalWidth)")
        if post {
            try await checkSystemInput(client: client, game: game)
            try await checkHover(client: client, game: game, targets: targets)
        } else {
            XCTFail("Cannot verify system delivery without post-event access on the disposable Mac runner")
        }
        let restored = try await client.observe(frame: original.frame)
        XCTAssertEqual(restored.frame, original.frame)
        // AppKit confirms its local frame before WindowServer necessarily
        // publishes the move. Require the same acknowledgement as on span.
        let back = ScreenRect(x: original.frame.minX, y: original.frame.minY,
                              width: original.frame.width, height: original.frame.height)
            .topLeft(primaryHeight: Screens.primaryHeight)
        for _ in 0..<40 {
            if WindowIdentity.visibleID(ownerPID: moved.pid, frame: back) == moved.windowID { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(WindowIdentity.visibleID(ownerPID: moved.pid, frame: back), moved.windowID)
        XCTAssertThrowsError(try game.validateCapture(), "A restored client must invalidate the old projection")
        let stale = try game.captureCheck()
        let rejected = await Task.detached { (try? stale.read()) == nil }.value
        XCTAssertTrue(rejected, "Worker must also reject the restored window")
        #if DEBUG
        let alternateRejected = await Task.detached { (try? stale.read(byID: true)) == nil }.value
        XCTAssertTrue(alternateRejected, "Direct ID query must reject the restored window")
        #endif
    }

    private func checkCursor(client: ClientProcess, game: ProjectedGame,
                             targets: [CursorBridge.ProjectionTarget]) async throws {
        let saved = try XCTUnwrap(CGEvent(source: nil)?.location)
        defer { _ = CGWarpMouseCursorPosition(saved) }
        let bridge = CursorBridge(onToggleInput: { _, _ in }, onExitToPhysical: { _ in },
                                  onEnterVirtual: { _, _ in }, onMirroredPointer: { _, _ in })
        let primaryHeight = Screens.primaryHeight
        func position() async throws -> CGPoint {
            let location = try await client.observe().cursor
            return CGPoint(x: location.x, y: primaryHeight - location.y)
        }
        for target in targets {
            // Both panels share the runner's one physical screen. Exercise each independently.
            let entry = CGPoint(x: target.imageRect.midX.rounded(), y: target.imageRect.midY.rounded())
            bridge.updateGeometry(virtualScreen: game.displayFrame, wowContent: game.contentQuartzFrame,
                defaultExit: saved, topExitPoint: nil, projections: [target], inputEnabled: true, showMirroredPointer: false)
            let status = CGWarpMouseCursorPosition(entry)
            let start = try await position()
            XCTAssertEqual(status, .success)
            XCTAssertEqual(start.x, entry.x, accuracy: 1)
            XCTAssertEqual(start.y, entry.y, accuracy: 1)
            let expected = try XCTUnwrap(target.mapping(at: start)).source
            XCTAssertEqual(bridge.warpImmediatelyIfInsideProjection(), target.role)
            let inside = try await position()
            XCTAssertEqual(inside.x, expected.x, accuracy: 1)
            XCTAssertEqual(inside.y, expected.y, accuracy: 1)
            XCTAssertTrue(target.sourceRect.contains(inside))
            bridge.setInputEnabled(false)
            let returned = try await position()
            XCTAssertEqual(returned.x, start.x, accuracy: 1)
            XCTAssertEqual(returned.y, start.y, accuracy: 1)
            print("CLIENT-PROBE \(target.role) cursor observed \(start) -> \(inside) -> \(returned)")
        }
    }

    // Keep session-tap detection distinct from the final pointer location.
    // A posted move carries its own absolute position through WindowServer.
    private func checkHover(client: ClientProcess, game: ProjectedGame,
                            targets: [CursorBridge.ProjectionTarget]) async throws {
        let saved = try XCTUnwrap(CGEvent(source: nil)?.location)
        let bridge = CursorBridge(onToggleInput: { _, _ in }, onExitToPhysical: { _ in },
                                  onEnterVirtual: { _, _ in }, onMirroredPointer: { _, _ in })
        defer {
            bridge.stop()
            _ = CGWarpMouseCursorPosition(saved)
        }
        guard bridge.start() else { throw ProjectionError("Runner could not install the cursor bridge") }
        let source = CGEventSource(stateID: .hidSystemState)
        source?.localEventsSuppressionInterval = 0
        func move(to point: CGPoint) async throws -> CGPoint {
            let move = try XCTUnwrap(CGEvent(mouseEventSource: source, mouseType: .mouseMoved,
                                             mouseCursorPosition: point, mouseButton: .left))
            move.setIntegerValueField(.mouseEventDeltaX, value: 1)
            move.post(tap: .cghidEventTap)
            try await Task.sleep(nanoseconds: 100_000_000)
            NativeRegistrationTests.pumpEvents()
            let seen = try await client.observe().cursor
            return CGPoint(x: seen.x, y: Screens.primaryHeight - seen.y)
        }
        for target in targets {
            let entry = CGPoint(x: (target.imageRect.midX + 32).rounded(), y: (target.imageRect.midY - 24).rounded())
            let expected = try XCTUnwrap(target.mapping(at: entry)).source
            let before = try await client.observe()
            bridge.updateGeometry(virtualScreen: game.displayFrame, wowContent: game.contentQuartzFrame,
                defaultExit: saved, topExitPoint: nil, projections: [target], inputEnabled: true, showMirroredPointer: false)
            // A single move must transfer the cursor. A queued physical move
            // must not undo it. Never enable input again to rescue a miss.
            let first = try await move(to: entry)
            let landed = try await move(to: CGPoint(x: entry.x + 1, y: entry.y))
            for sample in [first, landed] {
                guard bridge.isCaged, target.sourceRect.contains(sample),
                      abs(sample.x - expected.x) <= 1, abs(sample.y - expected.y) <= 1 else {
                    throw ProjectionError("\(target.role) hover expected \(expected), first \(first), follow-up \(landed), caged=\(bridge.isCaged)")
                }
            }
            // Click at the independently observed cursor, without forwarding a
            // target coordinate or an input command to the other application.
            try game.authorizeInput()
            let click = try [CGEventType.leftMouseDown, .leftMouseUp].map { type in
                try XCTUnwrap(CGEvent(mouseEventSource: nil, mouseType: type,
                                      mouseCursorPosition: landed, mouseButton: .left))
            }
            for event in click { event.post(tap: .cghidEventTap) }
            var after = try await client.observe()
            let count = before.systemEvents.count
            for _ in 0..<40 where after.systemEvents.count < count + 2 {
                after = try await client.observe()
            }
            let received = after.systemEvents.dropFirst(count)
            XCTAssertEqual(received.map(\.type), click.map { $0.type.rawValue })
            for event in received {
                XCTAssertEqual(event.point.x, landed.x - game.frame.minX, accuracy: 1)
                XCTAssertEqual(event.point.y, game.frame.maxY - landed.y, accuracy: 1)
            }
            let next = CGPoint(x: landed.x + 17, y: landed.y + 9)
            let moved = try await move(to: next)
            XCTAssertEqual(moved.x, next.x, accuracy: 1)
            XCTAssertEqual(moved.y, next.y, accuracy: 1)
            bridge.setInputEnabled(false)
            let back = try await client.observe().cursor
            XCTAssertEqual(back.x, entry.x, accuracy: 1)
            XCTAssertEqual(Screens.primaryHeight - back.y, entry.y, accuracy: 1)
            print("CLIENT-PROBE \(target.role) automaticHover=true \(entry) -> \(first), held=\(landed), click events=\(received.count), moved=\(moved), returned")
        }

        // Exercise the other redirects with the same event tap, including
        // release through the title bar and drift back while disarmed.
        let target = try XCTUnwrap(targets.first)
        let exit = CGPoint(x: target.imageRect.midX.rounded(), y: target.imageRect.midY.rounded())
        let content = game.contentQuartzFrame
        bridge.updateGeometry(virtualScreen: game.displayFrame, wowContent: content,
            defaultExit: exit, topExitPoint: nil, projections: [target], inputEnabled: true, showMirroredPointer: false)
        let inside = try await move(to: exit)
        XCTAssertTrue(target.sourceRect.contains(inside))
        let edge = try await move(to: CGPoint(x: content.maxX - 1, y: inside.y))
        XCTAssertEqual(edge.x, content.maxX - 2, accuracy: 0.5)
        let released = try await move(to: CGPoint(x: inside.x, y: content.minY - 10))
        XCTAssertFalse(bridge.isCaged)
        XCTAssertEqual(released.x, exit.x, accuracy: 1)
        XCTAssertEqual(released.y, exit.y, accuracy: 1)
        bridge.setInputEnabled(false)
        let drift = try await move(to: CGPoint(x: inside.x, y: exit.y))
        XCTAssertEqual(drift.x, exit.x, accuracy: 1)
        XCTAssertEqual(drift.y, exit.y, accuracy: 1)
        print("CLIENT-PROBE cursor edge=\(edge) released=\(released) drift=\(drift)")
    }

    private func checkSystemInput(client: ClientProcess, game: ProjectedGame) async throws {
        try game.authorizeInput()
        let saved = try XCTUnwrap(CGEvent(source: nil)?.location)
        defer {
            game.release()
            _ = CGWarpMouseCursorPosition(saved)
        }
        func pause() async throws { try await Task.sleep(nanoseconds: 80_000_000) }
        for surface in [game.mainhand, game.workspace] {
            let x = Int(surface.pixels.midX)
            let y = Int(surface.pixels.midY)
            try game.send(.down, x: x, y: y)
            try await pause()
            try game.send(.drag, x: x + 30, y: y + 25)
            try await pause()
            try game.send(.up, x: x + 30, y: y + 25)
            try await pause()
            try game.send(.down, button: .right, x: x, y: y)
            try await pause()
            try game.send(.up, button: .right, x: x, y: y)
            try await pause()
            try game.scroll(x: x, y: y, deltaY: 2, deltaX: -1)
            try await pause()
        }
        let kinds: [CGEventType] = [.leftMouseDown, .leftMouseDragged, .leftMouseUp,
                                    .rightMouseDown, .rightMouseUp, .scrollWheel]
        var receipt = try await client.observe()
        for _ in 0..<30 where receipt.systemEvents.count < 12 {
            receipt = try await client.observe()
        }
        print("CLIENT-PROBE system-delivered events \(receipt.systemEvents)")
        XCTAssertEqual(receipt.systemEvents.map(\.type), (kinds + kinds).map(\.rawValue))
        for (index, event) in receipt.systemEvents.enumerated() {
            let surface = index < 6 ? game.mainhand : game.workspace
            let dragged = index % 6 == 1 || index % 6 == 2
            XCTAssertEqual(event.point.x, surface.pixels.midX + (dragged ? 30 : 0), accuracy: 1)
            XCTAssertEqual(event.point.y, surface.pixels.midY + (dragged ? 25 : 0), accuracy: 1)
            if index % 6 == 5 {
                XCTAssertEqual(event.vertical, 2)
                XCTAssertEqual(event.horizontal, -1)
            }
        }
    }
}
