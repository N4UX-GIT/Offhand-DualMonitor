import AppKit
import XCTest
@testable import OffhandCompanion

final class ProjectionSidesTests: XCTestCase {
    private typealias Output = ProjectionSides.Output
    private func screen(_ id: UInt32, _ x: CGFloat, y: CGFloat = -1080, product: UInt32 = 42,
                        scale: CGFloat = 1, usable: Bool = true) -> Output {
        Output(id: id, mode: .init(vendor: 100, product: product, width: 1920, height: 1080, scale: scale),
               frame: CGRect(x: x, y: y, width: 1920, height: 1080), usable: usable)
    }

    func testBothDirectionsSurviveReorderingSwapsAndRenumbering() throws {
        let upper = screen(1, 0, y: 0, product: 41)
        let pair = [screen(2, -603), upper, screen(3, 1317)]
        for side in [ProjectionSides.Side.right, .left] {
            let choice = try ProjectionSides.select(side, from: pair)
            for (left, right) in [(screen(2, -603), screen(3, 1317)),
                                  (screen(3, -603), screen(2, 1317)),
                                  (screen(9, -4100, y: 78), screen(6, -2180, y: 115))] {
                let result = try choice.resolve([right, upper, left])
                XCTAssertEqual(result.main, side == .left ? left.id : right.id)
                XCTAssertEqual(result.work, side == .left ? right.id : left.id)
            }
        }
    }

    func testNoGuessForMissingExtraChangedOrUnusableOutput() throws {
        let left = screen(2, -603), right = screen(3, 1317)
        let choice = try ProjectionSides.select(.right, from: [left, right])
        for outputs in [[left], [left, right, screen(4, 3237)], [left, screen(3, 1317, product: 99)],
                        [left, screen(3, 1317, scale: 2)], [left, screen(3, 1317, usable: false)],
                        [left, screen(2, 1317)], [screen(4, 0, product: 19), screen(5, 1920, product: 19)]] {
            XCTAssertThrowsError(try choice.resolve(outputs))
        }
        let another = [screen(8, 0, product: 19), screen(9, 1920, product: 19)]
        XCTAssertThrowsError(try ProjectionSides.select(.left, from: [left, right] + another))
        XCTAssertEqual(try choice.resolve([left, right] + another).main, right.id)
    }

    func testRejectsStackedOverlappingAndDiagonalScreens() throws {
        let left = screen(2, -603)
        for right in [screen(3, -603, y: 0), screen(3, 1300), screen(3, 1317, y: -200)] {
            XCTAssertThrowsError(try ProjectionSides.select(.right, from: [left, right]))
        }
    }

    func testPreferencePersistsOnlyModeAndSideAndCanBeCleared() throws {
        let name = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertNil(ProjectionSides.saved(in: defaults))
        let choice = try ProjectionSides.select(.left, from: [screen(2, -603), screen(3, 1317)])
        try ProjectionSides.save(choice, in: defaults)
        XCTAssertEqual(ProjectionSides.saved(in: defaults), choice)
        let data = try XCTUnwrap(defaults.data(forKey: ProjectionSides.defaultsKey))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(json.keys), ["mode", "mainhand"])
        let mode = try XCTUnwrap(json["mode"] as? [String: Any])
        XCTAssertEqual(Set(mode.keys), ["vendor", "product", "width", "height", "scale"])
        try ProjectionSides.save(nil, in: defaults)
        XCTAssertNil(ProjectionSides.saved(in: defaults))
    }
}
