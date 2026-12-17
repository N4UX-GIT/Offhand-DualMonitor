import Foundation
import XCTest
@testable import OffhandCompanion

final class WatchdogReaderTests: XCTestCase {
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

    private static func holdMainQueue() { Thread.sleep(forTimeInterval: 0.4) }

    @MainActor
    func testCompletedReadExpiresOnBlockedMainQueue() async throws {
        let reader = WatchdogReader()
        let done = expectation(description: "Main queue deadline recorded")
        let read = DispatchSemaphore(value: 0)
        reader.submit(timeout: 0.25, read: { trace in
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
