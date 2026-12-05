import Foundation

struct ProbeError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

struct WorkspacePixels: Codable, Equatable {
    let x: Int, y: Int, width: Int, height: Int
}

struct SourceGeometry {
    let width: Int, height: Int
    let workspace: WorkspacePixels
    let left: Double, top: Double, scale: Double, titlePixels: Double

    // Bottom-left drawable pixels to Quartz global top-left points, sampling pixel centers.
    func point(x: Int, y: Int) throws -> CGPoint {
        guard x >= workspace.x, x < workspace.x + workspace.width,
              y >= workspace.y, y < workspace.y + workspace.height else {
            throw ProbeError("Pointer left the confirmed Workspace.")
        }
        return CGPoint(x: left + (Double(x) + 0.5) / scale,
                       y: top + (titlePixels + Double(height - y) - 0.5) / scale)
    }

    // Any pixel within the confirmed WoW canvas (Mainhand or Workspace) to Quartz global top-left points.
    func canvasPoint(x: Int, y: Int) throws -> CGPoint {
        guard x >= 0, x < width, y >= 0, y < height else {
            throw ProbeError("Pointer left the confirmed WoW canvas.")
        }
        return CGPoint(x: left + (Double(x) + 0.5) / scale,
                       y: top + (titlePixels + Double(height - y) - 0.5) / scale)
    }
}

public enum ButtonPhase: String { case down, drag, up }
public enum MouseButton: String { case left, right }

struct InputGesture {
    private(set) var last: CGPoint?
    private var number: Int64 = 0

    mutating func handle(_ phase: ButtonPhase, point: CGPoint,
                         send: (ButtonPhase, CGPoint, CGPoint?, Int64) throws -> Void) throws {
        guard (phase == .down) == (last == nil) else { throw ProbeError("Unexpected button sequence.") }
        if phase == .down { number += 1 }
        if phase == .drag, let last, last.x == point.x, last.y == point.y { return }
        try send(phase, point, last, number)
        last = phase == .up ? nil : point
    }

    mutating func cancel(release: (CGPoint, Int64) -> Void) {
        guard let point = last else { return }
        last = nil
        release(point, number)
    }
}
