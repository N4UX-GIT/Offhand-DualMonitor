import Foundation
import WorkspaceProjection

/// One short, ordered sequence per validation. No app state, URLs or file
/// contents cross this boundary. Never hold the lock during a system call.
final class WatchdogTrace: @unchecked Sendable {
    struct Report {
        let elapsed: Double
        let expired: Bool
        let atDeadline: String?
        let phases: [(String, Double)]

        func retryable(extendedRecovery: Bool) -> Bool {
            switch atDeadline {
            case "windowInfo", "windowMatch": return true
            // A completed check may have queued a reply before the deadline.
            // It is stale when handled, just like a slow layout read.
            case "layout", "layoutRead", "layoutDigest", "layoutClose", "mainQueue": return extendedRecovery
            default: return false
            }
        }

        var summary: String {
            let parts = phases.map { name, ms in "\(name)=\(String(format: "%.2f", ms))" }
            let state = atDeadline.map { "expiredDuring=\($0)" } ?? "withinDeadline"
            return "Validation (ms): \(state) total=\(String(format: "%.2f", elapsed)) " + parts.joined(separator: " ")
        }
    }

    private let lock = NSLock()
    private let deadline: DispatchTime
    private var marks: [(String, DispatchTime)]

    init(start: DispatchTime, deadline: DispatchTime) {
        self.deadline = deadline
        marks = [("workerQueue", start)]
    }

    func enter(_ phase: CaptureCheck.Phase) { mark(phase.rawValue) }
    func started() { mark("worker") }
    func finished() { mark("mainQueue") }

    private func mark(_ phase: String) {
        lock.lock()
        marks.append((phase, .now()))
        lock.unlock()
    }

    func report() -> Report {
        lock.lock()
        let now = DispatchTime.now()
        let history = marks
        lock.unlock()
        return Self.describe(history, deadline: deadline, now: now)
    }

    // A blocked main queue may service both the timer and the reply late.
    // Locate the phase at expiry, even if the worker has since moved on.
    static func describe(_ history: [(String, DispatchTime)], deadline: DispatchTime,
                         now: DispatchTime) -> Report {
        let expired = now >= deadline
        var phases: [(String, Double)] = []
        var atDeadline: String?
        for (index, mark) in history.enumerated() {
            let end = index + 1 < history.count ? history[index + 1].1 : now
            let duration = Double(end.uptimeNanoseconds - mark.1.uptimeNanoseconds) / 1_000_000
            phases.append((mark.0, duration))
            if expired && mark.1 <= deadline { atDeadline = mark.0 }
        }
        return Report(elapsed: phases.reduce(0) { $0 + $1.1 }, expired: expired,
                      atDeadline: atDeadline, phases: phases)
    }
}

/// Main actor owns the lifecycle. A worker only sees an immutable read closure.
/// At most one read can be outstanding, even when a layout write invalidates it.
@MainActor
final class WatchdogReader {
    struct Timeout: LocalizedError {
        var errorDescription: String? {
            "Checking the projection took too long. Check the WoW window and start projection again."
        }
    }

    private let queue = DispatchQueue(label: "Offhand.ProjectionValidation", qos: .userInitiated)
    private var generation = 0
    private var ticket = 0
    private var delayedTicket: Int?
    private(set) var initialDeadline: DispatchTime?
    private(set) var busy = false
    private(set) var skipped = 0
    private(set) var lastReport: WatchdogTrace.Report?
    private(set) var delayedRead: WatchdogTrace.Report?

    func invalidate() { generation &+= 1 }
    func recordSkippedTick() { skipped += 1 }

    // One retry only. Never use a late success to authorize coverage or
    // input. The original operation must finish before the fresh read starts.
    @discardableResult
    func submit<T: Sendable>(timeout: TimeInterval = 1, extendedRecovery: Bool = false,
                             onWindowDelay: (@MainActor @Sendable (WatchdogTrace.Report) -> Bool)? = nil,
                             read: @escaping @Sendable (WatchdogTrace) throws -> T,
                             completion: @escaping @MainActor @Sendable (Result<T, Error>) -> Void) -> Bool {
        guard !busy else { recordSkippedTick(); return false }
        busy = true
        let start = DispatchTime.now()
        delayedRead = nil
        initialDeadline = start + timeout
        // The caller must enter view-only mode before any retry. The longer
        // budget is available only after the caller checks input safety.
        // Both attempts still expire after one second each. Neither an expired
        // success nor a known mismatch can authorize input or measurements.
        let limit = start + timeout * (extendedRecovery ? 5.0 : 3.0)
        attempt(start: start, timeout: timeout, limit: limit, extendedRecovery: extendedRecovery,
                onWindowDelay: onWindowDelay, read: read, completion: completion)
        return true
    }

    private func attempt<T: Sendable>(
        start: DispatchTime, timeout: TimeInterval, limit: DispatchTime, extendedRecovery: Bool,
        onWindowDelay: (@MainActor @Sendable (WatchdogTrace.Report) -> Bool)?,
        read: @escaping @Sendable (WatchdogTrace) throws -> T,
        completion: @escaping @MainActor @Sendable (Result<T, Error>) -> Void
    ) {
        ticket &+= 1
        let number = ticket
        let version = generation
        let deadline = min(start + timeout, limit)
        let trace = WatchdogTrace(start: start, deadline: deadline)
        let finish: @MainActor @Sendable (Result<T, Error>?) -> Void = { [weak self] result in
            guard let self, self.busy, self.ticket == number else { return }
            guard version == self.generation else { self.busy = false; return }
            let report = trace.report()
            self.lastReport = report
            if let result, !report.expired {
                self.busy = false
                completion(result)
                return
            }
            // A known invalid window, display or digest always takes priority.
            if let result, case .failure(let error) = result {
                self.busy = false
                completion(.failure(error))
                return
            }
            if let onWindowDelay, DispatchTime.now() < limit,
               report.retryable(extendedRecovery: extendedRecovery),
               self.delayedTicket == number || onWindowDelay(report) {
                self.delayedTicket = number
                guard version == self.generation else { self.busy = false; return }
                // The deadline timer may win the race. Keep the slot occupied
                // until the worker returns or the independent hard limit fires.
                guard result != nil else { return }
                let next = DispatchTime.now()
                if next < limit {
                    self.delayedRead = report
                    self.attempt(start: next, timeout: timeout, limit: limit, extendedRecovery: false,
                                 onWindowDelay: nil, read: read, completion: completion)
                    return
                }
            }
            self.busy = false
            completion(.failure(Timeout()))
        }
        queue.async {
            trace.started()
            let result = Result { try read(trace) }
            trace.finished()
            DispatchQueue.main.async { finish(result) }
        }
        DispatchQueue.main.asyncAfter(deadline: deadline) { finish(nil) }
        if onWindowDelay != nil {
            DispatchQueue.main.asyncAfter(deadline: limit) { finish(nil) }
        }
    }
}
