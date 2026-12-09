import CoreGraphics
import CoreVideo
import Foundation
import IOSurface
import QuartzCore
import WorkspaceProjection
import XCTest
@testable import OffhandCompanion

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

    @MainActor
    func testIOSurfaceCALayerContentsRectMatchesCropOnMacOS() throws {
        var pixelBuffer: CVPixelBuffer?
        let attrs = [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary
        let status = CVPixelBufferCreate(kCFAllocatorDefault, 2, 5, kCVPixelFormatType_32BGRA, attrs, &pixelBuffer)
        XCTAssertEqual(status, kCVReturnSuccess)
        let buffer = try XCTUnwrap(pixelBuffer)

        CVPixelBufferLockBaseAddress(buffer, [])
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        let rows: [UInt8] = [240, 10, 20, 30, 40]
        for (row, baseVal) in rows.enumerated() {
            for col in 0..<2 {
                let offset = row * bytesPerRow + col * 4
                let v = UInt8(Int(baseVal) + col)
                base[offset + 0] = v
                base[offset + 1] = v
                base[offset + 2] = v
                base[offset + 3] = 255
            }
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])

        let surfaceRef = try XCTUnwrap(CVPixelBufferGetIOSurface(buffer)?.takeUnretainedValue())
        let ioSurface = unsafeBitCast(surfaceRef, to: IOSurface.self)

        let workspace = try XCTUnwrap(ProjectionSurface(pixels: CGRect(x: 0, y: 0, width: 2, height: 2),
                                                        width: 2, height: 4, titlePixels: 1))
        let layer = CALayer()
        layer.frame = CGRect(x: 0, y: 0, width: 2, height: 2)
        layer.contentsGravity = .resize
        layer.contents = ioSurface
        layer.contentsRect = WorkspaceProjector.normalizedContentsRect(
            crop: workspace.crop, bitmapSize: CGSize(width: 2, height: 5))

        var output = [UInt8](repeating: 0, count: 2 * 2 * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        try output.withUnsafeMutableBytes { raw in
            let ctx = try XCTUnwrap(CGContext(
                data: raw.baseAddress, width: 2, height: 2, bitsPerComponent: 8,
                bytesPerRow: 2 * 4, space: colorSpace, bitmapInfo: bitmapInfo))
            layer.render(in: ctx)
        }
        XCTAssertEqual(output[0], 30)
        XCTAssertEqual(output[4], 31)
        XCTAssertEqual(output[8], 40)
        XCTAssertEqual(output[12], 41)
    }
}
