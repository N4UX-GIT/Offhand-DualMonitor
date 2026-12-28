#if DEBUG
import AppKit
import OffhandCore
import WorkspaceProjection
import XCTest
@testable import OffhandCompanion

extension ThreeMonitorProbe {
    private enum Gesture: String {
        case click, heldClick, leftDrag, rightDrag, movedAfterUp, stoppedAgain, longHold
        var right: Bool { self == .heldClick || self == .rightDrag }
        var drag: Bool { self == .leftDrag || self == .rightDrag }
    }

    @available(macOS 14, *)
    func gestureDelays(game: ProjectedGame, source: CGDirectDisplayID, client: ClientProcess) async throws {
        for role in ["Mainhand", "Workspace"] {
            let controls: [Gesture] = role == "Mainhand" ? [.movedAfterUp, .longHold] : [.stoppedAgain]
            for gesture in [Gesture.click, .heldClick, .leftDrag, .rightDrag] + controls {
                let projector = WorkspaceProjector()
                defer { projector.stop() }
                try await startProjection(projector, game: game, source: source, client: client)
                try await gestureDelay(gesture, role: role, projector: projector, game: game, client: client)
                try await pause(200)
            }
        }
    }

    // Complete hover and authorization before timing the gesture. Clicks
    // start during validation. Drags already have a button down when the
    // read starts. The client independently timestamps every receipt.
    @available(macOS 14, *)
    private func gestureDelay(_ gesture: Gesture, role: String, projector: WorkspaceProjector,
                              game: ProjectedGame, client: ClientProcess) async throws {
        // Swap the delayed operation between panels for the same gesture.
        let windowDelay = role == "Mainhand" ? !gesture.right : gesture.right
        let phase: CaptureCheck.Phase = windowDelay ? .windowInfo : .layoutRead
        let label = "\(role) \(gesture.rawValue) \(phase.rawValue)"
        let view = try XCTUnwrap(projector.projectionTargets().first { $0.role == role })
        let entry = CGPoint(x: view.imageRect.midX.rounded(), y: view.imageRect.midY.rounded())
        let expected = try XCTUnwrap(view.mapping(at: entry)).source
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
            pendingUp?.post(tap: .cghidEventTap)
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

        try await armOnPhysicalScreen(projector)
        let initial = try await client.observe()
        let count = initial.systemEvents.count
        func observe(_ receipts: Int) async throws -> ProbeReply {
            var reply = try await client.observe()
            for _ in 0..<30 where reply.systemEvents.count < count + receipts {
                reply = try await client.observe()
            }
            XCTAssertEqual(reply.pid, game.pid)
            XCTAssertEqual(reply.windowID, game.windowID)
            XCTAssertEqual(reply.frame, initial.frame)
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
            if gesture == .longHold {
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
            XCTAssertTrue(near(cursor(stillHeld), end), label)
            XCTAssertEqual(stillHeld.systemEvents.count, count + sequence.count, label)
            release()
            if gesture == .movedAfterUp {
                // Free motion still on the virtual display supersedes the return.
                expectedCursor = CGPoint(x: end.x + 80, y: end.y)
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
            XCTAssertEqual(receipt.point.x, posted.location.x - game.frame.minX, accuracy: 1, label)
            XCTAssertEqual(receipt.point.y, game.frame.maxY - posted.location.y, accuracy: 1, label)
        }
        XCTAssertEqual(projector.cursorReturnStatus, expectedStatus, label)
        XCTAssertTrue(near(cursor(after), expectedCursor), "\(label) expected \(expectedCursor), got \(cursor(after))")
        // Use the same monotonic clock in both processes. The observation
        // file can arrive late even when the gesture arrived on time.
        let times = after.systemReceiptTimes.dropFirst(count)
        XCTAssertEqual(times.count, sequence.count, label)
        let offsets = times.map { (Int64($0) - Int64(deadline)) / 1_000_000 }
        for time in held ? times.dropLast() : times {
            XCTAssertLessThan(time, deadline, "\(label) late receipt \(offsets) ms")
        }
        if held { XCTAssertGreaterThan(try XCTUnwrap(times.last), deadline, label) }
        XCTAssertEqual(after.pressedButtons, 0)
        XCTAssertEqual(NSEvent.pressedMouseButtons, 0)
        XCTAssertFalse(projector.running || projector.ready || projector.inputEnabled || projector.cursorBridgeActive)
        XCTAssertFalse(projector.verifyingWindow)
        XCTAssertEqual(projector.viewOnlyEntries, 0)
        XCTAssertEqual(projector.freshRecoveries, 0)
        XCTAssertEqual(denials, 1)
        XCTAssertEqual(withdrawals, 1)
        XCTAssertNil(projector.validatedCoverage(pid: game.pid))
        print("GESTURE-PROBE \(label) return=\(projector.cursorReturnStatus) events=\(received.map(\.type)) relativeMs=\(offsets) maskAtStop=\(stopped.pressedButtons) afterUp=\(after.pressedButtons) cursor=\(cursor(after)) onSource=\(game.displayFrame.contains(cursor(after))) \(projector.validationSummary)")
    }
}
#endif
