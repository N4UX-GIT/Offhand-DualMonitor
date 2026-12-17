import Foundation

/// Per-session timing. The caller serializes capture and delivery updates.
public struct ProjectionTiming {
    private struct Stage {
        var previous: TimeInterval?
        var peak: TimeInterval = 0
        var longCount = 0
        var latest: [TimeInterval] = []

        mutating func tick(_ time: TimeInterval, elapsed: TimeInterval) {
            guard time.isFinite else { return }
            if let previous { record(time - previous, elapsed: elapsed) }
            previous = time
        }

        mutating func record(_ interval: TimeInterval, elapsed: TimeInterval) {
            peak = max(peak, interval)
            if interval >= 0.050 {
                longCount += 1
                if latest.count == 4 { latest.removeFirst() }
                latest.append(elapsed)
            }
        }

        var summary: String {
            let times = latest.map { String(format: "%.2f", $0) }.joined(separator: ",")
            return "\(Int((peak * 1000).rounded()))ms/\(longCount)@[\(times)]"
        }
    }

    private var first: TimeInterval?
    private var source = Stage(), capture = Stage(), delivery = Stage(), queueWait = Stage()
    private var poll = Stage(), pendingWait = Stage()
    private var pendingSince: TimeInterval?
    private var validation = Stage(), geometry = Stage()
    private var polls = 0
    private var lastArrival: TimeInterval?
    public private(set) var captured = 0, delivered = 0, replaced = 0
    public var longPendingCount: Int { pendingWait.longCount }

    public init() {}

    public mutating func received(pts: TimeInterval, at now: TimeInterval, replacing: Bool) {
        let start = first ?? now
        first = start
        captured += 1
        if replacing { replaced += 1 }
        source.tick(pts, elapsed: now - start)
        capture.tick(now, elapsed: now - start)
        lastArrival = now
        if pendingSince == nil { pendingSince = now }
    }

    public mutating func dequeued(at now: TimeInterval) {
        guard let arrival = lastArrival, let start = first else { return }
        lastArrival = nil
        delivered += 1
        delivery.tick(now, elapsed: now - start)
        queueWait.record(now - arrival, elapsed: now - start)
        // Replacements refresh lastArrival even while the main thread is blocked.
        if let pendingSince { pendingWait.record(now - pendingSince, elapsed: now - start) }
        pendingSince = nil
    }

    public mutating func statusPoll(started: TimeInterval, ended: TimeInterval) {
        guard let first, started >= first, ended >= started else { return }
        polls += 1
        poll.record(ended - started, elapsed: ended - first)
    }

    public mutating func watchdog(started: TimeInterval, validated: TimeInterval, refreshed: TimeInterval?) {
        guard let first, started >= first, validated >= started else { return }
        validation.record(validated - started, elapsed: validated - first)
        if let refreshed, refreshed >= validated {
            geometry.record(refreshed - validated, elapsed: refreshed - first)
        }
    }

    public var summary: String {
        "Projection timing: complete=\(captured) dequeued=\(delivered) replaced=\(replaced); peak/count>=50ms@[last session seconds]: sourcePTS=\(source.summary) callback=\(capture.summary) mainDequeue=\(delivery.summary) queueWait=\(queueWait.summary) pendingWait=\(pendingWait.summary) projectionPoll=\(poll.summary) polls=\(polls) watchdogCheck=\(validation.summary) bridgeGeometry=\(geometry.summary)"
    }
}
