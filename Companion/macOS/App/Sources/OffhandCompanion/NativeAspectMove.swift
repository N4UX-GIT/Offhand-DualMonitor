import Foundation
import OffhandCore

/// A manual native split may need one in-place resize. The original AX
/// frame remains the sole rollback, trial and restore destination.
enum NativeAspectMove {
    static func run(before: ScreenRect, prepared: ScreenRect?, target: ScreenRect,
                    matched: Bool, journal: TrialJournal?,
                    read: @escaping () -> ScreenRect?,
                    write: @escaping (ScreenRect) -> FrameWriteResult,
                    current: @escaping () -> Bool,
                    after: @escaping (TimeInterval, @escaping () -> Void) -> Void,
                    diagnostic: @escaping (String) -> Void,
                    finish: @escaping (PlacementReadback, FrameWriteResult, String?) -> Void) {
        func span() {
            let result: FrameWriteResult = matched ? .alreadyMatched : write(target)
            let immediate = read()
            var failure: String?
            if case .sent = result, let immediate, !immediate.matches(before) {
                do { try journal?.recordApplied(immediate) }
                catch { failure = error.localizedDescription }
            }
            PlacementReadback.observe(immediate: immediate, read: read, after: after) {
                finish($0, result, failure)
            }
        }
        guard !matched, let prepared else { span(); return }

        // Publish the intermediate intent before the first write. A failure
        // here must leave the window alone, including any intervening edit.
        do { try journal?.recordPreparation(prepared) }
        catch {
            PlacementReadback.observe(immediate: read(), read: read, after: after) {
                finish($0, .invalidValues, error.localizedDescription)
            }
            return
        }
        guard current(), read() == before else {
            PlacementReadback.observe(immediate: read(), read: read, after: after) {
                finish($0, .invalidValues, "The window changed before aspect preparation.")
            }
            return
        }
        let resize = write(prepared)
        PlacementReadback.observe(immediate: read(), read: read, after: after) { samples in
            let sizes = [samples.immediate, samples.intermediate, samples.final].map {
                $0?.description ?? "unavailable"
            }.joined(separator: " / ")
            diagnostic("Native aspect preparation (AX points): original \(before), requested \(prepared), samples \(sizes). \(resize.description)")
            guard resize.succeeded, samples.intermediate == prepared, samples.final == prepared,
                  current(), read() == prepared else {
                finish(samples, resize, "WoW did not keep the prepared window or the selection changed. The span was cancelled.")
                return
            }
            span()
        }
    }
}
