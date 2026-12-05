import Foundation

protocol WorkspaceTarget: AnyObject {
    var geometry: SourceGeometry { get }
    var pid: Int32 { get }
    var windowID: UInt32 { get }
    var displayID: UInt32 { get }
    func validate() throws
    func post(_ phase: ButtonPhase, _ point: CGPoint, _ last: CGPoint?, _ number: Int64) throws
    func release(_ point: CGPoint, _ number: Int64)
}

struct Command: Decodable {
    let op: String
    var x: Int? = nil, y: Int? = nil, digest: String? = nil
}

final class NativeSession {
    var target: WorkspaceTarget?
    private var armed = false
    private var gesture = InputGesture()
    func end() {
        if let target { gesture.cancel(release: target.release) }
        target = nil
        armed = false
    }

    func receive(_ command: Command, bind: (String) throws -> WorkspaceTarget) throws -> [String:Any] {
        if command.op == "bind" {
            guard target == nil, let digest = command.digest, digest.utf8.count == 64,
                  digest.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) })
            else { throw ProbeError("Invalid pairing request.") }
            let t = try bind(digest)
            target = t
            let g = t.geometry, r = g.workspace
            return ["type":"bound", "pid":t.pid, "windowID":t.windowID, "display":t.displayID,
                    "width":g.width, "height":g.height, "workspace":[r.x,r.y,r.width,r.height]]
        }
        if command.op == "end" { end(); return ["type":"ended"] }
        guard let t = target else { throw ProbeError("Pair the game first.") }
        try t.validate()
        if command.op == "arm" { armed = true }
        else if command.op != "ping" {
            guard armed, let phase = ButtonPhase(rawValue: command.op), let x = command.x, let y = command.y
            else { throw ProbeError("Invalid Workspace gesture.") }
            try gesture.handle(phase, point: t.geometry.point(x: x, y: y), send: t.post)
        }
        return ["type":"ack", "op":command.op]
    }
}
