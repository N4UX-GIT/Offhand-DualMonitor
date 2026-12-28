import OffhandCore
import XCTest
@testable import OffhandCompanion

final class MonitorDiagnosticsTests: XCTestCase {
    private func panel(_ number: Int, _ id: UInt32, _ uuid: String?) -> Display {
        Display(number: number, id: id, name: "Same name",
                frame: ScreenRect(x: number == 2 ? -603 : 1317, y: -1080, width: 1920, height: 1080),
                scale: 1, isPrimary: false, persistentID: uuid)
    }

    private func monitor(_ serial: UInt32) throws -> CursorMonitor {
        try XCTUnwrap(CursorMonitor(vendor: 12345, product: 67890, serial: serial))
    }

    func testDistinctTwinsTrackKeysSeparatelyFromUUIDsAfterRedock() throws {
        let a = try monitor(12345678), b = try monitor(87654321)
        var registry = CursorMonitor.Registry()
        registry.add(a, text: "private-a")
        registry.add(b, text: "private-b")
        var report = MonitorDiagnostics()
        let inventory = CursorMonitor.Inventory(keys: [2: a, 3: b], builtIn: [], registry: registry)
        XCTAssertEqual(inventory.physicalIDs, [2, 3])
        let before = report.lines(displays: [panel(2, 2, "uuid-left"), panel(3, 3, "uuid-right")],
                                  roles: [2: ["Workspace"], 3: ["Mainhand"]], inventory: inventory, online: [2, 3])
        XCTAssertTrue(before[2].contains("projection=Workspace uuid=U1(unique) model=M1 screens=2 key=K1"))
        XCTAssertTrue(before[3].contains("projection=Mainhand uuid=U2(unique) model=M1 screens=2 key=K2"))
        XCTAssertTrue(before[3].contains("driverKeys=2 exact=yes textSerials=2 hardware=serial-match"))

        // Both IDs change. The first screen now has B's key but A's old UUID.
        let rebound = CursorMonitor.Inventory(keys: [42: b, 41: a], builtIn: [], registry: registry)
        let after = report.lines(displays: [panel(2, 42, "uuid-left"), panel(3, 41, "uuid-right")],
                                 roles: [:], inventory: rebound, online: [41, 42])
        XCTAssertTrue(after[2].contains("uuid=U1(unique) model=M1 screens=2 key=K2"))
        XCTAssertTrue(after[3].contains("uuid=U2(unique) model=M1 screens=2 key=K1"))
        for secret in ["12345", "67890", "87654321", "private-", "uuid-left", "uuid-right"] {
            XCTAssertFalse((before + after).joined().contains(secret))
        }
    }

    func testSharedOrMissingNumericSerialCannotBeResolvedByTextOrUUID() throws {
        for serial: UInt32 in [0, 778899] {
            let key = try monitor(serial)
            var registry = CursorMonitor.Registry()
            registry.add(key, text: "one")
            registry.add(key, text: " one ")
            registry.add(key, text: "two")
            let inventory = CursorMonitor.Inventory(keys: [2: key, 3: key], builtIn: [], registry: registry)
            XCTAssertTrue(inventory.physicalIDs.isEmpty)
            var report = MonitorDiagnostics()
            let lines = report.lines(displays: [panel(2, 2, "left"), panel(3, 3, "right")],
                                     roles: [:], inventory: inventory, online: [2, 3])
            XCTAssertEqual(lines.filter { $0.contains("key=K1(shared)") }.count, 2)
            XCTAssertTrue(lines[2].contains(serial == 0 ? "serial=unknown" : "serial=present"))
            XCTAssertTrue(lines[3].contains("driverKeys=1 exact=yes textSerials=2 hardware=ambiguous"))
        }
    }

    func testSingleUnknownSerialMatchIsModelEvidenceOnly() throws {
        let key = try monitor(0)
        var registry = CursorMonitor.Registry()
        registry.add(key)
        let inventory = CursorMonitor.Inventory(keys: [3: key], builtIn: [], registry: registry)
        XCTAssertEqual(inventory.physicalIDs, [3])
        var report = MonitorDiagnostics()
        let lines = report.lines(displays: [panel(3, 3, nil)], roles: [:], inventory: inventory, online: nil)
        XCTAssertTrue(lines[0].contains("AppKit/Quartz=unknown"))
        XCTAssertTrue(lines[2].contains("uuid=missing"))
        XCTAssertTrue(lines[2].contains("hardware=model-only"))
    }

    func testSharedUUIDAndDifferentDriverSerialAreIndependent() throws {
        let a = try monitor(123), b = try monitor(456)
        var registry = CursorMonitor.Registry()
        registry.add(a)
        let inventory = CursorMonitor.Inventory(keys: [2: a, 3: b], builtIn: [], registry: registry)
        XCTAssertEqual(inventory.physicalIDs, [2])
        var report = MonitorDiagnostics()
        let lines = report.lines(displays: [panel(2, 2, "same"), panel(3, 3, "same")],
                                 roles: [:], inventory: inventory, online: [2])
        XCTAssertTrue(lines[0].contains("AppKit/Quartz=differ"))
        XCTAssertEqual(lines.filter { $0.contains("uuid=U1(shared)") }.count, 2)
        XCTAssertTrue(lines[2].contains("hardware=serial-match"))
        XCTAssertTrue(lines[3].contains("hardware=serial-mismatch"))
    }

    func testMissingDriverDataDoesNotCertifyExternalOrVirtualScreens() throws {
        let inventory = CursorMonitor.Inventory(keys: [2: try monitor(99)], builtIn: [1], registry: .init())
        XCTAssertEqual(inventory.physicalIDs, [1])
        var report = MonitorDiagnostics()
        let lines = report.lines(displays: [panel(1, 1, "internal"), panel(2, 2, "fake"), panel(3, 3, nil)],
                                 roles: [2: ["native-source"]], inventory: inventory, online: [1, 2, 3])
        XCTAssertTrue(lines[0].contains("AppKit/Quartz=agree"))
        XCTAssertTrue(lines[2].contains("hardware=built-in"))
        XCTAssertTrue(lines[3].contains("projection=native-source"))
        XCTAssertTrue(lines[3].contains("hardware=no-driver-match"))
        XCTAssertTrue(lines[4].contains("hardware=missing-key"))
    }
}
