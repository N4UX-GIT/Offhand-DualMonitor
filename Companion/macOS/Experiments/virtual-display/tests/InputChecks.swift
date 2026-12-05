import Foundation

final class TestGame: WorkspaceTarget {
    let pid: Int32 = 123
    let windowID: UInt32 = 77, displayID: UInt32 = 1
    // Stacked 2x fixture. Workspace is the lower part of a window on a negative-origin screen.
    let geometry = SourceGeometry(width: 3840, height: 4256,
        workspace: WorkspacePixels(x: 0, y: 0, width: 3840, height: 2160),
        left: -1920, top: -100, scale: 2, titlePixels: 64)
    var valid = true
    var events = [String]()
    func validate() throws { if !valid { throw ProbeError("Target changed.") } }
    func post(_ phase: ButtonPhase, _ point: CGPoint, _ last: CGPoint?, _ number: Int64) throws {
        events.append("\(phase.rawValue) \(point.x) \(point.y) \(number)")
    }
    func release(_ point: CGPoint, _ number: Int64) { events.append("release \(number)") }
}

@main enum Checks {
    static func main() throws {
        let game = TestGame(), session = NativeSession()
        func command(_ op: String, _ x: Int? = nil, _ y: Int? = nil) throws {
            _ = try session.receive(Command(op: op, x: x, y: y, digest: String(repeating: "a", count: 64)),
                                    bind: { _ in game })
        }
        func rejected(_ op: String, _ x: Int? = nil, _ y: Int? = nil) {
            do { try command(op,x,y); fatalError("Unexpected acceptance: " + op) } catch {}
        }
        try command("bind"); rejected("down", 1, 1); try command("arm")
        rejected("drag", 1, 1); rejected("up", 1, 1); rejected("down", 0, 2160); rejected("down", -1, 1)
        precondition(game.events.isEmpty)
        try command("down", 0, 2159); rejected("down", 1, 1); try command("up", 0, 2159)
        try command("down", 0, 0); try command("drag", 3839, 2159); try command("drag", 3839, 2159)
        try command("up", 3839, 2159)
        precondition(game.events == ["down -1919.75 980.25 1","up -1919.75 980.25 1",
            "down -1919.75 2059.75 2","drag -0.25 980.25 2","up -0.25 980.25 2"])
        try command("down", 1, 1); game.valid = false
        rejected("drag", 100, 200); session.end(); session.end()
        precondition(game.events.count == 7 && game.events.last == "release 3")
        rejected("down", 1, 1)
        print("PASS: arming, Workspace bounds, negative origin, Retina, title bar, paired clicks and drags, stale target and one cancellation release")
    }
}
