import AppKit
import OffhandCore

/// The native source gets a new ID when recreated. Keep the offset from
/// the monitor it touched, including a corner-only contact in Arrange.
struct NativeSourcePosition: Codable {
    private struct Monitor: Codable, Equatable {
        let uuid: String
        let width, height, scale: Double
        let primary: Bool
    }
    private let monitors: [Monitor]
    private let anchor: String
    private let offset: ScreenRect

    private static func inventory(_ others: [Display]) -> [Monitor]? {
        let result = others.compactMap { d -> Monitor? in
            guard let uuid = d.persistentID, !uuid.isEmpty, d.frame.isUsable else { return nil }
            return Monitor(uuid: uuid, width: d.frame.width, height: d.frame.height, scale: d.scale, primary: d.isPrimary)
        }
        guard result.count == others.count, Set(result.map(\.uuid)).count == result.count,
              result.filter(\.primary).count == 1 else { return nil }
        return result.sorted { $0.uuid < $1.uuid }
    }

    private static func touches(_ a: ScreenRect, _ b: ScreenRect) -> Bool {
        max(a.x, b.x) <= min(a.right, b.right) && max(a.y, b.y) <= min(a.top, b.top)
    }

    init?(source: Display, others: [Display]) {
        let frame = source.frame
        guard !source.isPrimary, source.scale == 1, frame.isUsable,
              let monitors = Self.inventory(others),
              others.allSatisfy({ $0.frame.intersection(frame) == nil }),
              let neighbor = others.first(where: { Self.touches(frame, $0.frame) }),
              let uuid = neighbor.persistentID else { return nil }
        self.monitors = monitors
        anchor = uuid
        offset = ScreenRect(x: frame.x - neighbor.frame.x, y: frame.y - neighbor.frame.y,
                            width: frame.width, height: frame.height)
    }

    func target(source: Display, others: [Display]) -> ScreenRect? {
        guard !source.isPrimary, source.scale == 1, source.frame.width == offset.width,
              source.frame.height == offset.height, Self.inventory(others) == monitors,
              let neighbor = others.first(where: { $0.persistentID == anchor }) else { return nil }
        var frame = offset
        frame.x += neighbor.frame.x
        frame.y += neighbor.frame.y
        guard frame.isUsable, Self.touches(frame, neighbor.frame),
              others.allSatisfy({ $0.frame.intersection(frame) == nil }) else { return nil }
        return frame
    }

    @MainActor static func snapshot(_ id: CGDirectDisplayID) -> (source: Display, others: [Display])? {
        let screens = Screens.read()
        guard id != CGMainDisplayID(), let source = screens.first(where: { $0.id == id }),
              let main = screens.first(where: { $0.id == CGMainDisplayID() }),
              screens.allSatisfy({ display in
                  let rect = display.frame.topLeft(primaryHeight: main.frame.height)
                  return CGDisplayIsActive(display.id) != 0 && CGDisplayIsInMirrorSet(display.id) == 0 &&
                      CGDisplayBounds(display.id) == CGRect(x: rect.x, y: rect.y, width: rect.width, height: rect.height)
              }) else { return nil }
        return (source, screens.filter { $0.id != id })
    }

    @MainActor func restore(_ id: CGDirectDisplayID) -> String {
        guard let current = Self.snapshot(id),
              let frame = target(source: current.source, others: current.others),
              let primary = current.others.first(where: { $0.isPrimary }),
              let x = Int32(exactly: frame.x), let y = Int32(exactly: primary.frame.height - frame.top)
        else { return "Saved position does not match this arrangement. Check Displays > Arrange." }
        if current.source.frame == frame { return "Already at the saved position." }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { return "Could not start display positioning." }
        guard CGConfigureDisplayOrigin(config, id, x, y) == .success else {
            CGCancelDisplayConfiguration(config)
            return "macOS declined the saved position. Check Displays > Arrange."
        }
        guard CGCompleteDisplayConfiguration(config, .forSession) == .success,
              CGDisplayBounds(id).origin == CGPoint(x: Int(x), y: Int(y)),
              current.others.allSatisfy({ d in
                  let r = d.frame.topLeft(primaryHeight: primary.frame.height)
                  return CGDisplayBounds(d.id) == CGRect(x: r.x, y: r.y, width: r.width, height: r.height)
              }) else { return "Could not verify the saved position. Check Displays > Arrange." }
        return "Restored the saved position."
    }
}
