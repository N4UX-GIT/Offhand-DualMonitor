import CoreGraphics
import Foundation

/// One WindowServer inventory for this process, including windows hidden or on another Space.
public struct WindowIdentity {
    private struct Entry {
        let id: CGWindowID
        let visible: Bool
        let frame: ScreenRect?
    }
    private let windows: [Entry]

    public init?(ownerPID: Int32) {
        guard let all = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]],
              !all.isEmpty else { return nil }
        windows = all.compactMap { entry in
            guard (entry[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == ownerPID,
                  let id = (entry[kCGWindowNumber as String] as? NSNumber)?.uint32Value else { return nil }
            let bounds = entry[kCGWindowBounds as String] as? [String: Any]
            let rect = bounds.flatMap { CGRect(dictionaryRepresentation: $0 as CFDictionary) }
            let normal = (entry[kCGWindowLayer as String] as? NSNumber)?.intValue == 0
            let onScreen = (entry[kCGWindowIsOnscreen as String] as? NSNumber)?.boolValue == true
            return Entry(id: id, visible: normal && onScreen,
                         frame: normal ? rect.map { ScreenRect(x: $0.minX, y: $0.minY, width: $0.width, height: $0.height) } : nil)
        }
    }

    public func contains(_ id: CGWindowID) -> Bool { windows.contains { $0.id == id } }

    private func visibleID(for frame: ScreenRect) -> CGWindowID? {
        let matches = windows.filter { $0.frame?.matches(frame, tolerance: 1) == true }
        guard matches.count == 1, matches[0].visible else { return nil }
        return matches[0].id
    }

    public static func visibleID(ownerPID: Int32, frame: ScreenRect) -> CGWindowID? {
        WindowIdentity(ownerPID: ownerPID)?.visibleID(for: frame)
    }

    /// Match all candidates. Focus and the order returned by Accessibility can change across a relaunch.
    public func matchingWindow<T>(_ id: CGWindowID, in candidates: [T], frame: (T) -> ScreenRect?) -> T? {
        let matches = candidates.filter { candidate in
            guard let rect = frame(candidate) else { return false }
            return visibleID(for: rect) == id
        }
        return matches.count == 1 ? matches[0] : nil
    }
}
