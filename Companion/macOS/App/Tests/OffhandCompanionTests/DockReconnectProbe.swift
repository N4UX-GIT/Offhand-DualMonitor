import AppKit
import XCTest
@testable import OffhandCompanion

/// The runner's primary stays connected. The dock owns an upper screen and
/// two equal lower screens. The WoW source has its own lifecycle.
@available(macOS 15, *)
extension ThreeMonitorProbe {
    private enum Cycle: String { case sameMonitors, newIdentities, sourceRetained }

    func runDockReconnect() async throws {
        let host = Set(Screens.read().map(\.id))
        let online = try XCTUnwrap(VirtualSourceController.onlineIDs())
        let primary = CGMainDisplayID()
        let defaults = UserDefaults.standard
        let preference = ProjectionSides.defaultsKey
        let screenKeys = ["projection.Mainhand.screen", "projection.Workspace.screen"]
        let previousPreferences = screenKeys.map { defaults.string(forKey: $0) }
        let previousChoice = defaults.data(forKey: preference)

        // Check the complete desktop twice, including screens outside the test.
        // Per-ID queries can still answer for a recently disconnected display.
        @MainActor func settled(_ attached: [UInt32]) async throws {
            let expected = Set(attached)
            guard expected.count == attached.count, expected.isDisjoint(with: online.union(host)) else {
                throw ProjectionError("Dock display identity collision")
            }
            var matches = 0
            for _ in 0..<50 {
                try await pause(100)
                if CGMainDisplayID() == primary, Set(Screens.read().map(\.id)) == host.union(expected),
                   VirtualSourceController.onlineIDs() == online.union(expected) {
                    matches += 1
                    if matches == 2 { return }
                } else { matches = 0 }
            }
            throw ProjectionError("AppKit and Quartz did not settle on dock IDs \(attached)")
        }

        try await withDisplays { initial in
            var ids = initial  // upper, left, right, source
            try await settled(ids)
            try await arrange(ids, left: -603)
            let settings = WorkspaceProjector()
            defaults.set(true, forKey: "projection.borderless")
            let saved = try [ids[2], ids[1]].map { id in
                try XCTUnwrap(Screens.read().first(where: { $0.id == id })?.persistentID)
            }
            for (key, value) in zip(screenKeys, saved) { defaults.set(value, forKey: key) }
            settings.setOutputSide(.right, source: ids[3], allowed: {})
            XCTAssertEqual(settings.outputSides?.mainhand, .right, settings.status)

            // Keep one game window on the host between spans. Closed NSWindows
            // can remain listed at their old bounds, so give this client its own
            // home frame distinct from the other registration test's window.
            let fixture = NativeGameFixture(home: CGRect(x: 120, y: 120, width: 800, height: 450))
            defer { fixture.window.close() }
            let gameID = fixture.window.windowNumber
            // The primary can change resolution while undocked. Verify the
            // visible window and containment on each new desktop. Compare
            // exact bounds only across a span on the same desktop.
            @MainActor func hostFrame() async throws -> CGRect {
                let frame = try await fixture.settledFrame()
                let bounds = CGRect(x: frame.x, y: frame.y, width: frame.width, height: frame.height)
                XCTAssertEqual(fixture.window.windowNumber, gameID)
                XCTAssertTrue(CGDisplayBounds(primary).contains(bounds))
                return bounds
            }

            @MainActor func verify(_ side: ProjectionSides.Side, preview: Bool) async throws {
                let main = side == .right ? ids[2] : ids[1]
                let work = side == .right ? ids[1] : ids[2]
                let source = ids[3]
                // Verify both the surviving controller and a new one loading preferences.
                for projector in [settings, WorkspaceProjector()] {
                    XCTAssertEqual(projector.outputSides?.mainhand, side)
                    let screens = projector.nonSourceScreens(excluding: source)
                    let selected = try projector.chooseScreens(from: screens)
                    XCTAssertEqual(selected.compactMap { ProjectionSides.displayID($0) }, [main, work])
                }
                let before = try await hostFrame()
                try await fixture.checkSideProjection(source: source,
                    expected: ["Mainhand": main, "Workspace": work], preview: preview)
                let restored = try await hostFrame()
                XCTAssertEqual(restored, before)
                XCTAssertEqual(screenKeys.map { defaults.string(forKey: $0) }, saved.map { Optional($0) })
                print("DOCK-PROBE verified \(side.rawValue) main=\(main) work=\(work) source=\(source) preview=\(preview)")
            }

            @MainActor func unavailable(_ source: UInt32?) {
                for projector in [settings, WorkspaceProjector()] {
                    let screens = projector.nonSourceScreens(excluding: source ?? 0)
                    XCTAssertThrowsError(try projector.chooseScreens(from: screens)) { error in
                        XCTAssertTrue(error is ProjectionError)
                    }
                    XCTAssertFalse(projector.running || projector.inputEnabled)
                }
            }

            try await verify(.right, preview: false)
            var seenIDs = Set(ids)
            var seenUUIDs = Set(Screens.read().compactMap(\.persistentID))
            for cycle in [Cycle.sameMonitors, .newIdentities, .sourceRetained] {
                let retained = cycle == .sourceRetained
                if retained {
                    settings.setOutputSide(.left, source: ids[3], allowed: {})
                    defaults.set(false, forKey: "projection.borderless")
                    try await verify(.left, preview: false)
                }
                let choice = try XCTUnwrap(defaults.data(forKey: preference))
                let old = ids
                XCTAssertEqual(WorkspaceProjector().outputSides, settings.outputSides)
                let remaining = retained ? [old[3]] : []
                if !retained { try await removeFixtureDisplay(old[3]) }
                for id in old.prefix(3).reversed() { try await removeFixtureDisplay(id) }
                try await settled(remaining)
                let home = try await hostFrame()
                unavailable(remaining.first)
                XCTAssertEqual(defaults.data(forKey: preference), choice)
                print("DOCK-PROBE \(cycle.rawValue) offline old=\(old) remaining=\(remaining) game=\(gameID) on host=\(home), pair rejected")

                // Re-register the original descriptors in reverse lower-screen
                // positions, then change descriptor serials to force new identities.
                // The two replacement outputs have identical names and modes.
                let same = cycle == .sameMonitors
                let base: UInt32 = same ? 100 : retained ? 300 : 200
                let upper = try await connectFixtureDisplay(
                    NativeVirtualDisplay(displayName: "Probe Upper", serial: base + 1), width: 2560)
                let first = try await connectFixtureDisplay(
                    NativeVirtualDisplay(displayName: same ? "Probe Left" : "Dock Panel", serial: base + 2), width: 1920)
                try await settled(remaining + [upper, first])
                unavailable(remaining.first)
                XCTAssertEqual(defaults.data(forKey: preference), choice)
                print("DOCK-PROBE \(cycle.rawValue) one twin online, pair rejected")
                let second = try await connectFixtureDisplay(
                    NativeVirtualDisplay(displayName: same ? "Probe Right" : "Dock Panel", serial: base + 3), width: 1920)
                let source: UInt32
                if retained { source = old[3] }
                else {
                    source = try await connectFixtureDisplay(NativeVirtualDisplay(serial: same ? 1 : base + 4), width: 3840)
                }
                ids = retained ? [upper, first, second, source] : [upper, second, first, source]
                try await settled(ids)
                try await arrange(ids, left: same ? -603 : retained ? -631 : -641)

                let recreated = Set(ids).subtracting(remaining)
                let uuids = Set(Screens.read().filter { recreated.contains($0.id) }.compactMap(\.persistentID))
                let fresh = recreated.subtracting(seenIDs)
                let freshUUIDs = uuids.subtracting(seenUUIDs)
                print("DOCK-PROBE \(cycle.rawValue) online=\(ids) newIDs=\(fresh.count) newUUIDs=\(freshUUIDs.count)")
                if retained { XCTAssertEqual(source, old[3]) }
                if !same {
                    XCTAssertEqual(fresh.count, retained ? 3 : 4)
                    XCTAssertEqual(freshUUIDs.count, retained ? 3 : 4)
                }
                seenIDs.formUnion(ids)
                seenUUIDs.formUnion(uuids)
                try await verify(retained ? .left : .right, preview: true)
                XCTAssertEqual(defaults.data(forKey: preference), choice)
            }
        }
        try await settled([])
        XCTAssertEqual(defaults.data(forKey: preference), previousChoice)
        XCTAssertEqual(screenKeys.map { defaults.string(forKey: $0) }, previousPreferences)
        print("DOCK-PROBE original inventories and preferences restored")
    }
}
