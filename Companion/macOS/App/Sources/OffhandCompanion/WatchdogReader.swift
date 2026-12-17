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
    private let queue = DispatchQueue(label: "Offhand.ProjectionValidation", qos: .userInitiated)
    private var generation = 0
    private var ticket = 0
    private(set) var busy = false
    private(set) var skipped = 0
    private(set) var lastReport: WatchdogTrace.Report?

    func invalidate() { generation &+= 1 }

    @discardableResult
    func submit<T: Sendable>(timeout: TimeInterval = 1,
                             read: @escaping @Sendable (WatchdogTrace) throws -> T,
                             completion: @escaping @MainActor @Sendable (Result<T, Error>) -> Void) -> Bool {
        guard !busy else { skipped += 1; return false }
        busy = true
        ticket &+= 1
        let number = ticket
        let version = generation
        let start = DispatchTime.now()
        let deadline = start + timeout
        let trace = WatchdogTrace(start: start, deadline: deadline)
        let finish: @MainActor @Sendable (Result<T, Error>?) -> Void = { [weak self] result in
            guard let self, self.busy, self.ticket == number else { return }
            self.busy = false
            guard version == self.generation else { return }
            let report = trace.report()
            self.lastReport = report
            guard let result, !report.expired else {
                // Late work can never refresh coverage or keep input active.
                completion(.failure(ProjectionError("Checking the projection took too long. Check the WoW window and start projection again.")))
                return
            }
            completion(result)
        }
        queue.async {
            trace.started()
            let result = Result { try read(trace) }
            trace.finished()
            DispatchQueue.main.async { finish(result) }
        }
        DispatchQueue.main.asyncAfter(deadline: deadline) { finish(nil) }
        return true
    }
}
