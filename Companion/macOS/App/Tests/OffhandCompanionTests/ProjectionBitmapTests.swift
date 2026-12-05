import CoreGraphics
import Foundation
import WorkspaceProjection
import XCTest

final class ProjectionBitmapTests: XCTestCase {
    func testLowerStackedWorkspaceCropsTheRowsShownToThePlayer() throws {
        // A title row followed by two Mainhand rows and two Workspace rows.
        let bytes = Data([240, 240, 10, 11, 20, 21, 30, 31, 40, 41])
        let image = try XCTUnwrap(CGImage(width: 2, height: 5, bitsPerComponent: 8, bitsPerPixel: 8,
            bytesPerRow: 2, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: 0),
            provider: try XCTUnwrap(CGDataProvider(data: bytes as CFData)), decode: nil,
            shouldInterpolate: false, intent: .defaultIntent))
        let workspace = try XCTUnwrap(ProjectionSurface(pixels: CGRect(x: 0, y: 0, width: 2, height: 2),
            width: 2, height: 4, titlePixels: 1))
        let crop = try XCTUnwrap(image.cropping(to: workspace.crop))
        let bounds = CGRect(x: 0, y: 0, width: 40, height: 20)
        for y in 0..<2 {
            for x in 0..<2 {
                let point = CGPoint(x: 15 + x * 10, y: 5 + y * 10)
                let mapped = try XCTUnwrap(workspace.pixel(at: point, in: bounds))
                XCTAssertEqual(mapped.x, x)
                XCTAssertEqual(mapped.y, y)
                let cell = try XCTUnwrap(crop.cropping(to: CGRect(x: x, y: 1-y, width: 1, height: 1)))
                var value: UInt8 = 0
                try withUnsafeMutableBytes(of: &value) { out in
                    let ctx = try XCTUnwrap(CGContext(data: out.baseAddress, width: 1, height: 1,
                        bitsPerComponent: 8, bytesPerRow: 1, space: CGColorSpaceCreateDeviceGray(),
                        bitmapInfo: CGImageAlphaInfo.none.rawValue))
                    ctx.draw(cell, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                }
                XCTAssertEqual(Int(value), (y == 0 ? 40 : 30) + x)
            }
        }
    }
}
