import Foundation
import XCTest
import OffhandCore
@testable import OffhandCompanion

final class LayoutRenameTests: XCTestCase {
    private func fixture() throws -> (Display, MultiWorkspaceLayout, SpanPlan) {
        let screen = Display(number: 1, id: 1, name: "Fixture", frame: ScreenRect(x: 0, y: 0, width: 1920, height: 1080),
                             scale: 1, isPrimary: true, persistentID: "fixture-display")
        let config = MultiWorkspaceLayout(game: RegionSelection(displayID: "fixture-display",
                rect: PixelRect(x: 0, y: 0, width: 1280, height: 1080)), workspaces: [
            NamedWorkspace(id: "A", area: RegionSelection(displayID: "fixture-display",
                rect: PixelRect(x: 1280, y: 0, width: 640, height: 1080)))
        ], primaryWorkspace: "A")
        let plan = try Planner.plan(displays: [screen], mainhand: 0, workspace: 0, layout: .regions(config))
        return (screen, config, plan)
    }

    func testRenamingActiveAndInactiveLayoutsWithTheirDisplaysDisconnected() throws {
        let suite = "OffhandLayoutRenameTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
        let (screen, config, plan) = try fixture()
        let active = try LayoutPreset(name: "Original", plan: plan, connected: [screen])
        let other = try LayoutPreset(name: "Other", plan: plan, connected: [screen])
        var presets = LayoutPresets()
        try presets.save(active)
        try presets.save(other)
        defaults.set(try JSONEncoder().encode(presets), forKey: AppModel.savedLayoutsKey)
        var settings = LayoutSettings()
        settings.mode = .regions
        settings.regions = config
        settings.regionProfileID = active.id
        settings.regionProfileName = active.name
        let originalSettings = try JSONEncoder().encode(settings)
        defaults.set(originalSettings, forKey: "layoutSettings")
        defaults.set(true, forKey: "autoSpan")
        defaults.set(directory.appendingPathComponent("Game").path, forKey: "wowFolder")

        func exercise() throws {
            var model = AppModel(defaults: defaults, trialDirectory: directory)
            _ = try model.renameSavedLayout(other.id, to: "Unused")
            XCTAssertEqual(model.layoutSettings, settings)
            _ = try model.renameSavedLayout(active.id, to: "  Raid \"night\"  ")
            let updated = try XCTUnwrap(defaults.data(forKey: AppModel.savedLayoutsKey))
            let reopened = try JSONDecoder().decode(LayoutPresets.self, from: updated)
            XCTAssertEqual(reopened.items.map(\.id), [active.id, other.id])
            XCTAssertEqual(reopened.items.map(\.name), ["Raid \"night\"", "Unused"])
            XCTAssertThrowsError(try model.renameSavedLayout(active.id, to: "UNUSED"))
            XCTAssertEqual(defaults.data(forKey: AppModel.savedLayoutsKey), updated)
            settings.regionProfileName = "Raid \"night\""
            XCTAssertEqual(model.layoutSettings, settings)
            XCTAssertTrue(model.autoSpan)

            // Relaunch between preference writes, when the library is newer than the active label.
            defaults.set(originalSettings, forKey: "layoutSettings")
            model = AppModel(defaults: defaults, trialDirectory: directory)
            XCTAssertEqual(model.layoutSettings, settings)
            XCTAssertTrue(model.autoSpan)
        }
        if Thread.isMainThread { try exercise() } else { try DispatchQueue.main.sync { try exercise() } }
    }

    func testPreviouslyConfirmedNameCanChangeWithoutApprovingDifferentGeometryOrProfiles() throws {
        var plan = try fixture().2
        func signature() -> String {
            [plan.frame.description, TopologyWriter.lua(plan, generatedAt: ""), "Display 10"].joined(separator: "\n")
        }
        plan.profileID = "abc"
        plan.profileName = "Old name"
        let prior = signature()
        plan.profileName = "Raid \"Late\", \\night"
        let renamed = signature()
        XCTAssertNotEqual(prior, renamed)
        XCTAssertTrue(AppModel.matchesSelection(prior, renamed, profileID: "abc"))
        XCTAssertFalse(AppModel.matchesSelection(prior, renamed, profileID: "different"))
        plan.profileID = "xyz"
        XCTAssertFalse(AppModel.matchesSelection(prior, signature(), profileID: "xyz"))
        plan.profileID = "abc"
        plan.game.width -= 1
        XCTAssertFalse(AppModel.matchesSelection(prior, signature(), profileID: "abc"))
        XCTAssertFalse(AppModel.matchesSelection(prior, renamed.replacingOccurrences(of: "Display 10", with: "Display 11"), profileID: "abc"))
        XCTAssertFalse(AppModel.matchesSelection(nil, renamed, profileID: "abc"))
    }
}
