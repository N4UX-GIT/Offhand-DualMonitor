import ApplicationServices
import OffhandCore

enum FrameWriteResult {
    case alreadyMatched, invalidValues
    case sent(position: AXError, size: AXError, finalPosition: AXError)

    var succeeded: Bool {
        switch self {
        case .alreadyMatched: return true
        case .invalidValues: return false
        case let .sent(position, size, finalPosition):
            return position == .success && size == .success && finalPosition == .success
        }
    }

    var description: String {
        switch self {
        case .alreadyMatched: return "AX writes skipped because the window already matched."
        case .invalidValues: return "AX writes skipped because the requested values could not be prepared."
        case let .sent(position, size, finalPosition):
            func code(_ error: AXError) -> String { error == .success ? "success" : "error \(error.rawValue)" }
            return "AX initial position \(code(position)), size \(code(size)), final position \(code(finalPosition))."
        }
    }
}

/// Capture the original readback before undoing the move. Current diagnostics can be
/// copied after rollback, after a client restart, or with a different display selection.
struct WindowPlacementReport {
    let capturedAt: String
    let action: String
    let pid: Int32
    let clientFolder: String
    let plan: SpanPlan
    let primaryHeight: Double
    let workAreas: [UInt32: ScreenRect]
    let before: ScreenRect
    let write: FrameWriteResult
    let readings: PlacementReadback

    func failureLines(reason: String, rollback: WindowTrial.UndoResult, afterRollback: ScreenRect?) -> [String] {
        // Use the primary height from the attempt for all of its AX-to-Cocoa conversions.
        func bounds(_ ax: ScreenRect?) -> String {
            ax.map { "\(ScreenRect.fromTopLeft($0, primaryHeight: primaryHeight)) pt" } ?? "unavailable"
        }
        var lines = [
            "Last failed window placement at \(capturedAt), \(action), \(clientFolder), PID \(pid).",
            "Attempted layout \(plan.layout.topologyMode), Mainhand on display \(plan.mainhand.number). Frames use desktop points from the attempt's primary display bottom-left.",
            "Initial window \(bounds(before)), requested \(plan.frame) pt.",
            write.description,
            "Post-move samples (immediate / intermediate / final): \(bounds(readings.immediate)) / \(bounds(readings.intermediate)) / \(bounds(readings.final)).",
            "Readback before rollback \(bounds(readings.final)).",
        ]
        let desktop = readings.final.map { ScreenRect.fromTopLeft($0, primaryHeight: primaryHeight) }
        for display in plan.selectedDisplays {
            let label = "Display \(display.number) (\(display.name)) work area"
            guard let work = workAreas[display.id] else { lines.append("\(label) unavailable."); continue }
            var line = "\(label) \(work) pt."
            if let desktop, let expected = plan.frame.intersection(work) {
                let covered = expected.intersection(desktop)
                if covered?.matches(expected) == true {
                    line += " Requested area covered."
                } else {
                    line += " Requested \(expected) pt, covered \(covered.map { "\($0) pt" } ?? "none")."
                }
            }
            lines.append(line)
        }
        if let desktop, desktop.intersection(plan.frame).map({ desktop.matches($0) }) != true {
            lines.append("The observed window extended outside the requested bounds.")
        }
        lines.append("Placement failed. \(reason)")
        switch rollback {
        case .restored: lines.append("Rollback verified the original window. Readback after rollback \(bounds(afterRollback)).")
        case .changed: lines.append("Rollback preserved a changed window or display arrangement. Readback after rollback \(bounds(afterRollback)).")
        case .unverified: lines.append("Rollback could not verify the original window. Readback after rollback \(bounds(afterRollback)).")
        }
        return lines
    }
}
