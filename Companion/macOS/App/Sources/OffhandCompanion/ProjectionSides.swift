import AppKit

/// An explicit preference for desktop positions. Only the model and display
/// mode travel across reconnects. Neither screen order nor a UUID picks a side.
struct ProjectionSides: Codable, Equatable {
    enum Side: String, Codable { case left, right }

    struct Mode: Codable, Hashable {
        let vendor, product: UInt32
        let width, height, scale: CGFloat
    }

    struct Output {
        let id: CGDirectDisplayID
        let mode: Mode
        let frame: CGRect
        let usable: Bool
    }

    let mode: Mode
    let mainhand: Side
    static let defaultsKey = "projection.sides.v1"

    static func saved(in defaults: UserDefaults = .standard) -> Self? {
        guard let data = defaults.data(forKey: defaultsKey) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }

    static func save(_ choice: Self?, in defaults: UserDefaults = .standard) throws {
        if let choice { defaults.set(try JSONEncoder().encode(choice), forKey: defaultsKey) }
        else { defaults.removeObject(forKey: defaultsKey) }
    }

    // The caller removes the WoW source first. This describes a user-selected
    // desktop pair only. It does not certify physical hardware for cursor return.
    @MainActor static func outputs(_ screens: [NSScreen]) -> [Output] {
        screens.compactMap { screen in
            guard let id = displayID(screen), CGDisplayIsBuiltin(id) == 0,
                  let key = CursorMonitor(vendor: CGDisplayVendorNumber(id), product: CGDisplayModelNumber(id),
                                          serial: 0) else { return nil }
            let frame = screen.frame
            let mode = Mode(vendor: key.vendor, product: key.product,
                            width: frame.width, height: frame.height, scale: screen.backingScaleFactor)
            let usable = CGDisplayIsActive(id) != 0 && CGDisplayIsAsleep(id) == 0 && CGDisplayIsInMirrorSet(id) == 0
            return Output(id: id, mode: mode, frame: frame, usable: usable)
        }
    }

    @MainActor static func displayID(_ screen: NSScreen) -> CGDirectDisplayID? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    static func select(_ side: Side, from outputs: [Output]) throws -> Self {
        let groups = Dictionary(grouping: outputs, by: \.mode).filter { $0.value.count == 2 }
        guard groups.count == 1, let mode = groups.keys.first else {
            throw ProjectionError("Connect one matching pair of external monitors with the same resolution and scaling.")
        }
        let choice = Self(mode: mode, mainhand: side)
        _ = try choice.resolve(outputs)
        return choice
    }

    func resolve(_ outputs: [Output]) throws -> (main: CGDirectDisplayID, work: CGDirectDisplayID) {
        let pair = outputs.filter { $0.mode == mode }.sorted { $0.frame.minX < $1.frame.minX }
        guard pair.count == 2, pair[0].id != pair[1].id, pair.allSatisfy(\.usable) else {
            throw ProjectionError("Reconnect the two matching monitors in extended mode or choose Saved screens in Advanced.")
        }
        let left = pair[0], right = pair[1]
        let overlap = min(left.frame.maxY, right.frame.maxY) - max(left.frame.minY, right.frame.minY)
        guard left.frame.maxX <= right.frame.minX, overlap >= mode.height / 2 else {
            throw ProjectionError("Arrange the matching monitors side by side in macOS Displays or choose Saved screens in Advanced.")
        }
        return mainhand == .left ? (left.id, right.id) : (right.id, left.id)
    }
}
