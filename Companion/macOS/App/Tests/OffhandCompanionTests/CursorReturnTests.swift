import AppKit
import XCTest
@testable import OffhandCompanion

final class CursorReturnTests: XCTestCase {
    private typealias Screen = DeferredCursorReturn.Screen
    private typealias Layout = DeferredCursorReturn.Layout
    private let point = CGPoint(x: -3430, y: 1649)
    private let source = Screen(id: 4, uuid: "source", frame: CGRect(x: -4443, y: 1052, width: 3840, height: 1108))
    private let shifted = Screen(id: 4, uuid: "source", frame: CGRect(x: -3840, y: 1052, width: 3840, height: 1108))
    private let lost = Screen(id: 2, uuid: "left", frame: CGRect(x: -603, y: 2160, width: 1920, height: 1080))
    private let right = Screen(id: 3, uuid: "right", frame: CGRect(x: 1317, y: 2160, width: 1920, height: 1080))
    private let upper = Screen(id: 1, uuid: "main", frame: CGRect(x: 0, y: 1080, width: 2560, height: 1080))
    private let laptop = Screen(id: 5, uuid: "laptop", frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), builtIn: true)
    private var layout: Layout {
        Layout(entry: CGPoint(x: 357, y: 2700), source: source, output: lost,
               original: [upper, laptop, source, right, lost], panelIDs: [lost.id, right.id])
    }

    func testSurvivorPriorityAndTranslatedSource() throws {
        let screens = [upper, shifted, laptop, right]
        func route(_ physical: Set<CGDirectDisplayID>) -> DeferredCursorReturn.Route? {
            layout.resolve(cursor: point, screens: screens, online: [1, 3, 4, 5]) { _ in physical }
        }
        let result = try XCTUnwrap(route([1, 3, 5]))
        XCTAssertTrue(result.fallback)
        XCTAssertEqual(result.point, CGPoint(x: 2277, y: 2700))
        XCTAssertEqual(result.source, shifted)
        XCTAssertEqual(route([1, 5])?.destination, laptop)
        XCTAssertEqual(route([1])?.destination, upper)
        XCTAssertNil(route([4]))
        XCTAssertNil(route([]))
    }

    func testNoFallbackWithoutConfirmedLossAndStableIdentity() {
        func reject(_ displays: [Screen], _ ids: Set<CGDirectDisplayID>?, at cursor: CGPoint? = nil) {
            XCTAssertNil(layout.resolve(cursor: cursor ?? point, screens: displays, online: ids) { $0 })
        }
        reject([source, right], nil)
        reject([source, right], [2, 3, 4])
        reject([source, right, lost], [3, 4], at: .zero)
        reject([shifted, right], [3, 4], at: CGPoint(x: 1800, y: 2700))
        reject([right], [3])
        reject([source, right, Screen(id: 6, uuid: lost.uuid, frame: lost.frame)], [3, 4, 6])
        reject([source, right, Screen(id: 2, uuid: "replacement", frame: lost.frame)], [2, 3, 4])
        reject([source, Screen(id: 3, uuid: "replacement", frame: right.frame)], [3, 4])
        reject([Screen(id: 4, uuid: "replacement", frame: shifted.frame), right], [3, 4])
        reject([source, Screen(id: 6, uuid: "new", frame: right.frame)], [4, 6])
        reject([source, Screen(id: 3, uuid: right.uuid, frame: source.frame)], [3, 4])
        var sleeping = right
        sleeping.usable = false
        reject([source, sleeping], [3, 4])
        var mirrored = lost
        mirrored.usable = false
        reject([source, right, mirrored], [2, 3, 4])
    }

    func testOrdinaryReturnStillRequiresUnchangedFrames() {
        let exact = layout.resolve(cursor: point, screens: [source, lost], online: [2, 4]) { _ in
            XCTFail("Ordinary returns should not read the hardware registry")
            return []
        }
        XCTAssertEqual(exact?.point, layout.entry)
        XCTAssertEqual(exact?.fallback, false)
        XCTAssertNil(layout.resolve(cursor: point, screens: [shifted, lost], online: [2, 4]) { $0 })
    }

    func testExternalHardwareMustCorroborateOneDisplay() throws {
        let key = try XCTUnwrap(CursorMonitor(attributes: ["LegacyManufacturerID": 123, "ProductID": 456]))
        XCTAssertEqual(key, CursorMonitor(vendor: 123, product: 456, serial: 0))
        XCTAssertNil(CursorMonitor(attributes: ["LegacyManufacturerID": 123]))
        XCTAssertNil(CursorMonitor(vendor: .max, product: 456, serial: 2))
        XCTAssertEqual(CursorMonitor.matching([3: key], records: [key]), [3])
        XCTAssertTrue(CursorMonitor.matching([3: key, 6: key], records: [key]).isEmpty)
        XCTAssertTrue(CursorMonitor.matching([3: key], records: []).isEmpty)
        XCTAssertTrue(CursorMonitor.matching([3: key], records: [
            try XCTUnwrap(CursorMonitor(vendor: 123, product: 456, serial: 7))
        ]).isEmpty)
    }
}
