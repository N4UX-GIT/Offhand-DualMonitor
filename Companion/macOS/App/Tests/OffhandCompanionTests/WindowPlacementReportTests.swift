import ApplicationServices
import OffhandCore
import XCTest
@testable import OffhandCompanion

final class WindowPlacementReportTests: XCTestCase {
    func testReportedHorizontalLayoutAndDistinctRollbackMeasurements() throws {
        let left = Display(number: 1, id: 1, name: "Ultrawide",
                           frame: ScreenRect(x: 0, y: 0, width: 2560, height: 1080), scale: 1, isPrimary: true)
        let right = Display(number: 2, id: 2, name: "External",
                            frame: ScreenRect(x: 2560, y: 0, width: 1920, height: 1080), scale: 1, isPrimary: false)
        let displays = [left, right]
        let plan = try Planner.plan(displays: displays, mainhand: 2, workspace: 1, titleBar: 32)
        let work = [left.id: left.frame, right.id: right.frame]
        let laterSample = ScreenRect(x: 429, y: 60, width: 1701, height: 960)
        XCTAssertEqual(plan.frame, ScreenRect(x: 0, y: 0, width: 4480, height: 1080))
        XCTAssertEqual(plan.physicalHeight, 1048)
        XCTAssertEqual(try plan.readingWindow(plan.frame, on: displays, workAreas: work).game.width, 1920)
        XCTAssertThrowsError(try plan.readingWindow(laterSample, on: displays, workAreas: work)) {
            XCTAssertEqual($0 as? PlanError, .windowCoverage)
        }

        // The report only supplied a later window sample. Model an immediate
        // one-display clamp separately so the test detects either frame overwriting the other.
        let measured = left.frame.topLeft(primaryHeight: 1080)
        var readback: PlacementReadback?
        PlacementReadback.observe(immediate: plan.frame.topLeft(primaryHeight: 1080), read: { measured },
                                  after: { _, sample in sample() }, completion: { readback = $0 })
        let attempt = WindowPlacementReport(capturedAt: "2000-01-01T00:00:00Z", action: "Test WoW Span",
            pid: 123, clientFolder: "_forever_", plan: plan, primaryHeight: 1080, workAreas: work,
            before: laterSample.topLeft(primaryHeight: 1080), write: .sent(position: .success, size: .success, finalPosition: .success),
            readings: try XCTUnwrap(readback))
        let report = attempt.failureLines(reason: PlanError.windowCoverage.localizedDescription, rollback: .changed,
                                         afterRollback: laterSample.topLeft(primaryHeight: 1080))
        XCTAssertTrue(report.contains { $0.contains("PID 123") && $0.contains("Test WoW Span") })
        XCTAssertTrue(report.contains { $0.contains("Initial window 429,60 1701x960 pt, requested 0,0 4480x1080 pt") })
        XCTAssertTrue(report.contains("Post-move samples (immediate / intermediate / final): 0,0 4480x1080 pt / 0,0 2560x1080 pt / 0,0 2560x1080 pt."))
        XCTAssertTrue(report.contains("Readback before rollback 0,0 2560x1080 pt."))
        XCTAssertTrue(report.contains { $0.hasPrefix("Display 2") && $0.contains("covered none") })
        XCTAssertTrue(report.contains { $0.hasPrefix("Display 1") && $0.contains("Requested area covered.") })
        XCTAssertTrue(report.contains { $0.contains("after rollback 429,60 1701x960 pt") })
    }

    func testSetterResultsPreserveIndividualAccessibilityErrors() {
        let refused = FrameWriteResult.sent(position: .success, size: .cannotComplete, finalPosition: .success)
        XCTAssertFalse(refused.succeeded)
        XCTAssertTrue(refused.description.contains("size error \(AXError.cannotComplete.rawValue)"))
        XCTAssertTrue(refused.description.contains("final position success"))
        XCTAssertTrue(FrameWriteResult.alreadyMatched.succeeded)
        XCTAssertFalse(FrameWriteResult.invalidValues.succeeded)
    }
}
