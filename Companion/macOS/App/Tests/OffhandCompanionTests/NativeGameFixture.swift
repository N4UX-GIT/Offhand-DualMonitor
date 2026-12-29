import AppKit
import OffhandCore
import ScreenCaptureKit
@testable import WorkspaceProjection
import XCTest
@testable import OffhandCompanion

/// Our own window substitutes for WoW. AppKit drives its bounds without requiring
/// Accessibility permission. WindowServer must independently confirm every move.
@MainActor
final class NativeGameFixture {
    let window: NSWindow

    init(home: CGRect = CGRect(x: 60, y: 60, width: 640, height: 360)) {
        window = NSWindow(contentRect: home,
                          styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.hasShadow = false
        window.contentView = GamePattern(frame: window.contentRect(forFrameRect: window.frame))
        window.orderFrontRegardless()
    }

    func spanAndProject(source: CGDirectDisplayID, shortfall: Int,
                        checkOccupied: () async throws -> Void) async throws {
        let displays = Screens.read()
        let primary = try XCTUnwrap(displays.first(where: { $0.isPrimary }))
        let display = try XCTUnwrap(displays.first(where: { $0.id == source }))
        let desired = try Planner.plan(displays: displays, mainhand: display.number, workspace: display.number,
                                       titleBar: 28, layout: .split(gameOnLeft: false))
        let original = window.frame
        let before = try await settledFrame()
        let target = desired.frame
        // Simulate the requested bounds and measured right-edge gaps.
        window.setFrame(CGRect(x: target.x, y: target.y, width: target.width - Double(shortfall),
                               height: target.height), display: true)
        defer { window.setFrame(original, display: true) }
        let actual = try await settledFrame()
        let trial = WindowTrial(before: before, applied: actual, started: Date())
        let work = try XCTUnwrap(Screens.visibleFrame(of: source))
        let measured = try desired.readingWindow(.fromTopLeft(actual, primaryHeight: primary.frame.height),
                                                on: displays, workAreas: [source: work], nativeSourceID: source)
        XCTAssertEqual(measured.physicalWidth, 3840 - shortfall)
        XCTAssertEqual(measured.physicalHeight, 1080)
        XCTAssertEqual(measured.workspaceRect.width, (3840 - shortfall) / 2)
        XCTAssertEqual(measured.game.x, measured.workspaceRect.width)
        XCTAssertTrue(desired.alreadyPlaced(.fromTopLeft(actual, primaryHeight: primary.frame.height),
                                            on: displays, workAreas: [source: work], nativeSourceID: source))
        try await checkOccupied()

        let session = UUID().uuidString
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(session)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("CompanionTopology.lua")
        let defaults = try XCTUnwrap(UserDefaults(suiteName: session))
        defer { defaults.removePersistentDomain(forName: session) }
        let bridge = ManagedTopology(file: file, defaults: defaults)
        let access = ManagedTopology.Access(session: session, launchedAt: Date(), sessions: [session])
        let placeholder = Data(TopologyWriter.inert.utf8)
        try placeholder.write(to: file)
        let layout = TopologyWriter.lua(measured, generatedAt: TopologyWriter.timestamp())
        let current = try await settledFrame()
        guard trial.canKeep(current: current, now: Date()) else { throw ProjectionError("Fixture moved before Keep") }
        try bridge.write(layout, replacing: bridge.snapshot(), as: access) { text in
            try Data(text.utf8).write(to: file, options: .atomic)
        }
        XCTAssertTrue(try bridge.ownsCurrent(Data(layout.utf8), as: access))
        print("DISPLAY-PROBE kept window \(actual), canvas \(measured.physicalWidth)x1080 on \(source)")
        if #available(macOS 15, *) {
            try await project(measured)
        } else {
            throw ProjectionError("The display runner requires macOS 15 or later.")
        }
        window.setFrame(original, display: true)
        let restored = try await settledFrame()
        XCTAssertTrue(WindowRestore.verified(settled: restored, targetAX: before, targetDisplayCocoa: primary.frame,
                                            primaryHeight: primary.frame.height, exact: true))
        XCTAssertEqual(try bridge.restore(as: access), .restored)
        XCTAssertEqual(try Data(contentsOf: file), placeholder)
        print("DISPLAY-PROBE restored window \(restored) and packaged placeholder")
    }

    func settledFrame() async throws -> ScreenRect {
        func read() -> ScreenRect? {
            NativeRegistrationTests.pumpEvents()
            let r = window.frame
            let frame = ScreenRect(x: r.minX, y: r.minY, width: r.width, height: r.height)
                .topLeft(primaryHeight: Screens.primaryHeight)
            let id = WindowIdentity.visibleID(ownerPID: ProcessInfo.processInfo.processIdentifier, frame: frame)
            return id == CGWindowID(window.windowNumber) ? frame : nil
        }
        let samples: PlacementReadback = await withCheckedContinuation { continuation in
            PlacementReadback.observe(immediate: read(), read: read, after: { delay, sample in
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { sample() }
            }, completion: { continuation.resume(returning: $0) })
        }
        return try XCTUnwrap(samples.settled, "WindowServer did not confirm \(window.frame)")
    }

    @available(macOS 15, *)
    func project(_ plan: SpanPlan, previewHandoff: Bool = false,
                 expectedScreens: [String: UInt32]? = nil) async throws {
        let width = plan.physicalWidth
        let height = plan.physicalHeight
        let bitmap = CGSize(width: width, height: height + 28)
        func surface(_ r: PixelRect) throws -> ProjectionSurface {
            try XCTUnwrap(ProjectionSurface(pixels: CGRect(x: r.x, y: r.y, width: r.width, height: r.height),
                                            width: width, height: height, titlePixels: 28))
        }
        let main = try surface(plan.game)
        let workspace = try surface(plan.workspaceRect)
        let primary = try XCTUnwrap(NSScreen.screens.first(where: { $0.frame.origin == .zero }))
        let model = AppModel(demo: false)
        let projector = model.projector
        let pattern = try XCTUnwrap(window.contentView as? GamePattern)
        let firstEvent = pattern.events.count
        let destination = FixtureDestination(window: window, plan: plan, receive: pattern.receive)
        let game = ProjectedGame(target: destination, mainhand: main, workspace: workspace)
        let session = try XCTUnwrap(projector.beginProjection(game: game, source: plan.mainhand.id,
                                                            selectionCurrent: { self.window.isVisible }))
        defer { projector.stop() }

        // Limit discovery and capture to the fixture process, even on a permissioned runner.
        let content: SCShareableContent = try await withCheckedThrowingContinuation { continuation in
            SCShareableContent.getCurrentProcessShareableContent { content, error in
                if let content { continuation.resume(returning: content) }
                else { continuation.resume(throwing: error ?? ProjectionError("No fixture capture inventory")) }
            }
        }
        let number = CGWindowID(window.windowNumber)
        let target = try XCTUnwrap(content.windows.first { $0.windowID == number })
        let filter = SCContentFilter(desktopIndependentWindow: target)
        XCTAssertEqual(filter.contentRect.size, bitmap)
        XCTAssertEqual(filter.pointPixelScale, 1)
        let config = WorkspaceProjector.captureConfiguration(width: width, height: height + 28)
        let received = XCTestExpectation(description: "Complete fixture frame")
        let output = StreamOutput(session: session, expectedWidth: width, expectedHeight: height + 28,
            onFrame: { current, sample, surface in
                projector.present(session: current, sampleBuffer: sample, surface: surface)
                received.fulfill()
            }, onHeartbeat: { _ in }, onError: { _, message in XCTFail(message) })
        let stream = SCStream(filter: filter, configuration: config, delegate: output)
        try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: DispatchQueue(label: "offhand.fixture"))
        try await stream.startCapture()
        let result = await XCTWaiter.fulfillment(of: [received], timeout: 8)
        XCTAssertEqual(result, .completed)
        do {
            model.pollStatus()
            XCTAssertTrue(model.pollSummary.contains("projectedCoverage="))
            XCTAssertFalse(model.pollSummary.contains("clientsAndAddon="))
            let coverage = try XCTUnwrap(projector.validatedCoverage(pid: game.pid))
            XCTAssertEqual(coverage.frame, plan.frame.topLeft(primaryHeight: Screens.primaryHeight))
            XCTAssertEqual(coverage.title, 28)
            XCTAssertNil(projector.validatedCoverage(pid: -1))
            print("DISPLAY-PROBE repeated placement and projected coverage \(coverage.frame), title \(coverage.title)")
            XCTAssertTrue(projector.ready)
            XCTAssertFalse(projector.inputEnabled)
            if !previewHandoff { try verifyProjectionInput(projector: projector, pattern: pattern, width: width) }
        } catch {
            try? await stream.stopCapture()
            throw error
        }
        try await stream.stopCapture()
        for (role, channel) in [("Mainhand", 0), ("Workspace", 2)] {
            let panel = try XCTUnwrap(NSApp.windows.first { $0.isVisible && $0.title == "Offhand · " + role })
            if previewHandoff {
                let screen = try XCTUnwrap(panel.screen)
                if let expectedScreens {
                    let id = try XCTUnwrap(ProjectionSides.displayID(screen))
                    XCTAssertEqual(id, expectedScreens[role])
                    XCTAssertTrue(screen.frame.contains(CGPoint(x: panel.frame.midX, y: panel.frame.midY)))
                    print("SIDES-PROBE live \(role) id=\(id) x=\(screen.frame.minX) borderless=\(projector.borderless)")
                } else {
                    XCTAssertEqual(WorkspaceProjector.screenIdentifier(screen), UserDefaults.standard.string(forKey: "projection.\(role).screen"))
                }
            } else { XCTAssertEqual(panel.screen, primary) }
            let view = try XCTUnwrap(panel.contentView)
            view.layoutSubtreeIfNeeded()
            let layer = try XCTUnwrap(view.layer?.sublayers?.first(where: { $0.contents != nil }))
            var pixel = [UInt8](repeating: 0, count: 4)
            try pixel.withUnsafeMutableBytes { bytes in
                let context = try XCTUnwrap(CGContext(data: bytes.baseAddress, width: 1, height: 1,
                    bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.translateBy(x: -layer.bounds.midX, y: -layer.bounds.midY)
                layer.render(in: context)
            }
            XCTAssertGreaterThan(pixel[channel], 180, "\(role) sampled \(pixel)")
            XCTAssertLessThan(pixel[2 - channel], 70, "\(role) sampled \(pixel)")
            print("DISPLAY-PROBE ScreenCaptureKit \(role) RGBA \(pixel)")
        }
        if previewHandoff {
            print("PREVIEW-PROBE kept layout published, both regular projection crops verified with input off")
        } else if let path = ProcessInfo.processInfo.environment["OFFHAND_PROBE_CLIENT"] {
            let events = Array(pattern.events.dropFirst(firstEvent))
            window.orderOut(nil)
            defer { window.orderFrontRegardless() }
            try await verifyExternalClient(bundle: URL(fileURLWithPath: path), plan: plan,
                                           projector: projector, events: events)
        }
        projector.stop()
        XCTAssertNil(projector.validatedCoverage(pid: game.pid))
        XCTAssertFalse(NSApp.windows.contains { $0.isVisible && $0.title.hasPrefix("Offhand · ") })
    }
}

final class GamePattern: NSView {
    private(set) var events: [CGEvent] = []

    func receive(_ event: CGEvent) throws {
        let window = try XCTUnwrap(window)
        let screen = CGPoint(x: event.location.x, y: Screens.primaryHeight - event.location.y)
        let point = convert(window.convertPoint(fromScreen: screen), from: nil)
        XCTAssertTrue(bounds.contains(point) && point.y < bounds.height - 28, "Input outside game canvas: \(point)")
        XCTAssertEqual(event.getIntegerValueField(.eventSourceUserData), ProjectedGame.syntheticEventTag)
        events.append(event)
    }

    override func draw(_ dirtyRect: NSRect) {
        let halves = bounds.divided(atDistance: bounds.width / 2, from: .minXEdge)
        NSColor.blue.setFill()
        halves.slice.fill()
        NSColor.red.setFill()
        halves.remainder.fill()
        NSColor.green.setFill()
        bounds.divided(atDistance: 28, from: .maxYEdge).slice.fill()
    }
}
