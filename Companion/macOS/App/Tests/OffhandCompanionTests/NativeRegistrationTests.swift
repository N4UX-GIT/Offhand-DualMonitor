import AppKit
import XCTest
import OffhandCore
@testable import OffhandCompanion

final class NativeRegistrationTests: XCTestCase {
    @MainActor private static let launchAppKit: Void = {
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApp.finishLaunching()
    }()

    @MainActor
    private func prepareRunner() throws {
        guard ProcessInfo.processInfo.environment["OFFHAND_NATIVE_PROBE"] == "1" else {
            throw XCTSkip("Requires the disposable display-registration runner.")
        }
        _ = Self.launchAppKit
    }

    #if DEBUG
    @MainActor
    private func runGestures(_ suite: ThreeMonitorProbe.GestureSuite) async throws {
        try prepareRunner()
        let path = try XCTUnwrap(ProcessInfo.processInfo.environment["OFFHAND_PROBE_CLIENT"])
        try await ThreeMonitorProbe().runGestures(bundle: URL(fileURLWithPath: path), suite: suite)
    }

    @MainActor func testGestureValidationDelays() async throws { try await runGestures(.validation) }
    @MainActor func testPendingReturnOnRestart() async throws { try await runGestures(.restart) }
    @MainActor func testPendingReturnOnOutputRemoval() async throws { try await runGestures(.removeOutput) }
    @MainActor func testRemovedOutputWithoutHardware() async throws { try await runGestures(.removeUnverified) }
    @MainActor func testRemovedOutputThenMotion() async throws { try await runGestures(.removeThenMove) }
    @MainActor func testPendingReturnOnSourceRemoval() async throws { try await runGestures(.removeSource) }
    #endif

    @MainActor
    func testDockReconnectPreservesProjectionSides() async throws {
        try prepareRunner()
        guard #available(macOS 15, *) else { throw XCTSkip("Fixture capture requires macOS 15") }
        try await ThreeMonitorProbe().runDockReconnect()
    }

    @MainActor
    func testRunnerRegistration() async throws {
        try prepareRunner()
        let fixture = NativeGameFixture()
        defer { fixture.window.close() }
        let pid = ProcessInfo.processInfo.processIdentifier
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let controller = VirtualSourceController(positionDefaults: defaults, runningGamePIDs: { [pid] })
        controller.provider = .native
        let initialScreens = screenIDs()
        let initialOnline = try onlineIDs()
        for (width, height, shortfall) in [(1920, 1080, 0), (3840, 1108, 0), (3840, 1108, 6), (3840, 1108, 11)] {
            controller.connect(width: String(width), height: String(height), allowed: {})
            try await waitUntilFinished(controller)
            print("DISPLAY-PROBE Companion \(width)x\(height) \(controller.lastDiagnostic)")
            let id = try XCTUnwrap(controller.activeNativeDisplayID, controller.lastDiagnostic)
            XCTAssertFalse(initialOnline.contains(id))
            XCTAssertFalse(initialScreens.contains(id))
            XCTAssertNotEqual(CGDisplayIsOnline(id), 0)
            XCTAssertNotEqual(CGDisplayIsActive(id), 0)
            XCTAssertEqual(CGDisplayIsInMirrorSet(id), 0)
            XCTAssertEqual(try onlineIDs(), initialOnline.union([id]))
            XCTAssertEqual(screenIDs(), initialScreens.union([id]))
            XCTAssertTrue(NSScreen.screens.contains {
                ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == id &&
                $0.frame.size == CGSize(width: width, height: height) && $0.backingScaleFactor == 1
            })
            if width == 3840 {
                try await fixture.spanAndProject(source: id, shortfall: shortfall) {
                    controller.disconnect(allowed: {})
                    try await self.waitUntilFinished(controller)
                    XCTAssertEqual(controller.activeNativeDisplayID, id)
                    XCTAssertTrue(controller.lastDiagnostic.contains("move it fully off"), controller.lastDiagnostic)
                    XCTAssertTrue(try self.onlineIDs().contains(id))
                    print("DISPLAY-PROBE protected occupied source \(id)")
                }
            }
            if shortfall == 11 {
                let snapshot = try XCTUnwrap(NativeSourcePosition.snapshot(id))
                var moved = snapshot.source
                moved.frame.x = -moved.frame.width
                moved.frame.y = Screens.primaryHeight - moved.frame.height
                let position = try XCTUnwrap(NativeSourcePosition(source: moved, others: snapshot.others))
                let result = position.restore(id)
                print("DISPLAY-PROBE manual arrangement \(result)")
                try await waitForLeftPosition(id)
                controller.rememberPosition()
                XCTAssertTrue(controller.hasPosition, controller.status)
            }
            controller.disconnect(allowed: {})
            try await waitUntilFinished(controller)
            XCTAssertNil(controller.activeNativeDisplayID, controller.removalDiagnostic)
            XCTAssertTrue(controller.lastDiagnostic.contains("result=disconnected"), controller.lastDiagnostic)
            XCTAssertEqual(try onlineIDs(), initialOnline)
            XCTAssertEqual(screenIDs(), initialScreens)
            print("DISPLAY-PROBE Companion disconnected id=\(id) \(controller.lastDiagnostic)")
        }
        let reopened = VirtualSourceController(positionDefaults: defaults, runningGamePIDs: { [pid] })
        reopened.provider = .native
        XCTAssertTrue(reopened.hasPosition)
        reopened.connect(width: "3840", height: "1108", allowed: {})
        try await waitUntilFinished(reopened)
        print("DISPLAY-PROBE reconnect \(reopened.lastDiagnostic)")
        let newID = try XCTUnwrap(reopened.activeNativeDisplayID)
        XCTAssertTrue(reopened.lastDiagnostic.contains("saved position"), reopened.lastDiagnostic)
        try await waitForLeftPosition(newID)
        reopened.forgetPosition()
        XCTAssertFalse(reopened.hasPosition)
        reopened.disconnect(allowed: {})
        try await waitUntilFinished(reopened)
        XCTAssertEqual(try onlineIDs(), initialOnline)
        XCTAssertEqual(screenIDs(), initialScreens)
        let path = try XCTUnwrap(ProcessInfo.processInfo.environment["OFFHAND_PROBE_CLIENT"])
        try await ThreeMonitorProbe().run(bundle: URL(fileURLWithPath: path))
    }

    @MainActor
    private func waitForLeftPosition(_ id: CGDirectDisplayID) async throws {
        for _ in 0..<50 {
            Self.pumpEvents()
            if let snapshot = NativeSourcePosition.snapshot(id), snapshot.source.frame.x == -3840,
               CGDisplayBounds(id).origin == CGPoint(x: -3840, y: 0) { return }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTFail("Quartz and AppKit did not agree on saved left position: \(CGDisplayBounds(id))")
    }

    func testPositionFollowsCornerWithNewIDsAndRejectsOverlap() throws {
        func screen(_ id: UInt32, _ x: Double, _ y: Double, _ width: Double) -> Display {
            Display(number: Int(id), id: id, name: "Panel",
                    frame: ScreenRect(x: x, y: y, width: width, height: id == 4 ? 1108 : 1080),
                    scale: 1, isPrimary: id == 1, persistentID: String(id))
        }
        let main = screen(1, 0, 0, 2560)
        var left = screen(3, -631, -1080, 1920)
        var right = screen(2, 1289, -1080, 1920)
        var source = screen(4, -4471, 0, 3840)
        let saved = try XCTUnwrap(NativeSourcePosition(source: source, others: [main, left, right]))
        source.id = 26
        source.frame.x = 2560
        left.id = 14
        XCTAssertEqual(saved.target(source: source, others: [right, main, left])?.x, -4471)
        left.frame.x = -641
        XCTAssertEqual(saved.target(source: source, others: [main, left, right])?.x, -4481)
        XCTAssertNil(saved.target(source: source, others: [main, left]))
        right.frame.x = -2561
        right.frame.y = 0
        XCTAssertNil(saved.target(source: source, others: [main, left, right]))
        right.frame.y = -1080
        right.persistentID = left.persistentID
        XCTAssertNil(saved.target(source: source, others: [main, left, right]))
    }

    @MainActor
    private func screenIDs() -> Set<CGDirectDisplayID> {
        Set(NSScreen.screens.compactMap {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
        })
    }

    private func onlineIDs() throws -> Set<CGDirectDisplayID> {
        var ids = [CGDirectDisplayID](repeating: 0, count: 128)
        var count: UInt32 = 0
        let result = CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count)
        guard result == .success, Int(count) < ids.count else {
            throw NSError(domain: "NativeRegistrationTests", code: Int(result.rawValue),
                          userInfo: [NSLocalizedDescriptionKey: "Could not read the complete online display list."])
        }
        return Set(ids.prefix(Int(count)))
    }

    @MainActor
    private func waitUntilFinished(_ controller: VirtualSourceController) async throws {
        let end = ProcessInfo.processInfo.systemUptime + 30
        while controller.busy && ProcessInfo.processInfo.systemUptime < end {
            Self.pumpEvents()
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTAssertFalse(controller.busy, "Virtual display operation timed out")
    }

    @MainActor
    static func pumpEvents() {
        while let event = NSApp.nextEvent(matching: .any, until: .distantPast, inMode: .default, dequeue: true) {
            NSApp.sendEvent(event)
        }
    }
}
