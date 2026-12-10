import AppKit
import XCTest
@testable import OffhandCompanion

final class NativeRegistrationTests: XCTestCase {
    @MainActor
    func testRunnerRegistration() async throws {
        guard ProcessInfo.processInfo.environment["OFFHAND_NATIVE_PROBE"] == "1" else {
            throw XCTSkip("Requires the disposable display-registration runner.")
        }
        _ = NSApplication.shared
        let controller = VirtualSourceController()
        controller.provider = .native
        for (width, height) in [(1920, 1080), (3840, 1108)] {
            let before = Set(NSScreen.screens.map { $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber })
            controller.connect(width: String(width), height: String(height), allowed: {})
            try await waitUntilFinished(controller)
            print("DISPLAY-PROBE Companion \(width)x\(height) id=\(String(describing: controller.activeNativeDisplayID)) \(controller.lastDiagnostic)")
            if let id = controller.activeNativeDisplayID {
                XCTAssertNotEqual(CGDisplayIsOnline(id), 0)
                XCTAssertNotEqual(CGDisplayIsActive(id), 0)
                XCTAssertEqual(CGDisplayIsInMirrorSet(id), 0)
                XCTAssertTrue(NSScreen.screens.contains {
                    ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == id &&
                    $0.frame.size == CGSize(width: width, height: height) && $0.backingScaleFactor == 1
                })
                controller.disconnect(allowed: {})
                try await waitUntilFinished(controller)
                XCTAssertNil(controller.activeNativeDisplayID)
                print("DISPLAY-PROBE Companion disconnected \(controller.lastDiagnostic)")
            }
            let after = Set(NSScreen.screens.map { $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber })
            XCTAssertEqual(before, after)
        }
    }

    @MainActor
    private func waitUntilFinished(_ controller: VirtualSourceController) async throws {
        let end = ProcessInfo.processInfo.systemUptime + 30
        while controller.busy && ProcessInfo.processInfo.systemUptime < end {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTAssertFalse(controller.busy, "Virtual display operation timed out")
    }
}
