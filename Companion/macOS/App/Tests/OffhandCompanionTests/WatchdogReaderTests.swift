import Foundation
import CryptoKit
@testable import WorkspaceProjection
import XCTest
@testable import OffhandCompanion

final class WatchdogReaderTests: XCTestCase {
    @MainActor
    func testIdleInputRequiresStableBridgeAndNoButtons() {
        func sample(_ revision: UInt64? = 5, buttons: Int = 0, downs: [UInt32] = [10, 2, 1],
                    changed: UInt64 = 100, dragging: Bool = false) -> WorkspaceProjector.InputSnapshot? {
            WorkspaceProjector.InputSnapshot(changedAt: changed, enabled: true, dragging: dragging,
                bridgeRevision: revision, buttons: buttons, buttonDowns: downs)
        }
        let idle = sample()
        XCTAssertNotNil(idle)
        XCTAssertEqual(idle, sample())
        XCTAssertNil(sample(nil), "No active uncaged tap")
        XCTAssertNil(sample(dragging: true))
        for button in [1, 2, 4, 8] { XCTAssertNil(sample(buttons: button)) }
        XCTAssertNotEqual(idle, sample(6), "Cursor entered and exited or tap disabled")
        XCTAssertNotEqual(idle, sample(changed: 101), "Input was toggled")
        for downs: [UInt32] in [[11, 2, 1], [10, 3, 1], [10, 2, 2]] {
            XCTAssertNotEqual(idle, sample(downs: downs), "Complete click during the read")
        }
    }

    func testDeadlineAttributionSurvivesDelayedMainQueue() throws {
        let base = DispatchTime.now()
        let sequence: [(String, DispatchTime)] = [
            ("workerQueue", base), ("process", base + 0.02), ("windowInfo", base + 0.04),
            ("layout", base + 0.75), ("mainQueue", base + 0.85)
        ]
        for (limit, expected) in [(0.01, "workerQueue"), (0.03, "process"), (0.5, "windowInfo"),
                                  (0.80, "layout"), (1.0, "mainQueue")] {
            let report = WatchdogTrace.describe(sequence, deadline: base + limit, now: base + 1.40)
            XCTAssertEqual(report.atDeadline, expected)
            XCTAssertEqual(report.elapsed, 1400, accuracy: 0.01)
            XCTAssertEqual(try XCTUnwrap(report.phases.last?.1), 550, accuracy: 0.01)
        }
        XCTAssertNil(WatchdogTrace.describe(sequence, deadline: base + 2, now: base + 1.4).atDeadline)
    }

    private final class ReadCount: @unchecked Sendable {
        // Only accessed from the serial watchdog queue.
        var value = 0
    }

    @MainActor
    func testWindowDelayRequiresANewRead() async throws {
        let reader = WatchdogReader()
        let done = expectation(description: "Fresh validation")
        let gate = DispatchSemaphore(value: 0)
        let calls = ReadCount()
        var notices = 0
        reader.submit(timeout: 0.25, onWindowDelay: { report in
            notices += 1
            XCTAssertEqual(report.atDeadline, "windowInfo")
            XCTAssertTrue(reader.busy)
            gate.signal()
            return true
        }, read: { trace in
            calls.value += 1
            trace.enter(.windowInfo)
            if calls.value == 1 { _ = gate.wait(timeout: .now() + 2) }
            return calls.value
        }) { result in
            XCTAssertEqual(try? result.get(), 2)
            XCTAssertEqual(notices, 1)
            done.fulfill()
        }
        await fulfillment(of: [done], timeout: 3)
    }

    @MainActor
    func testDelayCannotHideMismatchOrRefreshForever() async throws {
        for scenario in ["lateMismatch", "movedOnRetry", "hung", "layout"] {
            let reader = WatchdogReader()
            let done = expectation(description: scenario)
            let gate = DispatchSemaphore(value: 0)
            let calls = ReadCount()
            var notices = 0
            reader.submit(timeout: 0.25, onWindowDelay: { _ in
                notices += 1
                if scenario != "hung" { gate.signal() }
                return true
            }, read: { trace -> Bool in
                calls.value += 1
                trace.enter(scenario == "layout" ? .layout : .windowMatch)
                if calls.value == 1 { _ = gate.wait(timeout: .now() + 3) }
                if scenario == "lateMismatch" || (scenario == "movedOnRetry" && calls.value == 2) {
                    throw ProjectionError("Window moved")
                }
                return true
            }) { result in
                if case .failure(let error) = result {
                    let mismatch = scenario == "movedOnRetry" || scenario == "lateMismatch"
                    XCTAssertEqual(error.localizedDescription.contains("Window moved"), mismatch)
                    if scenario == "hung" { XCTAssertGreaterThanOrEqual(reader.lastReport?.elapsed ?? 0, 740) }
                } else { XCTFail("Accepted \(scenario)") }
                XCTAssertEqual(notices, scenario == "layout" ? 0 : 1)
                gate.signal()
                done.fulfill()
            }
            await fulfillment(of: [done], timeout: 4)
        }
    }

    @MainActor
    func testInvalidationDuringWaitCannotStartRetry() async throws {
        let reader = WatchdogReader()
        let gate = DispatchSemaphore(value: 0)
        let delayed = expectation(description: "Awaiting window")
        let calls = ReadCount()
        reader.submit(timeout: 0.25, onWindowDelay: { _ in
            delayed.fulfill()
            return true
        }, read: { trace in
            calls.value += 1
            XCTAssertEqual(calls.value, 1)
            trace.enter(.windowInfo)
            _ = gate.wait(timeout: .now() + 2)
            return true
        }) { _ in XCTFail("Closed session received a result") }
        await fulfillment(of: [delayed], timeout: 2)
        reader.invalidate()
        gate.signal()
        for _ in 0..<100 where reader.busy { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertFalse(reader.busy)
    }

    func testLayoutDigestCompatibility() {
        let inputs = [Data(), Data("return {}\n".utf8), Data(UInt8.min...UInt8.max), Data(repeating: 0xFA, count: 131072)]
        for data in inputs {
            let original = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            XCTAssertEqual(layoutDigest(data), original)
        }
    }

    func testLayoutDigestCost() {
        let sample = Data(repeating: 0x5A, count: 4096)
        func elapsed(_ digest: (Data) -> String) -> (Double, String) {
            let started = ProcessInfo.processInfo.systemUptime
            var value = ""
            for _ in 0..<250 { value = digest(sample) }
            return ((ProcessInfo.processInfo.systemUptime - started) * 1000, value)
        }
        let previous: (Data) -> String = { SHA256.hash(data: $0).map { String(format: "%02x", $0) }.joined() }
        let a = elapsed(previous), b = elapsed(layoutDigest)
        let c = elapsed(layoutDigest), d = elapsed(previous)
        XCTAssertEqual(a.1, b.1)
        XCTAssertEqual(c.1, d.1)
        print("DIGEST-PROBE 500 x 4096 bytes previousMs=\(a.0 + d.0) currentMs=\(b.0 + c.0)")
    }

    @MainActor
    func testViewOnlyDeadlineAndFreshFailure() async throws {
        for scenario in ["hung", "retryExpired", "digestChanged", "armDuringRead"] {
            let reader = WatchdogReader()
            let done = expectation(description: scenario)
            let calls = ReadCount()
            let gate = DispatchSemaphore(value: 0)
            var notices = 0
            let start = ProcessInfo.processInfo.systemUptime
            reader.submit(timeout: 0.2, extendedRecovery: true, onWindowDelay: { _ in
                notices += 1
                if scenario != "hung" { gate.signal() }
                return scenario != "armDuringRead"
            }, read: { trace -> Int in
                calls.value += 1
                trace.enter(.layoutDigest)
                if calls.value == 1 || scenario == "retryExpired" {
                    _ = gate.wait(timeout: .now() + 2)
                }
                if calls.value == 2 && scenario == "digestChanged" { throw ProjectionError("digest changed") }
                return calls.value
            }) { result in
                guard case .failure(let error) = result else { XCTFail("Accepted \(scenario)"); return }
                XCTAssertEqual(error.localizedDescription.contains("digest changed"), scenario == "digestChanged")
                XCTAssertEqual(notices, 1)
                let elapsed = ProcessInfo.processInfo.systemUptime - start
                if scenario == "hung" { XCTAssertGreaterThanOrEqual(elapsed, 0.99) }
                if scenario == "retryExpired" {
                    XCTAssertNotNil(reader.delayedRead)
                    XCTAssertGreaterThanOrEqual(elapsed, 0.39)
                }
                gate.signal()
                done.fulfill()
            }
            await fulfillment(of: [done], timeout: 3)
        }
    }

    @MainActor
    func testLateMainDeliveryRequiresFreshValidation() async throws {
        let reader = WatchdogReader()
        let done = expectation(description: "Discard delayed validation")
        let calls = ReadCount()
        let started = DispatchSemaphore(value: 0)
        reader.submit(timeout: 0.2, extendedRecovery: true, onWindowDelay: { report in
            XCTAssertEqual(report.atDeadline, "windowInfo")
            return true
        }, read: { trace in
            calls.value += 1
            trace.enter(.windowInfo)
            if calls.value == 1 {
                started.signal()
                Thread.sleep(forTimeInterval: 0.28)
            }
            return calls.value
        }) { result in
            XCTAssertEqual(try? result.get(), 2)
            XCTAssertGreaterThanOrEqual(reader.delayedRead?.elapsed ?? 0, 600)
            done.fulfill()
        }
        XCTAssertEqual(started.wait(timeout: .now() + 1), .success)
        Self.holdMainQueue()
        Self.holdMainQueue()
        await fulfillment(of: [done], timeout: 3)
    }

    private static func holdMainQueue() { Thread.sleep(forTimeInterval: 0.4) }

    @MainActor
    func testViewOnlyCompletedReadIsDiscardedOnBlockedMainQueue() async throws {
        let reader = WatchdogReader()
        let done = expectation(description: "Rechecked after delayed main delivery")
        let read = DispatchSemaphore(value: 0)
        let calls = ReadCount()
        var notices = 0
        reader.submit(timeout: 0.25, extendedRecovery: true, onWindowDelay: { report in
            XCTAssertEqual(report.atDeadline, "mainQueue")
            notices += 1
            return true
        }, read: { trace in
            calls.value += 1
            trace.enter(.layoutClose)
            if calls.value == 1 { read.signal() }
            return calls.value
        }) { result in
            XCTAssertEqual(try? result.get(), 2)
            XCTAssertEqual(notices, 1)
            XCTAssertEqual(reader.delayedRead?.atDeadline, "mainQueue")
            print("DELAY-PROBE discarded late reply, fresh read \(reader.delayedRead?.summary ?? "missing")")
            done.fulfill()
        }
        XCTAssertEqual(read.wait(timeout: .now() + 1), .success)
        Self.holdMainQueue()
        await fulfillment(of: [done], timeout: 2)
    }

    @MainActor
    func testCompletedReadExpiresOnBlockedMainQueue() async throws {
        let reader = WatchdogReader()
        let done = expectation(description: "Main queue deadline recorded")
        let read = DispatchSemaphore(value: 0)
        reader.submit(timeout: 0.25, onWindowDelay: { _ in
            XCTFail("Interactive projection must not extend main delivery time")
            return false
        }, read: { trace in
            trace.enter(.layout)
            read.signal()
            return true
        }) { result in
            guard case .failure = result else { XCTFail("Accepted a late reply"); return }
            XCTAssertEqual(reader.lastReport?.atDeadline, "mainQueue")
            print("TIMEOUT-PROBE \(reader.lastReport?.summary ?? "missing")")
            done.fulfill()
        }
        XCTAssertEqual(read.wait(timeout: .now() + 1), .success)
        Self.holdMainQueue()
        await fulfillment(of: [done], timeout: 2)
    }

    @MainActor
    func testNonBlockingSingleFlightAndInvalidation() async throws {
        let reader = WatchdogReader()
        let gate = DispatchSemaphore(value: 0)
        let entered = expectation(description: "Worker started")
        XCTAssertTrue(reader.submit(read: { _ in
            XCTAssertFalse(Thread.isMainThread)
            entered.fulfill()
            _ = gate.wait(timeout: .now() + 2)
            return 1
        }) { _ in XCTFail("Obsolete layout delivered a result") })
        await fulfillment(of: [entered], timeout: 1)
        XCTAssertTrue(reader.busy)
        XCTAssertFalse(reader.submit(read: { _ in 2 }) { _ in XCTFail("Duplicate work") })
        XCTAssertEqual(reader.skipped, 1)
        reader.invalidate()
        gate.signal()
        for _ in 0..<100 where reader.busy { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertFalse(reader.busy)
        let delivered = expectation(description: "Fresh check delivered")
        XCTAssertTrue(reader.submit(read: { _ in 3 }) { result in
            XCTAssertTrue(Thread.isMainThread)
            XCTAssertEqual(try? result.get(), 3)
            delivered.fulfill()
        })
        await fulfillment(of: [delivered], timeout: 2)
    }

    @MainActor
    func testTimeoutFailsClosedAndIgnoresLateSuccess() async throws {
        let reader = WatchdogReader()
        let expired = expectation(description: "Read timed out")
        let gate = DispatchSemaphore(value: 0)
        var count = 0
        reader.submit(timeout: 0.1, read: { trace in
            trace.enter(.windowInfo)
            _ = gate.wait(timeout: .now() + 2)
            return true
        }) { result in
            count += 1
            guard case .failure(let error) = result else { XCTFail("Accepted stale result"); return }
            XCTAssertTrue(error.localizedDescription.contains("too long"))
            XCTAssertEqual(reader.lastReport?.atDeadline, "windowInfo")
            print("TIMEOUT-PROBE \(reader.lastReport?.summary ?? "missing")")
            expired.fulfill()
        }
        await fulfillment(of: [expired], timeout: 1)
        gate.signal()
        try await Task.sleep(nanoseconds: 150_000_000)
        XCTAssertEqual(count, 1)
    }
}
