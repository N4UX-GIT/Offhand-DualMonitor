import Foundation

/// Remember which enabled Forever installations actually ran. A different WoW
/// client can outlive Forever, so publication waits for the last game to exit.
public struct ForeverExitWatch {
    private var pending = Set<String>()

    public init() {}

    public mutating func observe(running: [String?], enabled: Set<String>) -> [String] {
        pending.formIntersection(enabled)
        pending.formUnion(running.compactMap { $0 }.filter(enabled.contains))
        guard running.isEmpty else { return [] }
        let ready = pending.sorted()
        pending.removeAll()
        return ready
    }

    public mutating func forget(_ path: String) {
        pending.remove(path)
    }

    public mutating func retryAfterExit(_ path: String) {
        pending.insert(path)
    }
}
