import AppKit
import ApplicationServices
import OffhandCore
import XCTest
@testable import OffhandCompanion

extension NativeGameFixture {
    /// Use the real three-monitor desktop and WindowServer. Only the game's
    /// response to a requested frame and the AX writes are simulated.
    func checkAspectPlacement(upperID: UInt32, sourceID: UInt32) async throws {
        let displays = Screens.read()
        let upper = try XCTUnwrap(displays.first { $0.id == upperID })
        let source = try XCTUnwrap(displays.first { $0.id == sourceID })
        let height = Screens.primaryHeight
        let runnerWork = try XCTUnwrap(Screens.visibleFrame(of: sourceID))
        // Replay the reported full work area separately from the runner's
        // own menu bar. WindowServer must still confirm every real frame.
        let work = source.frame
        let plan = try Planner.plan(displays: displays, mainhand: source.number,
                                    workspace: source.number, titleBar: 28, layout: .split(gameOnLeft: false))
        let target = plan.frame.topLeft(primaryHeight: height)
        XCTAssertEqual(target.x, -4443)
        let reportedStart = ScreenRect(x: upper.frame.x, y: upper.frame.y + 151, width: 2560, height: 777)
            .topLeft(primaryHeight: height)
        var inset = source.frame
        inset.height -= 31
        XCTAssertNil(plan.nativeAspectPreparation(beforeAX: reportedStart, primaryHeight: height,
            displays: displays, workArea: inset, sourceID: sourceID))
        if runnerWork != work {
            XCTAssertNil(plan.nativeAspectPreparation(beforeAX: reportedStart, primaryHeight: height,
                displays: displays, workArea: runnerWork, sourceID: sourceID))
        }
        print("ASPECT-PROBE runnerWork=\(runnerWork) replayWork=\(work) menuInsetSkipped=true")
        func read() -> ScreenRect {
            let r = window.frame
            return ScreenRect(x: r.minX, y: r.minY, width: r.width, height: r.height).topLeft(primaryHeight: height)
        }
        func set(_ ax: ScreenRect) -> Bool {
            let r = ScreenRect.fromTopLeft(ax, primaryHeight: height)
            window.setFrame(CGRect(x: r.x, y: r.y, width: r.width, height: r.height), display: true)
            return read() == ax
        }
        func prepare(_ before: ScreenRect) -> ScreenRect? {
            plan.nativeAspectPreparation(beforeAX: before, primaryHeight: height, displays: displays,
                                         workArea: work, sourceID: sourceID)
        }
        enum Scenario { case direct, keep, undo, reject, refused, interrupted, moved }
        for (scenario, h, expectedWidth) in [(Scenario.direct, 749, 3834), (.direct, 750, 3829),
                                             (.keep, 777, 3840), (.undo, 777, 3840),
                                             (.reject, 777, 3691), (.refused, 777, 2560),
                                             (.interrupted, 777, 2560), (.moved, 777, 2560)] {
            let original = ScreenRect(x: upper.frame.x, y: upper.frame.y + (h == 777 ? 151 : 165),
                                      width: 2560, height: Double(h)).topLeft(primaryHeight: height)
            XCTAssertTrue(set(original))
            let before = try await settledFrame()
            XCTAssertEqual(before, original)
            let prepared = prepare(before)
            var trimmed = before
            trimmed.height = 748
            XCTAssertEqual(prepared, h == 777 ? trimmed : nil)

            let session = UUID().uuidString
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(session)
            defer { try? FileManager.default.removeItem(at: directory) }
            let id = UInt32(window.windowNumber)
            var journal: TrialJournal? = try TrialJournal(directory: directory)
            try journal?.begin(InterruptedWindowTrial(session: session, installPath: directory.path, windowID: id,
                                                      displays: displays, before: original, target: target))
            var writes: [ScreenRect] = []
            var changed = trimmed
            changed.y += 12
            let result: (PlacementReadback, FrameWriteResult, String?) = await withCheckedContinuation { done in
                NativeAspectMove.run(before: original, prepared: prepared, target: target, matched: false,
                    journal: journal, read: read, write: { requested in
                        writes.append(requested)
                        var response = requested
                        if requested == target {
                            // Preserve the aspect of the current drawable, except
                            // for the negative control ignoring the preparation.
                            let start = scenario == .reject ? original : read()
                            response.width = floor(start.width * (target.height - 28) / (start.height - 28))
                        } else if scenario == .refused {
                            return .sent(position: .success, size: .cannotComplete, finalPosition: .success)
                        }
                        XCTAssertTrue(set(response))
                        return .sent(position: .success, size: .success, finalPosition: .success)
                    }, current: {
                        let actual = read()
                        let owner = WindowIdentity.visibleID(ownerPID: ProcessInfo.processInfo.processIdentifier, frame: actual)
                        return owner == id && Screens.read() == displays
                    }, after: { delay, sample in
                        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                            if scenario == .moved && read() == trimmed { XCTAssertTrue(set(changed)) }
                            if scenario == .interrupted {
                                // Stop at the first asynchronous boundary. Reopen
                                // the on-disk trial below without sending the span.
                                PlacementReadback.observe(immediate: read(), read: read, after: { _, f in f() }) {
                                    done.resume(returning: ($0, .invalidValues, "interrupted"))
                                }
                            } else { sample() }
                        }
                    }, diagnostic: { print("ASPECT-PROBE \($0)") },
                    finish: { done.resume(returning: ($0, $1, $2)) })
            }
            let actual = try await settledFrame()
            XCTAssertEqual(actual.width, Double(expectedWidth))
            XCTAssertEqual(result.0.settled, actual)
            let file = directory.appendingPathComponent("CompanionTopology.lua")
            let placeholder = Data(TopologyWriter.inert.utf8)
            try placeholder.write(to: file)
            switch scenario {
            case .interrupted:
                XCTAssertEqual(writes, [trimmed])
                journal = nil
                let reopened = try TrialJournal(directory: directory)
                let record = try XCTUnwrap(reopened.pending())
                XCTAssertEqual(record.resolve(session: session, installPath: directory.path, windowID: id,
                                              displays: displays, read: read, set: set), .restored)
                try reopened.clear()
            case .moved, .refused:
                XCTAssertNotNil(result.2)
                XCTAssertEqual(writes, [trimmed])
                let rollback = result.0.rollback(before: before) { $0.undo(read: read, set: set) }
                XCTAssertEqual(rollback, scenario == .moved ? .changed : .restored)
            case .direct, .keep, .undo, .reject:
                XCTAssertTrue(result.1.succeeded)
                XCTAssertNil(result.2)
                XCTAssertEqual(writes, prepared == nil ? [target] : [trimmed, target])
                let record = try XCTUnwrap(journal?.pending())
                XCTAssertEqual(record.before, original)
                XCTAssertEqual(record.target, actual)
                XCTAssertFalse(record.matchesRecoveryFrame(trimmed))
                let desktop = ScreenRect.fromTopLeft(actual, primaryHeight: height)
                let measure = {
                    try plan.readingWindow(desktop, on: displays, workAreas: [sourceID: work], nativeSourceID: sourceID)
                }
                if scenario == .reject {
                    XCTAssertThrowsError(try measure())
                    XCTAssertEqual(result.0.rollback(before: original) { $0.undo(read: read, set: set) }, .restored)
                } else {
                    let layout = try measure()
                    XCTAssertEqual(layout.physicalWidth, expectedWidth)
                    XCTAssertEqual(layout.physicalHeight, 1080)
                    let trial = WindowTrial(before: original, applied: actual, started: Date())
                    XCTAssertTrue(trial.canKeep(current: read(), now: Date()))
                    if scenario == .keep {
                        let defaults = try XCTUnwrap(UserDefaults(suiteName: session))
                        defer { defaults.removePersistentDomain(forName: session) }
                        let bridge = ManagedTopology(file: file, defaults: defaults)
                        let access = ManagedTopology.Access(session: session, launchedAt: Date(), sessions: [session])
                        let lua = TopologyWriter.lua(layout, generatedAt: TopologyWriter.timestamp())
                        try bridge.write(lua, replacing: bridge.snapshot(), as: access) { text in
                            try Data(text.utf8).write(to: file, options: .atomic)
                        }
                        XCTAssertTrue(try bridge.ownsCurrent(Data(lua.utf8), as: access))
                        try journal?.clear()
                        XCTAssertTrue(set(original))
                        let restored = try await settledFrame()
                        XCTAssertTrue(WindowRestore.verified(settled: restored, targetAX: original,
                            targetDisplayCocoa: upper.frame, primaryHeight: height, exact: true))
                        XCTAssertEqual(try bridge.restore(as: access), .restored)
                    } else {
                        XCTAssertEqual(trial.undo(read: read, set: set), .restored)
                    }
                }
            }
            let end = try await settledFrame()
            XCTAssertEqual(end, scenario == .moved ? changed : original)
            XCTAssertEqual(try Data(contentsOf: file), placeholder)
            print("ASPECT-PROBE scenario=\(scenario) before=\(original) observed=\(actual) end=\(end) writes=\(writes.count)")
        }
    }
}
