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

    // Keep one matched interval instead of correlating unrelated peaks.
    private struct Gap {
        let time, elapsed, firstArrival, newestWait: TimeInterval
        let source: TimeInterval?
        let complete, idle: Int

        var summary: String {
            func ms(_ value: Double) -> String { String(format: "%.1f", value * 1000) }
            return "gapMs=\(ms(time)) endSec=\(String(format: "%.2f", elapsed)) firstCallbackMs=\(ms(firstArrival)) firstSourceStepMs=\(source.map(ms) ?? "unknown") newestWaitMs=\(ms(newestWait)) arrivals=\(complete) idleSamples=\(idle)"
        }
    }
    // Group each long delivery once, using the first frame available for
    // that dequeue. These are observations, not a diagnosis of GPU load.
    private struct DeliveryGaps {
        var waiting = 0, idle = 0, excess = 0, spaced = 0, mixed = 0
        var severe = 0
        var recent: [(TimeInterval, TimeInterval, String)] = []

        mutating func record(_ gap: Gap, waitingFor: TimeInterval, idleBeforeFirst: Bool,
                             callbackStep: TimeInterval?) {
            let label: String
            if waitingFor >= 0.050 {
                waiting += 1
                label = "pending"
            } else if gap.firstArrival < 0.050 {
                mixed += 1
                label = "mixed"
            } else if idleBeforeFirst {
                idle += 1
                label = "idle"
            } else if let callbackStep, let step = gap.source, callbackStep - step >= 0.050 {
                excess += 1
                label = "callback"
            } else if let step = gap.source, step >= 0.050 {
                spaced += 1
                label = "source"
            } else {
                mixed += 1
                label = "mixed"
            }
            if gap.time >= 0.100 {
                severe += 1
                if recent.count == 6 { recent.removeFirst() }
                recent.append((gap.elapsed, gap.time, label))
            }
        }

        var summary: String {
            let history = recent.map {
                String(format: "%.2f/%.0f/", $0.0, $0.1 * 1000) + $0.2
            }.joined(separator: ",")
            return "pending=\(waiting) idleBefore=\(idle) callbackExcess=\(excess) sourceStep=\(spaced) mixed=\(mixed) ge100=\(severe) recentSecMsKind=[\(history)]"
        }
    }
    private var deliveryGaps = DeliveryGaps()
    private var firstCallbackStep: TimeInterval?
    private var idleBeforeFirst = false
    private var longestGap: Gap?
    private var firstPendingEntry: TimeInterval?, firstPendingStep: TimeInterval?
    private var deliveredCaptureCount = 0, deliveredIdleCount = 0
    public var gapSummary: String { longestGap?.summary ?? "no interval yet" }

    private var first: TimeInterval?
    private var source = Stage(), capture = Stage(), delivery = Stage(), queueWait = Stage()
    private var poll = Stage(), pendingWait = Stage()
    private var sample = Stage(), preparation = Stage(), presentation = Stage()
    private var idle = 0, other = 0, callbacksWithIdle = 0, excess = 0
    private var idleSinceComplete = false
    private var previousPTS: TimeInterval?, previousCallback: TimeInterval?
    private var pendingSince: TimeInterval?
    private var validation = Stage(), geometry = Stage()
    private var polls = 0
    private var lastArrival: TimeInterval?
    public private(set) var captured = 0, delivered = 0, replaced = 0
    public var longPendingCount: Int { pendingWait.longCount }

    #if DEBUG
    // The runner exports aligned process uptime readings. Disabled by default
    // and bounded even if a trial never finishes.
    public private(set) var probeFrames: [[Double]]?
    public mutating func beginProbeTrace() { probeFrames = [] }
    #endif

    public init() {}

    // Unchanged windows can deliver idle samples between complete frames.
    // Measure callback spacing separately from pixel updates and UI work.
    public mutating func heartbeat(at now: TimeInterval, unchanged: Bool) {
        if unchanged {
            idle += 1
            idleSinceComplete = true
        } else { other += 1 }
        if let first { sample.tick(now, elapsed: now - first) }
    }

    public mutating func presented(started: TimeInterval, ended: TimeInterval) {
        guard let first, ended >= started else { return }
        presentation.record(ended - started, elapsed: ended - first)
    }

    public mutating func received(pts: TimeInterval, at now: TimeInterval, replacing: Bool, entered: TimeInterval? = nil) {
        let start = first ?? now
        first = start
        captured += 1
        if replacing { replaced += 1 }
        source.tick(pts, elapsed: now - start)
        let entry = entered ?? now
        sample.tick(entry, elapsed: entry - start)
        preparation.record(now - entry, elapsed: now - start)
        if let last = previousCallback, entry - last >= 0.050 {
            if idleSinceComplete { callbacksWithIdle += 1 }
            // Compare intervals only. The clocks need not share an epoch.
            if let previousPTS, pts.isFinite, pts >= previousPTS,
               (entry - last) - (pts - previousPTS) >= 0.050 { excess += 1 }
        }
        if pendingSince == nil {
            firstPendingEntry = entry
            firstCallbackStep = previousCallback.map { entry - $0 }
            idleBeforeFirst = idle > deliveredIdleCount
            if let previousPTS, pts.isFinite, pts >= previousPTS {
                firstPendingStep = pts - previousPTS
            } else { firstPendingStep = nil }
        }
        previousPTS = pts.isFinite ? pts : nil
        previousCallback = entry
        idleSinceComplete = false
        capture.tick(entry, elapsed: entry - start)
        lastArrival = now
        if pendingSince == nil { pendingSince = now }
    }

    public mutating func dequeued(at now: TimeInterval) {
        guard let arrival = lastArrival, let start = first else { return }
        lastArrival = nil
        delivered += 1
        #if DEBUG
        if let count = probeFrames?.count, count < 8192 {
            probeFrames?.append([now, firstPendingEntry ?? arrival, firstPendingStep ?? -1,
                                 pendingSince ?? arrival, arrival, Double(captured - deliveredCaptureCount)])
        }
        #endif
        if let prior = delivery.previous, let entry = firstPendingEntry {
            // A callback may have entered before the preceding dequeue
            // and only published the sample afterwards.
            let gap = Gap(time: now - prior, elapsed: now - start,
                          firstArrival: entry - prior, newestWait: now - arrival,
                          source: firstPendingStep, complete: captured - deliveredCaptureCount,
                          idle: idle - deliveredIdleCount)
            if gap.time > (longestGap?.time ?? 0) { longestGap = gap }
            if gap.time >= 0.050, let pendingSince {
                deliveryGaps.record(gap, waitingFor: now - pendingSince, idleBeforeFirst: idleBeforeFirst,
                                    callbackStep: firstCallbackStep)
            }
        }
        deliveredCaptureCount = captured
        deliveredIdleCount = idle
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

    // A timeout can close projection before the main queue drains the
    // newest sample, so the last unfinished interval has no dequeue record.
    public func currentWait(at now: TimeInterval) -> String {
        func age(_ time: TimeInterval?) -> String {
            guard let time else { return "none" }
            return String(format: "%.1f", max(0, now - time) * 1000)
        }
        return "currentWaitMs[lastDequeue=\(age(delivery.previous)) firstPending=\(age(pendingSince)) latestComplete=\(age(previousCallback)) arrivals=\(captured - deliveredCaptureCount)]"
    }

    public var summary: String {
        "Projection timing: complete=\(captured) dequeued=\(delivered) replaced=\(replaced); peak/count>=50ms@[last session seconds]: sourcePTS=\(source.summary) callback=\(capture.summary) mainDequeue=\(delivery.summary) queueWait=\(queueWait.summary) pendingWait=\(pendingWait.summary) projectionPoll=\(poll.summary) polls=\(polls) watchdogCheck=\(validation.summary) bridgeGeometry=\(geometry.summary) anySample=\(sample.summary) prepare=\(preparation.summary) present=\(presentation.summary) idle=\(idle) other=\(other) gapsWithIdle=\(callbacksWithIdle) callbackExcess50=\(excess) longestDelivery[\(gapSummary)] delivery50[\(deliveryGaps.summary)]"
    }
}
