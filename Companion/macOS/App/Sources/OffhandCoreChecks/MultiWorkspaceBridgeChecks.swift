import Foundation
import OffhandCore

func checkMultiWorkspaceBridge() {
    func display(_ n: Int, _ name: String, _ x: Int, _ width: Int, _ height: Int) -> Display {
        var d = D(n, UInt32(n), name, Double(x), 0, Double(width), Double(height), 1)
        d.persistentID = String(format: "00000000-0000-0000-0000-%012d", n)
        return d
    }
    func area(_ d: Display, _ rect: PixelRect? = nil) -> RegionSelection {
        RegionSelection(displayID: d.persistentID!, rect: rect)
    }
    func expectFixture(_ name: String, _ plan: SpanPlan) {
        let actual = TopologyWriter.lua(plan, generatedAt: "2026-11-29T00:00:00Z")
        guard let expected = read("tests/fixtures/mac-helper/\(name).lua") else {
            check(false, "missing bridge fixture \(name)")
            return
        }
        // Git checkouts may translate the fixture's EOL, but the emitted bridge must be CRLF.
        let crlf = expected.replacingOccurrences(of: "\n", with: "\r\n")
        check(Array(actual.utf8) == Array(crlf.utf8), "\(name) matches the addon contract fixture byte for byte")
    }

    let d = [display(1, "Main", 0, 1280, 720), display(2, "Map", 1280, 640, 720),
             display(3, "Bags", 1920, 640, 720), display(4, "Chat", 2560, 640, 720)]
    let names = ["A", "B", "C"]
    let whole = MultiWorkspaceLayout(game: area(d[0]), workspaces: zip(names, d.dropFirst()).map {
        NamedWorkspace(id: $0.0, area: area($0.1))
    }, primaryWorkspace: "C")
    let monitor = display(5, "Studio \"Wide\"", 0, 2720, 960)
    func slice(_ x: Int, _ width: Int) -> RegionSelection {
        area(monitor, PixelRect(x: x, y: 120, width: width, height: 720))
    }
    let shared = MultiWorkspaceLayout(game: slice(80, 1280), workspaces: [
        NamedWorkspace(id: "A", area: slice(1360, 640)), NamedWorkspace(id: "B", area: slice(2000, 640))
    ], primaryWorkspace: "A")

    do {
        var physical = try Planner.plan(displays: d, mainhand: 1, workspace: 2, layout: .regions(whole))
        physical.profileID = "0123456789abcdef0123456789abcdef"
        physical.profileName = "Raid \"Desk\""
        let flexible = try Planner.plan(displays: [monitor], mainhand: 5, workspace: 5, layout: .regions(shared))
        expectFixture("custom-distinct", physical)
        expectFixture("custom-shared", flexible)

        func capability(_ schemas: String, _ max: String? = nil, protocolValue: String = "1",
                        minimum: String? = nil) -> AddonInstall.Status {
            var toc = "## X-Offhand-Companion-Protocol: \(protocolValue)\n## X-Offhand-Topology-Schemas: \(schemas)\n"
            if let max = max { toc += "## X-Offhand-Max-Workspaces: \(max)\n" }
            if let minimum = minimum { toc += "## X-Offhand-Companion-Min-Version: \(minimum)\n" }
            return AddonInstall.status(fromTOC: toc, coreExists: true)
        }
        let full = capability("1,2,3", "3", minimum: "2.1.2-beta.19")
        check(full.supports(physical) && full.supports(flexible), "Beta 44 capabilities admit both custom schemas")
        check(!capability("1,2", "3").supports(flexible) && !capability("1,3", "3").supports(physical),
              "each custom schema must be advertised explicitly")
        check(!capability("1,2,3").supports(physical) && capability("3").supports(flexible),
              "missing count allows up to two workspaces")
        check(!capability("2", "2").supports(physical) && !capability("3", "invalid").supports(flexible),
              "oversized layout and malformed capacity are refused")
        check(!capability("1,2,3", "3", protocolValue: "2").supports(physical),
              "unknown Companion protocol is refused")
        check(!AddonInstall.status(fromTOC: "## X-Offhand-Topology-Schemas: 3", coreExists: true).supports(flexible),
              "custom layouts require a declared protocol")
        check(!capability("3", "2", minimum: "2.1.9").supports(flexible)
              && !capability("3", "2", minimum: "broken").supports(flexible)
              && capability("3", "2", minimum: "2.1.9-beta.4").supports(flexible),
              "custom layouts compare the advertised minimum against the bridge release")
        check(TopologyWriter.luaString("name\n\0" + "2") == "\"name\\010\\0002\"",
              "control characters cannot terminate a Lua string or absorb an adjacent digit")
    } catch { check(false, "multi-workspace bridge checks failed: \(error)") }
}
