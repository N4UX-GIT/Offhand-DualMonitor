import Foundation

/// A rectangle in macOS points, Cocoa's way: origin at the primary display's bottom-left, y up.
public struct ScreenRect: Codable, Equatable, CustomStringConvertible {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var right: Double { x + width }
    public var top: Double { y + height }
    public var area: Double { width * height }

    public func intersection(_ other: ScreenRect) -> ScreenRect? {
        let x0 = max(x, other.x), y0 = max(y, other.y)
        let x1 = min(right, other.right), y1 = min(top, other.top)
        if x1 <= x0 || y1 <= y0 { return nil }
        return ScreenRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    public static func union(_ rects: [ScreenRect]) -> ScreenRect {
        guard let first = rects.first else { return ScreenRect(x: 0, y: 0, width: 0, height: 0) }
        var x0 = first.x, y0 = first.y, x1 = first.right, y1 = first.top
        for r in rects.dropFirst() {
            x0 = min(x0, r.x); y0 = min(y0, r.y)
            x1 = max(x1, r.right); y1 = max(y1, r.top)
        }
        return ScreenRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    /// The same rectangle the way Accessibility places windows: from the primary display's top-left, y down.
    public func topLeft(primaryHeight: Double) -> ScreenRect {
        ScreenRect(x: x, y: primaryHeight - top, width: width, height: height)
    }

    /// Back from Accessibility's top-left coordinates to Cocoa's.
    public static func fromTopLeft(_ r: ScreenRect, primaryHeight: Double) -> ScreenRect {
        ScreenRect(x: r.x, y: primaryHeight - (r.y + r.height), width: r.width, height: r.height)
    }

    public var description: String {
        "\(Geometry.format(x)),\(Geometry.format(y)) \(Geometry.format(width))x\(Geometry.format(height))"
    }
}

/// A rectangle in WoW's pixels, from the canvas's bottom-left (the topology file's rectangles).
public struct PixelRect: Codable, Equatable {
    public var x: Int
    public var y: Int
    public var width: Int
    public var height: Int

    public init(x: Int, y: Int, width: Int, height: Int) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

/// One display as macOS reports it.
public struct Display: Codable, Equatable, Identifiable {
    /// 1-based, in macOS's order (the primary first)
    public var number: Int
    /// CGDirectDisplayID
    public var id: UInt32
    public var persistentID: String?
    public var name: String
    /// points, Cocoa coordinates
    public var frame: ScreenRect
    /// backingScaleFactor: 2 on Retina
    public var scale: Double
    public var isPrimary: Bool

    public init(number: Int, id: UInt32, name: String, frame: ScreenRect, scale: Double, isPrimary: Bool,
                persistentID: String? = nil) {
        self.number = number
        self.id = id
        self.persistentID = persistentID
        self.name = name
        self.frame = frame
        self.scale = scale
        self.isPrimary = isPrimary
    }

    public var pixelWidth: Int { Geometry.roundInt(frame.width * scale) }
    public var pixelHeight: Int { Geometry.roundInt(frame.height * scale) }
    public var isPortrait: Bool { frame.height > frame.width }

    /// "2: LG ULTRAGEAR  1080 x 1920 pixels, portrait" (as the helper's --list)
    public var summary: String {
        var s = "\(number): \(name.isEmpty ? "Display" : name)  \(pixelWidth) x \(pixelHeight) pixels"
        if scale != 1 { s += " (Retina, \(Geometry.format(scale))x)" }
        if isPortrait { s += ", portrait" }
        if isPrimary { s += ", main display" }
        return s
    }
}

public enum Geometry {
    /// JavaScript's Math.round (half up), so the Swift and JavaScript cores agree to the pixel
    public static func round(_ v: Double) -> Double { (v + 0.5).rounded(.down) }
    public static func roundInt(_ v: Double) -> Int { Int(round(v)) }

    public static func format(_ v: Double) -> String {
        if v == v.rounded() { return String(Int(v)) }
        return String(format: "%.2f", v)
    }
}
