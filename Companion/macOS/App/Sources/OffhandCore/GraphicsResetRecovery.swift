import Foundation

/// Accessibility reports window geometry. A return to an old size can also be a player resize.
/// Observation can offer a recovery; only reapply(), called after the player accepts, can move a window.
public final class GraphicsResetRecovery {
    public enum State: Equatable { case confirming, armed, offered, verifying, stopped }
    public private(set) var state = State.confirming
    public private(set) var stopReason: String?
    private let original: ScreenRect
    private let target: ScreenRect
    private var lastFrame: ScreenRect?
    private var stableSince: TimeInterval = 0
    private var recoveredAt: TimeInterval = 0
    private var attempts: [TimeInterval] = []

    public static func supports(clientFolder: String) -> Bool {
        ["_retail_", "_anniversary_"].contains(clientFolder.lowercased())
    }

    public init?(original: ScreenRect, target: ScreenRect) {
        guard original.isUsable, target.isUsable,
              original.width != target.width || original.height != target.height else { return nil }
        self.original = original
        self.target = target
    }

    private func stop(_ reason: String) {
        state = .stopped
        stopReason = reason
    }

    public func observe(_ frame: ScreenRect?, now: TimeInterval) {
        guard state != .stopped else { return }
        guard let frame, frame.isUsable else { stop("Window or layout ownership changed."); return }
        let changed = lastFrame != frame
        if changed {
            lastFrame = frame
            stableSince = now
        }
        let stable = now - stableSince
        switch state {
        case .confirming:
            guard stable >= 2 else { return }
            if frame != target { stop("The confirmed span did not remain stable.") }
            else { state = .armed }
        case .armed:
            guard frame != target, stable >= 2 else { return }
            guard frame.width == original.width, frame.height == original.height else {
                stop("The window changed to a different layout.")
                return
            }
            attempts.removeAll { now - $0 >= 300 }
            if attempts.count >= 3 { stop("Three recoveries in five minutes. Review the game before spanning again.") }
            else { state = .offered }
        case .offered:
            if frame == target { state = .armed }
            else if changed { stop("The window moved after the recovery offer.") }
        case .verifying:
            if now - recoveredAt > 20 { stop("The reapplied span could not be verified in time.") }
            else if frame == target, stable >= 4, now - recoveredAt >= 10 { state = .armed }
            else if now - recoveredAt >= 20 { stop("The reapplied span did not remain stable.") }
        case .stopped: break
        }
    }

    /// The reader must check the same session, window, display setup, and bridge on both reads.
    @discardableResult
    public func reapply(now: TimeInterval, read: () -> ScreenRect?, set: (ScreenRect) -> Void) -> Bool {
        guard state == .offered, let offered = lastFrame else { return false }
        guard read() == offered else { stop("The window changed before recovery."); return false }
        attempts.append(now)
        set(target)
        guard read() == target else { stop("The reapplied window bounds could not be verified."); return false }
        state = .verifying
        lastFrame = target
        stableSince = now
        recoveredAt = now
        return true
    }
}
