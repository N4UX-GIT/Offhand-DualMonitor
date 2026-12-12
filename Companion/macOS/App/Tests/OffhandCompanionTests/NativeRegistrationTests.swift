import AppKit
import XCTest
@testable import OffhandCompanion

final class NativeRegistrationTests: XCTestCase {
    @MainActor
    func testRunnerRegistration() async throws {
        guard ProcessInfo.processInfo.environment["OFFHAND_NATIVE_PROBE"] == "1" else {
            throw XCTSkip("Requires the disposable display-registration runner.")
        }
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApp.finishLaunching()
        let fixture = NativeGameFixture()
        defer { fixture.window.close() }
        let pid = ProcessInfo.processInfo.processIdentifier
        let controller = VirtualSourceController(runningGamePIDs: { [pid] })
        controller.provider = .native
        let initialScreens = screenIDs()
        let initialOnline = try onlineIDs()
        for (width, height, shortfall) in [(1920, 1080, 0), (3840, 1108, 0), (3840, 1108, 6)] {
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
            controller.disconnect(allowed: {})
            try await waitUntilFinished(controller)
            XCTAssertNil(controller.activeNativeDisplayID, controller.removalDiagnostic)
            XCTAssertTrue(controller.lastDiagnostic.contains("result=disconnected"), controller.lastDiagnostic)
            XCTAssertEqual(try onlineIDs(), initialOnline)
            XCTAssertEqual(screenIDs(), initialScreens)
            print("DISPLAY-PROBE Companion disconnected id=\(id) \(controller.lastDiagnostic)")
        }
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
