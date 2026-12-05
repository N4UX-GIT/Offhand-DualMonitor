import Foundation

extension Display {
    /// AppKit headroom uses 1.0 as the standard white level. Current and potential are separate readings.
    public static func colorDiagnostics(current: Double, potential: Double, colorSpace: String?) -> String {
        func headroom(_ value: Double) -> String {
            value.isFinite && value >= 1 ? "\(value)x" : "unavailable"
        }
        let name = colorSpace?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return "AppKit EDR headroom current \(headroom(current)), potential \(headroom(potential)), screen color space "
            + (name.isEmpty ? "unavailable" : name)
    }
}

extension SpanPlan {
    public var pixelSummary: String {
        let total = physicalWidth * physicalHeight
        let gameArea = game.width * game.height
        let workspaces = regions.isEmpty ? [workspaceRect] : regions.map(\.rect)
        let unused = total - workspaces.reduce(gameArea) { $0 + $1.width * $1.height }
        var text = "Planned canvas: \(physicalWidth) x \(physicalHeight) = \(total) pixels."
        if gameArea > 0 {
            text += String(format: " %.2fx Mainhand area.", Double(total) / Double(gameArea))
        }
        if unused > 0 { text += " Canvas outside assigned regions: \(unused) pixels." }
        return text
    }

    public func windowComparison(frame observed: ScreenRect, displays: [Display]) -> String? {
        guard observed.isUsable, observed.height > titleBar else { return nil }
        var content = observed
        content.height -= titleBar
        let currentScale = Planner.windowScale(displays, frame: content)
        let width = Geometry.roundInt(content.width * currentScale)
        let height = Geometry.roundInt(content.height * currentScale)
        guard width > 0, height > 0 else { return nil }
        let delta = physicalWidth * physicalHeight - width * height
        return "Estimated current drawable area: \(width) x \(height) px. Planned change: \(delta) pixels."
    }

    public func diagnosticLines(observedFrame: ScreenRect?, project: (ScreenRect) throws -> SpanPlan) -> [String] {
        var lines = ["Requested WoW window \(frame) pt", pixelSummary]
        var projected = self
        var basis = "requested window"
        if let observedFrame = observedFrame {
            if observedFrame.isUsable {
                let edges = [observedFrame.x - frame.x, frame.top - observedFrame.top,
                             frame.right - observedFrame.right, observedFrame.y - frame.y]
                let pixels = edges.map { String(Geometry.roundInt(max(0, $0) * scale)) }
                lines.append("Distance short of planned edges (left/top/right/bottom): \(pixels.joined(separator: "/")) px at planned scale.")
            }
            do {
                projected = try project(observedFrame)
                basis = "observed window"
            } catch {
                lines.append("Observed window cannot fit the selection. \(error.localizedDescription)")
            }
        }
        lines.append("Projected regions from the \(basis), in pixels from the canvas’s bottom-left.")
        return lines + projected.regionDiagnostics
    }

    /// A projection from the window frame in desktop points to the addon's bottom-left canvas pixels.
    private var regionDiagnostics: [String] {
        var lines = [
            "Layout mode \(layout.topologyMode), schema \(schema)",
            "Estimated drawable canvas \(physicalWidth) x \(physicalHeight) px at \(Geometry.format(scale))x, title bar \(Geometry.format(titleBar)) pt",
            "Mainhand on display \(mainhand.number), \(TopologyWriter.rectFields(game))",
        ]
        if regions.isEmpty {
            lines.append("Workspace on display \(workspace.number), \(TopologyWriter.rectFields(workspaceRect))")
        } else {
            for region in regions {
                let primary = region.id == primaryWorkspace ? " (primary)" : ""
                lines.append("Workspace \(region.id)\(primary) on display \(region.display.number), \(TopologyWriter.rectFields(region.rect))")
            }
        }
        return lines
    }
}
