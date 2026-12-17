import OffhandCore

func checkProjectionTiming() {
    var timing = ProjectionTiming()
    for i in 0..<9 {
        let t = Double(i) / 46
        timing.received(pts: t, at: t + 10, replacing: false)
        timing.dequeued(at: t + 10.001)
    }
    check(timing.summary.contains("sourcePTS=22ms/0@[] callback=22ms/0@[] mainDequeue=22ms/0@[]"),
          "steady 46 FPS stays below the diagnostic gap threshold")
    timing.watchdog(started: 10.4, validated: 10.52, refreshed: 10.6)
    timing.watchdog(started: 10.7, validated: 10.702, refreshed: nil)
    check(timing.summary.contains("watchdogCheck=120ms/1@[0.52] bridgeGeometry=80ms/1@[0.60]"),
          "separate capture validation from bridge geometry on the same frame-session clock")
    // Capture continues while the main queue stalls. Two newer frames replace the queued one.
    for i in 9...11 {
        let t = Double(i) / 46
        timing.received(pts: t, at: t + 10, replacing: i > 9)
    }
    timing.dequeued(at: 10.31)
    check(timing.summary.contains("complete=12 dequeued=10 replaced=2"), "count coalesced frames")
    check(timing.summary.contains("mainDequeue=135ms/1@") && timing.summary.contains("queueWait=71ms/1@"),
          "main-thread delay is visible even after replacement")
    var capture = ProjectionTiming()
    capture.received(pts: 100, at: 1, replacing: false)
    for i in 1...4 { capture.heartbeat(at: 1 + Double(i) * 0.02, unchanged: true) }
    capture.received(pts: 100.10, at: 1.101, replacing: true, entered: 1.10)
    check(capture.summary.contains("anySample=20ms/0@") &&
          capture.summary.contains("idle=4 other=0 gapsWithIdle=1 callbackExcess50=0"),
          "idle samples explain a complete-frame gap without a callback interruption")
    capture.received(pts: 100.12, at: 1.285, replacing: true, entered: 1.22)
    capture.presented(started: 1.30, ended: 1.38)
    check(capture.summary.contains("anySample=120ms/1@") && capture.summary.contains("callbackExcess50=1") &&
          capture.summary.contains("prepare=65ms/1@") && capture.summary.contains("present=80ms/1@"),
          "separate excess callback spacing, sample preparation and UI presentation")
    var paired = ProjectionTiming()
    paired.received(pts: 0, at: 10, replacing: false)
    paired.dequeued(at: 10)
    paired.heartbeat(at: 10.1, unchanged: true)
    paired.received(pts: 0.4, at: 10.4, replacing: false)
    paired.dequeued(at: 10.402)
    check(paired.gapSummary.contains("firstCallbackMs=400.0 firstSourceStepMs=400.0") &&
          paired.gapSummary.contains("arrivals=1 idleSamples=1"), "pair source spacing with one delivery gap")
    paired.received(pts: 0.42, at: 10.42, replacing: false)
    paired.received(pts: 1.2, at: 11.2, replacing: true)
    check(paired.currentWait(at: 11.21).contains("firstPending=790.0 latestComplete=10.0 arrivals=2"),
          "capture an unfinished wait and replacements if projection stops before dequeue")
    paired.dequeued(at: 11.21)
    check(paired.currentWait(at: 11.22).contains("firstPending=none"), "drain clears outstanding wait")
    check(paired.gapSummary.contains("firstCallbackMs=18.0 firstSourceStepMs=20.0") &&
          paired.gapSummary.contains("newestWaitMs=10.0 arrivals=2 idleSamples=0"),
          "do not blame a later source gap when a frame was already waiting")
    check(paired.summary.contains("delivery50[pending=1 idleBefore=1 callbackExcess=0 sourceStep=0 mixed=0 ge100=2"),
          "idle and blocked intervals count once each even after a replacement")
    var slow = ProjectionTiming()
    for (pts, arrival, dequeue) in [(0.0, 0.0, 0.0), (0.02, 0.12, 0.13), (0.24, 0.34, 0.35),
                                    (Double.nan, 0.44, 0.45), (0.4, 0.49, 0.52)] {
        slow.received(pts: pts, at: arrival, replacing: false)
        slow.dequeued(at: dequeue)
    }
    check(slow.summary.contains("delivery50[pending=0 idleBefore=0 callbackExcess=1 sourceStep=1 mixed=2"),
          "match callback excess, widely spaced source timestamps, missing PTS and split delays")
    slow.received(pts: 0.42, at: 0.55, replacing: false)
    slow.heartbeat(at: 0.56, unchanged: true)
    slow.received(pts: 0.45, at: 0.57, replacing: true)
    slow.dequeued(at: 0.65)
    check(slow.summary.contains("delivery50[pending=1 idleBefore=0") && slow.summary.contains("0.65/130/pending"),
          "later idle callbacks do not hide main-thread wait")
    var upstream = ProjectionTiming()
    var blocked = ProjectionTiming()
    blocked.received(pts: 0, at: 10, replacing: false)
    blocked.dequeued(at: 10)
    blocked.received(pts: 0.015, at: 10.015, replacing: false)
    blocked.received(pts: 1.03, at: 11.03, replacing: true)
    blocked.statusPoll(started: 10.008, ended: 11.039)
    blocked.dequeued(at: 11.04)
    check(blocked.summary.contains("mainDequeue=1040ms/1@") &&
          blocked.summary.contains("queueWait=10ms/0@") && blocked.summary.contains("pendingWait=1025ms/1@"),
          "newest frame age cannot hide a blocked main queue")
    check(blocked.summary.contains("projectionPoll=1031ms/1@[1.04] polls=1"),
          "record long status polls against the frame session clock")
    for i in 0...6 {
        let t = Double(i) * 3
        upstream.received(pts: t, at: t + 5, replacing: false)
        upstream.dequeued(at: t + 5)
    }
    check(upstream.summary.contains("sourcePTS=3000ms/6@[9.00,12.00,15.00,18.00]") &&
          upstream.summary.contains("callback=3000ms/6@") && upstream.summary.contains("queueWait=0ms/0@[]"),
          "recurring upstream gaps retain bounded history and do not imply main-queue delay")
    var history = upstream
    history.received(pts: 18.25, at: 23.25, replacing: false)
    history.dequeued(at: 23.25)
    check(history.summary.contains("ge100=7 recentSecMsKind=[6.00/3000/source") &&
          history.summary.contains("18.25/250/source]"), "retain the most recent six large delivery gaps")
    upstream.received(pts: .nan, at: 25, replacing: false)
    check(upstream.summary.contains("sourcePTS=3000ms/6@"), "ignore unavailable presentation timestamps")
}

func checkNativeDisplayConfirmation() {
    var observation = NativeDisplayConfirmation()
    var elapsed = 0.0
    var configurations = 0
    let offline = observation.wait(ready: { false }, online: { false }, configure: { configurations += 1 },
                                   uptime: { elapsed }, pause: { elapsed += 0.5 })
    check(!offline && !observation.sawOnline && observation.polls == 16 && configurations == 0,
          "assigned but offline display cannot be configured or reported ready")
    observation = NativeDisplayConfirmation()
    elapsed = 0
    let confirmed = observation.wait(ready: { configurations == 1 }, online: { elapsed >= 2 },
                                    configure: { configurations += 1 }, uptime: { elapsed }, pause: { elapsed += 0.5 })
    check(confirmed && observation.sawOnline && configurations == 1 && observation.polls == 5,
          "configure on late online transition, then verify readiness")
    observation = NativeDisplayConfirmation()
    elapsed = 0
    let wrongMode = observation.wait(ready: { false }, online: { true }, configure: {},
                                    uptime: { elapsed }, pause: { elapsed += 2 })
    check(!wrongMode && observation.sawOnline && observation.polls == 5,
          "online with an unconfirmed mode times out")
}
