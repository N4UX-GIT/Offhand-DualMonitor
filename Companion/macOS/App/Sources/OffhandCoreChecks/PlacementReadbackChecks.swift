import Foundation
import OffhandCore

func checkDelayedWindowPlacement() {
    let main = Display(number: 1, id: 1, name: "Right",
                       frame: ScreenRect(x: 0, y: 0, width: 3440, height: 1440), scale: 1, isPrimary: true)
    let left = Display(number: 2, id: 2, name: "Left",
                       frame: ScreenRect(x: -1920, y: 154, width: 1920, height: 1080), scale: 1, isPrimary: false)
    let panels = [main, left]
    let areas = [main.id: ScreenRect(x: 0, y: 90, width: 3440, height: 1320), left.id: left.frame]
    guard let desired = try? Planner.plan(displays: panels, mainhand: 1, workspace: 2, titleBar: 32)
    else { check(false, "reported dual-display geometry should plan"); return }
    func ax(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> ScreenRect {
        ScreenRect(x: x, y: y, width: w, height: h).topLeft(primaryHeight: 1440)
    }
    let before = ax(248, 90, 2560, 1320)
    let first = ax(-1920, 90, 2560, 1320)
    let clamp = ax(-1920, 154, 2084, 1080)
    let target = desired.frame.topLeft(primaryHeight: 1440)

    func verify(_ label: String, samples: [ScreenRect?], live: ScreenRect?, canAccept: Bool,
                rollback: WindowTrial.UndoResult, expectedWrites: Int, endsAtOriginal: Bool = false,
                restoreTakesEffect: Bool = true) {
        var queue: [() -> Void] = []
        var sampleIndex = 1
        var result: PlacementReadback?
        PlacementReadback.observe(immediate: samples[0], read: {
            defer { sampleIndex += 1 }
            return samples[sampleIndex]
        }, after: { delay, block in
            check(delay > 0, label + ": deferred read")
            queue.append(block)
        }, completion: { result = $0 })
        check(sampleIndex == 1 && queue.count == 1 && result == nil, label + ": immediate read only")
        queue.removeFirst()()
        check(sampleIndex == 2 && queue.count == 1 && result == nil, label + ": wait between delayed reads")
        queue.removeFirst()()
        guard let frames = result else { check(false, label + ": missing result"); return }
        check(sampleIndex == 3 && queue.isEmpty, label + ": bounded read count")
        if endsAtOriginal {
            check(frames.restorationResult(before: before) == .restored, "Delayed return to original confirmed")
        } else {
            check(frames.restorationResult(before: before) == .unverified, label + ": no false restore confirmation")
        }
        let plan = frames.settled.flatMap { measured in
            try? desired.readingWindow(ScreenRect.fromTopLeft(measured, primaryHeight: 1440),
                                       on: panels, workAreas: areas)
        }
        check((plan != nil) == canAccept, label + ": only a settled, covered frame is eligible")
        var current = live, writes = 0
        let outcome = frames.rollback(before: before) { trial in
            trial.undo(read: { current }, set: { frame in
                check(frame == before, label + ": restore only the original coordinates")
                writes += 1
                if restoreTakesEffect { current = frame }
                return true
            })
        }
        check(outcome == rollback && writes == expectedWrites, label + ": rollback outcome and write count")
        if writes == 0 { check(current == live, label + ": left current position intact") }
    }

    verify("Offset dual-display delayed clamp", samples: [first, clamp, clamp], live: clamp,
           canAccept: false, rollback: .changed, expectedWrites: 0)
    verify("Delayed full span", samples: [first, target, target], live: target,
           canAccept: true, rollback: .changed, expectedWrites: 0)
    verify("Transient full span", samples: [target, target, clamp], live: clamp,
           canAccept: false, rollback: .changed, expectedWrites: 0)
    verify("Still settling into target", samples: [first, first, target], live: target,
           canAccept: false, rollback: .changed, expectedWrites: 0)
    verify("Stable rejected move", samples: [first, first, first], live: first,
           canAccept: false, rollback: .restored, expectedWrites: 1)
    verify("Already restored", samples: [first, before, before], live: before,
           canAccept: false, rollback: .restored, expectedWrites: 0, endsAtOriginal: true)
    verify("Move between decision and undo", samples: [first, first, first], live: clamp,
           canAccept: false, rollback: .changed, expectedWrites: 0)
    verify("Move away and back", samples: [first, clamp, first], live: first,
           canAccept: false, rollback: .changed, expectedWrites: 0)
    verify("Missing final read", samples: [first, first, nil], live: nil,
           canAccept: false, rollback: .unverified, expectedWrites: 0)
    verify("Unreadable intermediate frame", samples: [first, nil, first], live: first,
           canAccept: false, rollback: .unverified, expectedWrites: 0)
    verify("Restore write ignored", samples: [first, first, first], live: first,
           canAccept: false, rollback: .unverified, expectedWrites: 1, restoreTakesEffect: false)
}
