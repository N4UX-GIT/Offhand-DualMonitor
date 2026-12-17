import AppKit
import ApplicationServices
import OffhandCore

/// Read-only observations never authorize placement, repair or recovery.
struct PassiveWindowSample {
    let frame: ScreenRect
    let titled: Bool?
    let standard: Bool

    static func read(_ app: NSRunningApplication) -> Self? {
        guard let window = WowWindow.find(app: app, readTimeout: 0.15) else { return nil }
        AXUIElementSetMessagingTimeout(window.element, 0.15)
        guard let frame = window.frame else { return nil }
        return Self(frame: frame, titled: window.observedTitleBar, standard: window.isVisibleStandardWindow)
    }
}

/// A slow game cannot queue more work every two seconds. Invalidation
/// drops late results but leaves the worker occupied until the read returns.
final class PassiveWindowPoll {
    private let queue = DispatchQueue(label: "Offhand.WindowStatus", qos: .utility)
    private var generation = 0
    private(set) var busy = false
    private(set) var skipped = 0
    private(set) var expired = 0
    private(set) var peak: TimeInterval = 0

    func invalidate() { generation &+= 1 }

    @MainActor func start(read: @escaping () -> PassiveWindowSample?,
                          deliver: @escaping @MainActor (PassiveWindowSample?) -> Void) {
        guard !busy else { skipped += 1; return }
        busy = true
        let token = generation
        let start = ProcessInfo.processInfo.systemUptime
        let finish: @MainActor @Sendable (PassiveWindowSample?, TimeInterval) -> Void = { value, duration in
            self.busy = false
            self.peak = max(self.peak, duration)
            guard token == self.generation else { return }
            guard ProcessInfo.processInfo.systemUptime - start < 1.5 else {
                self.expired += 1
                deliver(nil)
                return
            }
            deliver(value)
        }
        queue.async {
            let value = read()
            let duration = ProcessInfo.processInfo.systemUptime - start
            DispatchQueue.main.async { finish(value, duration) }
        }
    }
}
