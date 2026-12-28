import AppKit

/// A validation timeout tears down the tap even during a native drag. Wait
/// only for the original buttons to be released. Never post a button event.
@MainActor
struct DeferredCursorReturn {
    enum Outcome: String { case waiting, returned, fallback, cancelled, expired, failed }

    struct Screen: Equatable {
        let id: CGDirectDisplayID
        let uuid: String?
        let frame: CGRect
        var usable = true
        var builtIn = false
    }

    struct Route: Equatable {
        let source, destination: Screen
        let point: CGPoint
        let fallback: Bool
    }

    struct Layout {
        let entry: CGPoint
        let source, output: Screen
        let original: [Screen]
        let panelIDs: Set<CGDirectDisplayID>

        func resolve(cursor: CGPoint, screens: [Screen], online: Set<CGDirectDisplayID>?,
                     physical: (Set<CGDirectDisplayID>) -> Set<CGDirectDisplayID>) -> Route? {
            guard let current = screens.first(where: { $0.id == source.id }),
                  current.usable, current.uuid == source.uuid, current.frame.contains(cursor) else { return nil }
            if let existing = screens.first(where: { $0.id == output.id }) {
                // A moved, sleeping or replaced display is not a disconnect.
                guard current == source, existing == output, existing.usable else { return nil }
                return Route(source: current, destination: existing, point: entry, fallback: false)
            }

            // WindowServer may translate the source when a neighbor disappears.
            // Require both display lists to confirm loss and reject reconnections.
            guard let online, online == Set(screens.map(\.id)), !online.contains(output.id),
                  let uuid = output.uuid, !screens.contains(where: { $0.uuid == uuid }),
                  source.uuid != nil, source.frame.size == current.frame.size,
                  screens.filter({ $0.uuid == source.uuid }).count == 1 else { return nil }
            let hardware = physical(online)
            let candidates = screens.filter { candidate in
                guard candidate.id != source.id, candidate.usable, hardware.contains(candidate.id),
                      let identity = candidate.uuid, candidate.frame.intersection(current.frame).isEmpty,
                      screens.filter({ $0.uuid == identity }).count == 1 else { return false }
                return original.contains { $0.id == candidate.id && $0.uuid == identity && $0.usable }
            }
            // AppKit lists the primary screen first. Prefer the other projection
            // panel, then the built-in display, before using that ordering.
            guard let monitor = candidates.first(where: { panelIDs.contains($0.id) })
                    ?? candidates.first(where: { $0.builtIn }) ?? candidates.first else { return nil }
            return Route(source: current, destination: monitor,
                         point: CGPoint(x: monitor.frame.midX, y: monitor.frame.midY), fallback: true)
        }
    }

    private let layout: Layout
    private let activity: [UInt32]
    private let deadline: DispatchTime
    private var releasedAt: CGPoint?
    private var releaseRoute: Route?
    #if DEBUG
    var fixturePhysicalIDs: Set<CGDirectDisplayID>?
    #endif

    // Drag motion belongs to the interrupted gesture. Free movement, scrolling
    // or another press (even an entire click between polls) supersedes it.
    private static func activityCounts() -> [UInt32] {
        [CGEventType.leftMouseDown, .rightMouseDown, .otherMouseDown, .mouseMoved, .scrollWheel].map {
            CGEventSource.counterForEventType(.combinedSessionState, eventType: $0)
        }
    }

    private static func screens() -> [Screen]? {
        let height = Screens.primaryHeight
        var result: [Screen] = []
        for screen in NSScreen.screens {
            guard let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
            else { return nil }
            let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue()
            let frame = CGDisplayBounds(id)
            let ns = screen.frame
            let matches = frame == CGRect(x: ns.minX, y: height - ns.maxY, width: ns.width, height: ns.height)
            let usable = matches && !frame.isEmpty && CGDisplayIsActive(id) != 0 &&
                CGDisplayIsAsleep(id) == 0 && CGDisplayIsInMirrorSet(id) == 0
            result.append(Screen(id: id, uuid: uuid.map { CFUUIDCreateString(nil, $0) as String },
                                 frame: frame, usable: usable, builtIn: CGDisplayIsBuiltin(id) != 0))
        }
        return result
    }

    init?(entry: CGPoint, sourceID: CGDirectDisplayID, sourceFrame: CGRect,
          panelIDs: Set<CGDirectDisplayID> = []) {
        activity = Self.activityCounts()
        deadline = .now() + 5
        guard !sourceFrame.contains(entry), let original = Self.screens(),
              let source = original.first(where: { $0.id == sourceID && $0.usable && $0.frame == sourceFrame }),
              let output = original.first(where: { $0.id != sourceID && $0.usable && $0.frame.contains(entry) })
        else { return nil }
        layout = Layout(entry: entry, source: source, output: output, original: original, panelIDs: panelIDs)
    }

    private func route(at point: CGPoint) -> Route? {
        guard let screens = Self.screens() else { return nil }
        let missing = !screens.contains { $0.id == layout.output.id }
        let online = missing ? VirtualSourceController.onlineIDs() : nil
        return layout.resolve(cursor: point, screens: screens, online: online) { ids in
            #if DEBUG
            if let fixturePhysicalIDs { return fixturePhysicalIDs }
            #endif
            return CursorMonitor.physicalIDs(ids)
        }
    }

    mutating func poll() -> Outcome {
        guard DispatchTime.now() < deadline else { return .expired }
        guard NSEvent.pressedMouseButtons == 0 else { return releasedAt == nil ? .waiting : .cancelled }
        guard let point = CGEvent(source: nil)?.location, Self.activityCounts() == activity,
              let target = route(at: point) else { return .cancelled }
        // Require the same cursor and route over a quiet interval. A queued
        // move or another screen change after button-up supersedes this return.
        guard let releasedAt else {
            self.releasedAt = point
            releaseRoute = target
            return .waiting
        }
        guard releasedAt == point, target == releaseRoute else { return .cancelled }
        // Inventory reads can stall. Recheck after them, before the only warp.
        guard let latest = Self.screens(), latest.contains(target.source), latest.contains(target.destination)
        else { return .cancelled }
        if target.fallback {
            guard !latest.contains(where: { $0.uuid == layout.output.uuid }),
                  !VirtualSourceController.stillListed(layout.output.id) else { return .cancelled }
        }
        guard CGEvent(source: nil)?.location == point, Self.activityCounts() == activity,
              NSEvent.pressedMouseButtons == 0 else { return .cancelled }
        guard DispatchTime.now() < deadline else { return .expired }
        guard CGWarpMouseCursorPosition(target.point) == .success else { return .failed }
        return target.fallback ? .fallback : .returned
    }
}
