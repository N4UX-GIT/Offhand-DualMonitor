import Foundation
import XCTest
@testable import OffhandCompanion

final class WatchdogReaderTests: XCTestCase {
    @MainActor
    func testNonBlockingSingleFlightAndInvalidation() async throws {
        let reader = WatchdogReader()
        let gate = DispatchSemaphore(value: 0)
        let entered = expectation(description: "Worker started")
        XCTAssertTrue(reader.submit(read: {
            XCTAssertFalse(Thread.isMainThread)
            entered.fulfill()
            _ = gate.wait(timeout: .now() + 2)
            return 1
        }) { _ in XCTFail("Obsolete layout delivered a result") })
        await fulfillment(of: [entered], timeout: 1)
        XCTAssertTrue(reader.busy)
        XCTAssertFalse(reader.submit(read: { 2 }) { _ in XCTFail("Duplicate work") })
        XCTAssertEqual(reader.skipped, 1)
        reader.invalidate()
        gate.signal()
        for _ in 0..<100 where reader.busy { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertFalse(reader.busy)
        let delivered = expectation(description: "Fresh check delivered")
        XCTAssertTrue(reader.submit(read: { 3 }) { result in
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
        reader.submit(timeout: 0.1, read: {
            _ = gate.wait(timeout: .now() + 2)
            return true
        }) { result in
            count += 1
            guard case .failure(let error) = result else { XCTFail("Accepted stale result"); return }
            XCTAssertTrue(error.localizedDescription.contains("too long"))
            expired.fulfill()
        }
        await fulfillment(of: [expired], timeout: 1)
        gate.signal()
        try await Task.sleep(nanoseconds: 150_000_000)
        XCTAssertEqual(count, 1)
    }
}
