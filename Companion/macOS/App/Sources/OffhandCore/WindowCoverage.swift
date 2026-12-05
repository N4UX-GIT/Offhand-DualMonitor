import Foundation

/// A separate, expiring readback for the addon at UI load. The layout bridge
/// describes the requested layout and is never written by this observer.
public final class WindowCoverage {
    public static let filename = "CompanionWindowCoverage.lua"
    private static let header = "-- Offhand Companion window coverage (schema 1)."
    private static let empty = Data((header + "\nOffhandCompanionWindowCoverage = nil\n").utf8)
    private let writer = UUID().uuidString
    private var previous: (url: URL, fields: String, date: Int, bytes: Data)?

    public init() {}

    public static func fields(outer: ScreenRect, titleBar: Double, displays: [Display]) -> String? {
        guard (1...64).contains(displays.count), outer.width > 0, titleBar >= 0, outer.height > titleBar,
              displays.contains(where: { $0.frame.intersection(outer) != nil }) else { return nil }
        let content = ScreenRect(x: outer.x, y: outer.y, width: outer.width, height: outer.height - titleBar)
        let scale = Planner.windowScale(displays, frame: content)
        let client = Planner.pixelRect(content, content: content, scale: scale)
        guard client.width > 0, client.height > 0 else { return nil }
        var rows = [String]()
        for screen in displays {
            let r = Planner.pixelRect(screen.frame, content: content, scale: scale)
            guard r.width > 0, r.height > 0 else { return nil }
            rows.append("{x=\(r.x),y=\(r.y),width=\(r.width),height=\(r.height)}")
        }
        return "width=\(client.width),height=\(client.height),displays={" + rows.joined(separator: ",") + "}"
    }

    private func marked(_ url: URL) throws -> Data? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true else { return nil }
        let data = try Data(contentsOf: url)
        let header = Data(Self.header.utf8)
        return data.starts(with: header + Data([10])) || data.starts(with: header + Data([13, 10])) ? data : nil
    }

    public func withdraw() throws {
        if let old = previous, try marked(old.url) == old.bytes {
            try Self.empty.write(to: old.url, options: .atomic)
        }
        previous = nil
    }

    public func update(url: URL, fields: String, now: Int = Int(Date().timeIntervalSince1970)) throws {
        if previous?.url != url { try withdraw() }
        if let old = previous, old.fields == fields, now >= old.date, now - old.date < 15 { return }
        guard try marked(url) != nil else { previous = nil; return }
        let line = "OffhandCompanionWindowCoverage = {schema=1,observedAt=\(now),\(fields)}"
        let record = Data((Self.header + "\n" + line + "\n-- Mac coverage writer " + writer + "\n").utf8)
        try record.write(to: url, options: .atomic)
        previous = (url, fields, now, record)
    }
}
