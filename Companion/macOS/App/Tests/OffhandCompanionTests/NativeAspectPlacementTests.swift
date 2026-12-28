import AppKit
import ApplicationServices
import OffhandCore
import XCTest
@testable import WorkspaceProjection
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
        let reportedStart = ScreenRect(x: upper.frame.x - 11, y: upper.frame.y + 196, width: 2560, height: 777)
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
        enum Scenario { case direct, keep, undo, timeout, reject, refused, interrupted, moved }
        for (scenario, h, expectedWidth) in [(Scenario.direct, 749, 3834), (.direct, 750, 3829),
                                             (.direct, 777, 3840), (.keep, 777, 3840), (.undo, 777, 3840), (.timeout, 777, 3840),
                                             (.reject, 777, 3691), (.refused, 777, 2560),
                                             (.interrupted, 777, 2560), (.moved, 777, 2560)] {
            let centered = ScreenRect(x: upper.frame.x, y: upper.frame.y + (h == 777 ? 151 : 165),
                                      width: 2560, height: Double(h)).topLeft(primaryHeight: height)
            let original = scenario == .direct ? centered : reportedStart
            let desktopStart = ScreenRect.fromTopLeft(original, primaryHeight: height)
            XCTAssertEqual(desktopStart.nativeStartDisplay(in: displays), upper)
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
            case .direct, .keep, .undo, .timeout, .reject:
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
                    var trial = WindowTrial(before: original, applied: actual, started: Date())
                    var keep = false
                    if scenario != .direct {
                        guard #available(macOS 14, *) else { throw ProjectionError("Preview requires macOS 14") }
                        let expected: SpanPreview.Decision = scenario == .keep ? .keep : scenario == .undo ? .undo : .expired
                        let (clock, decision) = try await exercisePreview(layout, frames: trial, action: expected, file: file)
                        trial = clock
                        XCTAssertEqual(decision, expected)
                        XCTAssertEqual(read(), actual)
                        XCTAssertEqual(try Data(contentsOf: file), placeholder)
                        keep = decision == .keep
                    }
                    XCTAssertEqual(trial.canKeep(current: read(), now: Date()), scenario != .timeout)
                    if keep {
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
                        guard #available(macOS 15, *) else { throw ProjectionError("Fixture capture requires macOS 15") }
                        try await project(layout, previewHandoff: true)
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

    @available(macOS 15, *)
    func checkSideProjection(source: UInt32, expected: [String: UInt32], preview: Bool) async throws {
        let displays = Screens.read()
        let d = try XCTUnwrap(displays.first { $0.id == source })
        let plan = try Planner.plan(displays: displays, mainhand: d.number, workspace: d.number,
                                    titleBar: 28, layout: .split(gameOnLeft: false))
        let initial = window.frame
        defer { window.setFrame(initial, display: true) }
        let before = try await settledFrame()
        window.setFrame(CGRect(x: d.frame.x, y: d.frame.y, width: d.frame.width, height: d.frame.height), display: true)
        let applied = try await settledFrame()
        XCTAssertEqual(applied, d.frame.topLeft(primaryHeight: Screens.primaryHeight))
        if preview {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: file) }
            try Data(TopologyWriter.inert.utf8).write(to: file)
            let frames = WindowTrial(before: before, applied: applied, started: Date())
            let (_, decision) = try await exercisePreview(plan, frames: frames, action: .keep, file: file,
                                                          expectedScreens: expected)
            XCTAssertEqual(decision, .keep)
        }
        try await project(plan, previewHandoff: true, expectedScreens: expected)
    }

    @available(macOS 14, *)
    private func exercisePreview(_ plan: SpanPlan, frames: WindowTrial, action: SpanPreview.Decision, file: URL,
                                 expectedScreens: [String: UInt32]? = nil)
        async throws -> (WindowTrial, SpanPreview.Decision) {
        let preview = SpanPreview(frames: frames)
        defer { preview.stop() }
        let projector = WorkspaceProjector()
        var clock: WindowTrial?
        var results: [SpanPreview.Decision] = []
        let start = ProcessInfo.processInfo.systemUptime
        preview.start(plan: plan, pid: ProcessInfo.processInfo.processIdentifier, windowID: CGWindowID(window.windowNumber),
                      projector: projector, onReady: { clock = $0 }, onDecision: { results.append($0) })
        XCTAssertFalse(preview.visible)
        while clock == nil && results.isEmpty && ProcessInfo.processInfo.systemUptime - start < 10 {
            try await Task.sleep(nanoseconds: 30_000_000)
        }
        let renewed = try XCTUnwrap(clock, "No preview. Decisions \(results)")
        XCTAssertEqual(renewed.before, frames.before)
        XCTAssertEqual(renewed.applied, frames.applied)
        XCTAssertGreaterThan(renewed.remaining(now: Date()), 18)
        XCTAssertTrue(preview.visible)
        XCTAssertFalse(projector.running || projector.inputEnabled)
        XCTAssertEqual(try Data(contentsOf: file), Data(TopologyWriter.inert.utf8))
        func panel(_ title: String) throws -> NSWindow {
            let panel = try XCTUnwrap(NSApp.windows.first { $0.title == title && $0.isVisible })
            let screen = try XCTUnwrap(panel.screen)
            let number = try XCTUnwrap(screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)
            XCTAssertNotEqual(number.uint32Value, plan.mainhand.id)
            return panel
        }
        let controls = try panel("Offhand · Test WoW Span")
        let stack = try XCTUnwrap(controls.contentView as? NSStackView)
        stack.layoutSubtreeIfNeeded()
        let buttons = try XCTUnwrap(stack.arrangedSubviews.last as? NSStackView)
        let actions = buttons.arrangedSubviews.compactMap { $0 as? NSButton }
        XCTAssertEqual(actions.map(\.title), ["Undo Span", "Keep Span"])
        for (role, rect) in [("Mainhand", plan.game), ("Workspace", plan.workspaceRect)] {
            let output = try panel("Offhand Preview · " + role)
            let screen = try XCTUnwrap(output.screen)
            if let expectedScreens {
                XCTAssertEqual(ProjectionSides.displayID(screen), expectedScreens[role])
                print("SIDES-PROBE preview \(role) x=\(screen.frame.minX)")
            } else {
                XCTAssertEqual(WorkspaceProjector.screenIdentifier(screen), UserDefaults.standard.string(forKey: "projection.\(role).screen"))
            }
            let view = try XCTUnwrap(output.contentView as? ProjectionView)
            XCTAssertNil(view.projector)
            XCTAssertEqual(view.surface.pixels, CGRect(x: rect.x, y: rect.y, width: rect.width, height: rect.height))
            XCTAssertTrue(view.layer?.sublayers?.contains(where: { $0.contents != nil }) == true)
        }
        if action == .expired {
            while results.isEmpty && ProcessInfo.processInfo.systemUptime - start < 33 {
                try await Task.sleep(nanoseconds: 100_000_000)
            }
            XCTAssertEqual(renewed.remaining(now: Date()), 0)
        } else {
            let name = action == .keep ? "Keep Span" : "Undo Span"
            let button = try XCTUnwrap(actions.first { $0.title == name })
            XCTAssertTrue(button.isEnabled && button.bounds.width > 0)
            button.performClick(nil)
        }
        XCTAssertEqual(results, [action])
        XCTAssertFalse(preview.visible)
        XCTAssertFalse(NSApp.windows.contains { $0.isVisible && ($0 === controls || $0.title.hasPrefix("Offhand Preview")) })
        let elapsed = Date().timeIntervalSince(renewed.expires.addingTimeInterval(-20))
        print("PREVIEW-PROBE action=\(action) visibleSeconds=\(elapsed) twoCrops=true controlsOffSource=true input=false placeholder=true")
        return (renewed, try XCTUnwrap(results.first))
    }
}
