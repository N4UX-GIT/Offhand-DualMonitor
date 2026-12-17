import XCTest
import OffhandCore
@testable import OffhandCompanion

final class PassiveWindowPollTests: XCTestCase {
    @MainActor
    func testSlowReadDoesNotBlockOrQueueAndLateResultsExpire() async throws {
        let poll = PassiveWindowPoll()
        let sample = PassiveWindowSample(frame: ScreenRect(x: 0, y: 0, width: 3829, height: 1108),
                                         titled: true, standard: true)
        let expired = expectation(description: "Late result discarded")
        poll.start(read: {
            XCTAssertFalse(Thread.isMainThread)
            Thread.sleep(forTimeInterval: 1.6)
            return sample
        }) { value in
            XCTAssertNil(value)
            expired.fulfill()
        }
        poll.start(read: { XCTFail("Overlapping read"); return nil }) { _ in XCTFail("Duplicate completion") }
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertTrue(poll.busy)
        XCTAssertEqual(poll.skipped, 1)
        await fulfillment(of: [expired], timeout: 5)
        XCTAssertEqual(poll.expired, 1)
        XCTAssertGreaterThanOrEqual(poll.peak, 1.5)

        poll.start(read: { sample }) { _ in XCTFail("Invalidated sample delivered") }
        poll.invalidate()
        for _ in 0..<100 where poll.busy { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertFalse(poll.busy)
        let fresh = expectation(description: "Next poll succeeds")
        poll.start(read: { sample }) { value in
            XCTAssertEqual(value?.frame, sample.frame)
            fresh.fulfill()
        }
        await fulfillment(of: [fresh], timeout: 3)
    }
}
