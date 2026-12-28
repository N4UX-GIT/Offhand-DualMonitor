#if DEBUG
import AppKit
import OffhandCore
import WorkspaceProjection
import XCTest
@testable import OffhandCompanion

extension ThreeMonitorProbe {
    private enum Gesture: String {
        case click, heldClick, leftDrag, rightDrag, movedAfterUp, stoppedAgain, longHold
        case restartClick, restartDrag, removeOutput, removeSource, removeUnverified, removeThenMove
        var right: Bool { self == .heldClick || self == .rightDrag || self == .restartClick || self == .removeSource }
        var drag: Bool { self == .leftDrag || self == .rightDrag || self == .restartDrag || self == .removeOutput }
        var restarts: Bool { self == .restartClick || self == .restartDrag }
        var losesOutput: Bool { self == .removeOutput || self == .removeUnverified || self == .removeThenMove }
        var removesDisplay: Bool { losesOutput || self == .removeSource }
    }

    @available(macOS 14, *)
    func gestureDelays(_ suite: GestureSuite, game: ProjectedGame, source: CGDirectDisplayID,
                       client: ClientProcess) async throws {
        let trials: [(String, [Gesture])]
        switch suite {
        case .validation:
            try await verifyMotionBetweenPolls(game: game, source: source, client: client)
            let common: [Gesture] = [.click, .heldClick, .leftDrag, .rightDrag]
            trials = [("Mainhand", common + [.movedAfterUp, .longHold]), ("Workspace", common + [.stoppedAgain])]
        case .restart: trials = [("Mainhand", [.restartClick]), ("Workspace", [.restartDrag])]
        case .removeOutput: trials = [("Workspace", [.removeOutput])]
        case .removeUnverified: trials = [("Mainhand", [.removeUnverified])]
        case .removeThenMove: trials = [("Workspace", [.removeThenMove])]
        case .removeSource: trials = [("Mainhand", [.removeSource])]
        }
        for (role, gestures) in trials {
            for gesture in gestures {
                let projector = WorkspaceProjector()
                defer { projector.stop() }
                try await startProjection(projector, game: game, source: source, client: client)
                try await gestureDelay(gesture, role: role, projector: projector, game: game,
                                       source: source, client: client)
                try await pause(200)
            }
        }
    }

    // Exercise the actual two polls without depending on when WindowServer
    // delivers an HID move relative to the 25 ms timer. A warp changes only
    // position, so button state and mouse event counts need not change.
    private func verifyMotionBetweenPolls(game: ProjectedGame, source: CGDirectDisplayID,
                                          client: ClientProcess) async throws {
        guard NSEvent.pressedMouseButtons == 0 else { throw ProjectionError("Mouse already pressed") }
        let saved = try XCTUnwrap(CGEvent(source: nil)?.location)
        defer { _ = CGWarpMouseCursorPosition(saved) }
        let primary = CGDisplayBounds(CGMainDisplayID())
        let entry = CGPoint(x: primary.midX, y: primary.midY)
        let start = CGPoint(x: game.frame.midX, y: game.frame.midY)
        let moved = CGPoint(x: start.x + 50, y: start.y)
        XCTAssertEqual(CGWarpMouseCursorPosition(start), .success)
        var pending = try XCTUnwrap(DeferredCursorReturn(entry: entry, sourceID: source, sourceFrame: game.displayFrame))
        XCTAssertEqual(pending.poll(), .waiting)
        XCTAssertEqual(CGWarpMouseCursorPosition(moved), .success)
        XCTAssertEqual(pending.poll(), .cancelled)
        let observed = try await client.observe()
        XCTAssertEqual(observed.cursor.x, moved.x, accuracy: 1)
        XCTAssertEqual(Screens.primaryHeight - observed.cursor.y, moved.y, accuracy: 1)
        print("RETURN-PROBE movement between release samples preserved")
    }

    // Complete hover and authorization before timing the gesture. Clicks
    // start during validation. Drags already have a button down when the
    // read starts. The client independently timestamps every receipt.
    @available(macOS 14, *)
    private func gestureDelay(_ gesture: Gesture, role: String, projector: WorkspaceProjector,
                              game: ProjectedGame, source: CGDirectDisplayID, client: ClientProcess) async throws {
        // Swap the delayed operation between panels for the same gesture.
        let windowDelay = role == "Mainhand" ? !gesture.right : gesture.right
        let phase: CaptureCheck.Phase = windowDelay ? .windowInfo : .layoutRead
        let label = "\(role) \(gesture.rawValue) \(phase.rawValue)"
        let view = try XCTUnwrap(projector.projectionTargets().first { $0.role == role })
        let entry = CGPoint(x: view.imageRect.midX.rounded(), y: view.imageRect.midY.rounded())
        let expected = try XCTUnwrap(view.mapping(at: entry)).source
        var remainingPanel: CGDirectDisplayID?
        if gesture.removesDisplay {
            let other = try XCTUnwrap(projector.projectionTargets().first { $0.role != role })
            let center = CGPoint(x: other.imageRect.midX, y: other.imageRect.midY)
            let id = try XCTUnwrap(Screens.read().first { CGDisplayBounds($0.id).contains(center) }?.id)
            XCTAssertNotEqual(id, source)
            XCTAssertFalse(CGDisplayBounds(id).contains(entry))
            // Native runner panels are virtual. Verify they fail the actual
            // hardware check before substituting just the eligible ID set.
            let monitors = Screens.read()
            let actual = CursorMonitor.physicalIDs(Set(monitors.map(\.id)))
            XCTAssertFalse(actual.contains(id) || actual.contains(source))
            if gesture == .removeOutput {
                let roles = projector.diagnosticRoles(nativeSource: source)
                let departing = try XCTUnwrap(monitors.first { CGDisplayBounds($0.id).contains(entry) })
                XCTAssertFalse(actual.contains(departing.id))
                XCTAssertEqual(roles[id], [other.role])
                XCTAssertEqual(roles[departing.id], [role])
                var diagnostics = MonitorDiagnostics()
                let lines = diagnostics.capture(displays: monitors, roles: roles)
                for line in lines { print("MONITOR-PROBE \(line)") }
                XCTAssertEqual(lines.filter { $0.contains("hardware=") }.count, monitors.count)
                for name in [role, other.role, "native-source"] {
                    let line = try XCTUnwrap(lines.first { $0.contains("projection=\(name) ") })
                    XCTAssertFalse(line.contains("hardware=serial-match") || line.contains("hardware=model-only")
                                   || line.contains("hardware=built-in"))
                }
                for uuid in monitors.compactMap(\.persistentID) {
                    XCTAssertFalse(lines.joined().contains(uuid))
                }
            }
            projector.fixturePhysicalIDs = gesture == .removeUnverified ? [] : [id]
            remainingPanel = id
        }
        let saved = try XCTUnwrap(CGEvent(source: nil)?.location)
        guard NSEvent.pressedMouseButtons == 0 else { throw ProjectionError("Mouse already pressed") }
        let hid = try XCTUnwrap(CGEventSource(stateID: .hidSystemState))
        hid.localEventsSuppressionInterval = 0
        let button: CGMouseButton = gesture.right ? .right : .left
        let mask = gesture.right ? 2 : 1
        let gate = DispatchGroup()
        let entered = DispatchSemaphore(value: 0), finished = DispatchSemaphore(value: 0)
        var pendingUp: CGEvent?
        var blocked = false
        defer {
            if let pendingUp {
                if let current = CGEvent(source: nil)?.location { pendingUp.location = current }
                pendingUp.post(tap: .cghidEventTap)
            }
            if blocked { gate.leave() }
            if NSEvent.pressedMouseButtons == 0 { _ = CGWarpMouseCursorPosition(saved) }
        }

        func event(_ type: CGEventType, at point: CGPoint) throws -> CGEvent {
            try XCTUnwrap(CGEvent(mouseEventSource: hid, mouseType: type, mouseCursorPosition: point,
                                  mouseButton: type == .mouseMoved ? .left : button))
        }
        func cursor(_ reply: ProbeReply) -> CGPoint {
            CGPoint(x: reply.cursor.x, y: Screens.primaryHeight - reply.cursor.y)
        }
        func near(_ a: CGPoint, _ b: CGPoint) -> Bool { abs(a.x - b.x) <= 1 && abs(a.y - b.y) <= 1 }
        func waitFor(_ signal: DispatchSemaphore) async throws {
            for _ in 0..<200 {
                if signal.wait(timeout: .now()) == .success { return }
                try await pause(10)
            }
            throw ProjectionError("\(label) worker signal missing. \(projector.diagnosticDetail)")
        }

        var withdrawals = 0, denials = 0
        projector.withdrawCoverage = { withdrawals += 1 }
        func delay() async throws -> UInt64 {
            gate.enter()
            blocked = true
            projector.delayProbeSignals = (entered, finished)
            projector.delayNextPhase = phase
            projector.delayNextLookup = gate
            projector.requestCoverage { result in
                XCTAssertNil(result, label)
                denials += 1
            }
            for _ in 0..<150 where projector.running && projector.delayNextLookup != nil {
                if projector.startCheckForProbe() { break }
                try await pause(10)
            }
            try await waitFor(entered)
            let deadline = try XCTUnwrap(projector.deadlineForProbe)
            guard projector.inputEnabled, projector.cagedForProbe, DispatchTime.now() < deadline else {
                throw ProjectionError("\(label) validation expired before gesture")
            }
            return deadline.uptimeNanoseconds
        }

        // A cold stream can present before its first window check finishes.
        // Require a real, successful idle check for this client before arming.
        // Do not retry an enable or consume the deliberate delay above.
        var checkedPID: pid_t?
        projector.requestCoverage { checkedPID = $0?.pid ?? -1 }
        for _ in 0..<160 where checkedPID == nil && projector.running { try await pause(25) }
        guard checkedPID == game.pid, !projector.inputEnabled, withdrawals == 0 else {
            throw ProjectionError("\(label) no clean initial window check. \(projector.diagnosticDetail)")
        }
        try await armOnPhysicalScreen(projector)
        let initial = try await client.observe()
        let count = initial.systemEvents.count
        var removed: CGDirectDisplayID?
        func observe(_ receipts: Int) async throws -> ProbeReply {
            var reply = try await client.observe()
            for _ in 0..<30 where reply.systemEvents.count < count + receipts {
                reply = try await client.observe()
            }
            XCTAssertEqual(reply.pid, game.pid)
            XCTAssertEqual(reply.windowID, game.windowID)
            if removed == nil { XCTAssertEqual(reply.frame, initial.frame) }
            XCTAssertTrue(reply.replayEvents.isEmpty)
            return reply
        }

        let move = try event(.mouseMoved, at: entry)
        move.setIntegerValueField(.mouseEventDeltaX, value: 1)
        move.post(tap: .cghidEventTap)
        var hover = try await client.observe()
        for _ in 0..<20 where !near(cursor(hover), expected) { hover = try await client.observe() }
        let start = cursor(hover)
        try game.authorizeInput()
        var deadline: UInt64 = 0
        if !gesture.drag { deadline = try await delay() }
        guard let current = CGEvent(source: nil)?.location, near(current, start),
              hover.pid == game.pid, hover.windowID == game.windowID, hover.pressedButtons == 0,
              NSEvent.pressedMouseButtons == 0, projector.inputEnabled, projector.cagedForProbe,
              view.sourceRect.contains(start), near(start, expected) else {
            throw ProjectionError("\(label) unsafe start \(start), expected \(expected). \(projector.diagnosticDetail)")
        }

        let down = try event(gesture.right ? .rightMouseDown : .leftMouseDown, at: start)
        let up = try event(gesture.right ? .rightMouseUp : .leftMouseUp, at: start)
        var sequence = [down]
        var end = start
        pendingUp = up
        down.post(tap: .cghidEventTap)
        let pressed = try await observe(1)
        guard pressed.pressedButtons == mask, NSEvent.pressedMouseButtons == mask,
              pressed.systemEvents.dropFirst(count).map(\.type) == [down.type.rawValue] else {
            throw ProjectionError("\(label) expected down mask=\(mask), got \(pressed.pressedButtons) runner=\(NSEvent.pressedMouseButtons) receipts=\(pressed.systemEvents.dropFirst(count))")
        }
        if gesture.drag {
            deadline = try await delay()
            end = CGPoint(x: start.x + 53, y: start.y + 29)
            guard projector.inputEnabled, projector.cagedForProbe, view.sourceRect.contains(end),
                  NSEvent.pressedMouseButtons == mask else { throw ProjectionError("\(label) unsafe drag") }
            let drag = try event(gesture.right ? .rightMouseDragged : .leftMouseDragged, at: end)
            drag.setIntegerValueField(.mouseEventDeltaX, value: 53)
            drag.setIntegerValueField(.mouseEventDeltaY, value: 29)
            up.location = end
            sequence.append(drag)
            drag.post(tap: .cghidEventTap)
            let dragged = try await observe(2)
            XCTAssertTrue(near(cursor(dragged), end), "\(label) \(cursor(dragged))")
            XCTAssertEqual(dragged.pressedButtons, mask)
        }
        func release() {
            up.timestamp = DispatchTime.now().uptimeNanoseconds
            up.post(tap: .cghidEventTap)
            pendingUp = nil
            sequence.append(up)
        }
        let preDeadlineCount = sequence.count
        let held = gesture != .click
        if !held {
            release()
            let clicked = try await observe(2)
            XCTAssertEqual(clicked.pressedButtons, 0)
        }
        for _ in 0..<160 where projector.running { try await pause(25) }
        let stopped = try await observe(sequence.count)
        XCTAssertEqual(stopped.systemEvents.dropFirst(count).map(\.type), sequence.map { $0.type.rawValue }, label)
        XCTAssertEqual(stopped.pressedButtons, held ? mask : 0, label)
        XCTAssertTrue(near(cursor(stopped), held ? end : entry), "\(label) stopped at \(cursor(stopped))")
        XCTAssertTrue(projector.status.contains("too long"), projector.diagnosticDetail)
        XCTAssertTrue(projector.validationSummary.contains("expiredDuring=\(phase.rawValue)"), projector.validationSummary)
        var expectedCursor = entry
        var expectedStatus = held ? "returned" : "none"
        if held {
            XCTAssertEqual(projector.cursorReturnStatus, "waiting", label)
            // Give the return task multiple chances to run with a held button.
            try await pause(125)
            if gesture.restarts || gesture.removesDisplay {
                guard !projector.running, !projector.inputEnabled, !projector.cursorBridgeActive,
                      projector.cursorReturnStatus == "waiting", NSEvent.pressedMouseButtons == mask else {
                    throw ProjectionError("\(label) no pending return before transition")
                }
                XCTAssertNil(projector.validatedCoverage(pid: game.pid))
            }
            if gesture.restarts {
                // Same projector and client, new capture, no explicit Stop or Enable.
                try await startProjection(projector, game: game, source: source, client: client)
                XCTAssertEqual(projector.cursorReturnStatus, "none")
                XCTAssertFalse(projector.inputEnabled || projector.cagedForProbe)
                expectedStatus = "none"
                expectedCursor = end
                if gesture == .restartDrag {
                    // Motion from the still-held old drag is not a new hover.
                    let continued = CGPoint(x: end.x + 13, y: end.y + 7)
                    guard NSEvent.pressedMouseButtons == mask, view.sourceRect.contains(continued),
                          let position = CGEvent(source: nil)?.location, near(position, end) else {
                        throw ProjectionError("\(label) unsafe drag continuation")
                    }
                    let drag = try event(.leftMouseDragged, at: continued)
                    drag.setIntegerValueField(.mouseEventDeltaX, value: 13)
                    drag.setIntegerValueField(.mouseEventDeltaY, value: 7)
                    sequence.append(drag)
                    drag.post(tap: .cghidEventTap)
                    expectedCursor = continued
                }
            } else if gesture.removesDisplay {
                let output = try XCTUnwrap(projector.nonSourceScreens(excluding: source).compactMap {
                    ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
                }.first { CGDisplayBounds($0).contains(entry) })
                let id = gesture.losesOutput ? output : source
                let survivor = id == source ? output : source
                let before = Set(Screens.read().map(\.id))
                try await removeFixtureDisplay(id)
                removed = id
                XCTAssertEqual(Set(Screens.read().map(\.id)), before.subtracting([id]))
                XCTAssertNotEqual(CGDisplayIsActive(survivor), 0)
                XCTAssertEqual(projector.cursorReturnStatus, "waiting", label)
                expectedStatus = "cancelled"
            } else if gesture == .longHold {
                try await pause(5100)
                expectedCursor = end
                expectedStatus = "expired"
            } else if gesture == .stoppedAgain {
                projector.stop()
                expectedCursor = end
                expectedStatus = "cancelled"
            }
            let stillHeld = try await observe(sequence.count)
            XCTAssertEqual(stillHeld.pressedButtons, mask, label)
            XCTAssertEqual(stillHeld.systemEvents.dropFirst(count).map(\.type), sequence.map { $0.type.rawValue }, label)
            if let removed {
                // WindowServer can relocate both the cursor and the window.
                // Send up where the cursor actually is, never at a vanished point.
                expectedCursor = cursor(stillHeld)
                XCTAssertFalse(VirtualSourceController.stillListed(removed))
                XCTAssertTrue(NSScreen.screens.contains { screen in
                    screen.frame.contains(stillHeld.cursor)
                }, "\(label) no surviving display at \(expectedCursor)")
                print("REMOVAL-PROBE \(label) id=\(removed) held=\(end) relocated=\(expectedCursor) frame=\(initial.frame) -> \(stillHeld.frame)")
            } else {
                let intended = gesture.restarts ? expectedCursor : end
                XCTAssertTrue(near(cursor(stillHeld), intended), "\(label) expected \(intended), got \(cursor(stillHeld))")
            }
            if gesture.restarts || gesture.removesDisplay {
                let live = try XCTUnwrap(CGEvent(source: nil)?.location)
                XCTAssertTrue(near(live, cursor(stillHeld)), label)
                up.location = live
            }
            if gesture.losesOutput {
                let panel = try XCTUnwrap(remainingPanel)
                let destination = CGDisplayBounds(panel)
                XCTAssertTrue(CGDisplayBounds(source).contains(cursor(stillHeld)), "\(label) source must still own cursor")
                XCTAssertFalse(destination.contains(cursor(stillHeld)), "\(label) early warp")
                if gesture == .removeOutput {
                    expectedStatus = "fallback"
                    expectedCursor = CGPoint(x: destination.midX, y: destination.midY)
                }
                print("FALLBACK-PROBE \(label) liveSource=\(CGDisplayBounds(source)) panel=\(panel) bounds=\(destination) held=\(cursor(stillHeld))")
            }
            release()
            if gesture == .movedAfterUp || gesture == .removeThenMove {
                // Free motion still on the virtual display supersedes the return.
                expectedCursor = CGPoint(x: up.location.x + 80, y: up.location.y)
                XCTAssertTrue(CGDisplayBounds(source).contains(expectedCursor))
                expectedStatus = "cancelled"
                let motion = try event(.mouseMoved, at: expectedCursor)
                motion.setIntegerValueField(.mouseEventDeltaX, value: 80)
                motion.post(tap: .cghidEventTap)
            }
        }
        gate.leave()
        blocked = false
        try await waitFor(finished)
        try await pause(250)
        let after = try await observe(sequence.count)
        let received = after.systemEvents.dropFirst(count)
        XCTAssertEqual(received.map(\.type), sequence.map { $0.type.rawValue }, label)
        for (receipt, posted) in zip(received, sequence) {
            if removed != nil && posted === up {
                // The original window-local origin may no longer exist.
                let location = try XCTUnwrap(after.systemLocations.last)
                XCTAssertTrue(near(location, posted.location), "\(label) up at \(location), expected \(posted.location)")
            } else {
                XCTAssertEqual(receipt.point.x, posted.location.x - game.frame.minX, accuracy: 1, label)
                XCTAssertEqual(receipt.point.y, game.frame.maxY - posted.location.y, accuracy: 1, label)
            }
        }
        if gesture == .removeOutput {
            XCTAssertFalse(CGDisplayBounds(source).contains(cursor(after)))
            XCTAssertTrue(CGDisplayBounds(try XCTUnwrap(remainingPanel)).contains(cursor(after)))
            try await pause(150)
            let settled = try await observe(sequence.count)
            XCTAssertTrue(near(cursor(settled), expectedCursor), label)
            XCTAssertEqual(settled.systemEvents.count, count + sequence.count)
        }
        XCTAssertEqual(projector.cursorReturnStatus, expectedStatus, label)
        XCTAssertTrue(near(cursor(after), expectedCursor), "\(label) expected \(expectedCursor), got \(cursor(after))")
        // Use the same monotonic clock in both processes. The observation
        // file can arrive late even when the gesture arrived on time.
        let times = after.systemReceiptTimes.dropFirst(count)
        XCTAssertEqual(times.count, sequence.count, label)
        let offsets = times.map { (Int64($0) - Int64(deadline)) / 1_000_000 }
        let beforeCount = held ? preDeadlineCount : sequence.count
        for time in times.prefix(beforeCount) {
            XCTAssertLessThan(time, deadline, "\(label) late receipt \(offsets) ms")
        }
        for time in times.dropFirst(beforeCount) { XCTAssertGreaterThan(time, deadline, label) }
        XCTAssertEqual(after.pressedButtons, 0)
        XCTAssertEqual(NSEvent.pressedMouseButtons, 0)
        XCTAssertFalse(projector.inputEnabled || projector.cagedForProbe)
        XCTAssertEqual(projector.running, gesture.restarts)
        XCTAssertEqual(projector.ready, gesture.restarts)
        XCTAssertEqual(projector.cursorBridgeActive, gesture.restarts)
        XCTAssertFalse(projector.verifyingWindow)
        XCTAssertEqual(projector.viewOnlyEntries, 0)
        XCTAssertEqual(projector.freshRecoveries, 0)
        XCTAssertEqual(denials, 1)
        XCTAssertEqual(withdrawals, 1)
        if gesture.restarts {
            // Drain the old reader, then demand a new measurement and verify
            // that the replacement stream needs a fresh explicit input enable.
            var measured = false
            projector.requestCoverage { measured = $0?.pid == game.pid }
            for _ in 0..<120 where !measured { try await pause(25) }
            XCTAssertTrue(measured, projector.diagnosticDetail)
            XCTAssertFalse(projector.inputEnabled)
            XCTAssertEqual(projector.cursorReturnStatus, "none")
            let settled = try await observe(sequence.count)
            XCTAssertTrue(near(cursor(settled), expectedCursor), label)
            XCTAssertEqual(settled.systemEvents.count, count + sequence.count, label)
            // Free movement after up should still escape the hidden source
            // even though the replacement projection has input disabled.
            let next = CGPoint(x: expectedCursor.x + 1, y: expectedCursor.y)
            let drift = try event(.mouseMoved, at: next)
            drift.setIntegerValueField(.mouseEventDeltaX, value: 1)
            drift.post(tap: .cghidEventTap)
            var escaped = try await observe(sequence.count)
            for _ in 0..<20 where game.displayFrame.contains(cursor(escaped)) {
                escaped = try await observe(sequence.count)
            }
            XCTAssertFalse(game.displayFrame.contains(cursor(escaped)), label)
            XCTAssertEqual(escaped.systemEvents.count, count + sequence.count, label)
            XCTAssertFalse(projector.inputEnabled || projector.cagedForProbe)
            print("RESTART-PROBE \(label) atRelease=\(cursor(settled)) freeMotion=\(cursor(escaped))")
            try await armOnPhysicalScreen(projector)
            projector.disarm()
        } else {
            XCTAssertNil(projector.validatedCoverage(pid: game.pid))
        }
        print("GESTURE-PROBE \(label) return=\(projector.cursorReturnStatus) events=\(received.map(\.type)) relativeMs=\(offsets) maskAtStop=\(stopped.pressedButtons) afterUp=\(after.pressedButtons) cursor=\(cursor(after)) onSource=\(removed != source && CGDisplayBounds(source).contains(cursor(after))) \(projector.validationSummary)")
    }
}
#endif
