import Foundation

/// The source bitmap has a top-left origin. Addon rectangles and unflipped AppKit views use bottom-left.
public struct ProjectionSurface {
    public let pixels: CGRect
    public let crop: CGRect

    public init?(pixels: CGRect, width: Int, height: Int, titlePixels: Int) {
        guard (1...16384).contains(width), (1...16384).contains(height), (0...512).contains(titlePixels),
              pixels.size.width > 0, pixels.size.height > 0, pixels.minX >= 0, pixels.minY >= 0,
              pixels.maxX <= CGFloat(width), pixels.maxY <= CGFloat(height),
              [pixels.origin.x, pixels.origin.y, pixels.width, pixels.height].allSatisfy({ $0.isFinite && $0 == $0.rounded() })
        else { return nil }
        self.pixels = pixels
        crop = CGRect(x: pixels.minX, y: CGFloat(height + titlePixels) - pixels.maxY,
                      width: pixels.width, height: pixels.height)
    }

    public func fitted(in bounds: CGRect) -> CGRect {
        guard bounds.width > 0, bounds.height > 0 else { return .zero }
        let scale = min(bounds.width / pixels.width, bounds.height / pixels.height)
        let size = CGSize(width: pixels.width * scale, height: pixels.height * scale)
        return CGRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2,
                      width: size.width, height: size.height)
    }

    public func pixel(at point: CGPoint, in bounds: CGRect) -> (x: Int, y: Int)? {
        let image = fitted(in: bounds)
        guard point.x >= image.minX, point.x < image.maxX, point.y >= image.minY, point.y < image.maxY
        else { return nil }
        let x = floor((point.x - image.minX) * pixels.width / image.width)
        let y = floor((point.y - image.minY) * pixels.height / image.height)
        return (Int(pixels.minX + min(x, pixels.width - 1)), Int(pixels.minY + min(y, pixels.height - 1)))
    }
}
