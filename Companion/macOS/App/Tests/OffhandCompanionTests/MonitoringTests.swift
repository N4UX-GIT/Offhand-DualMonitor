import Foundation
import XCTest
@testable import OffhandCompanion

final class MonitoringTests: XCTestCase {
    @MainActor
    func testPauseAcrossRelaunchAndQueuedForeverWork() async throws {
        let suite = "OffhandMonitoringTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let fm = FileManager.default
        let temporary = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(suite)
        let trialDirectory = temporary.appendingPathComponent("Trials")
        let root = temporary.appendingPathComponent("_forever_")
        let core = root.appendingPathComponent("Interface/AddOns/Offhand/Core")
        let variables = root.appendingPathComponent("WTF/Account/Test/SavedVariables")
        let target = core.appendingPathComponent("ForeverState.lua")
        let placeholder = Data("-- packaged fixture".utf8)
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? fm.removeItem(at: temporary)
        }
        try fm.createDirectory(at: core, withIntermediateDirectories: true)
        try fm.createDirectory(at: variables, withIntermediateDirectories: true)
        try placeholder.write(to: target)
        try Data("## Version: 2.1.5\nCore/ForeverState.lua\n".utf8).write(
            to: core.deletingLastPathComponent().appendingPathComponent("Offhand_Forever.toc"))
        let account = variables.appendingPathComponent("Offhand.lua")
        try Data("OffhandDB = {test=1}".utf8).write(to: account)
        defaults.set(root.path, forKey: "wowFolder")
        defaults.set([root.path], forKey: "foreverRecoveryFolders")
        defaults.set(true, forKey: "autoSpan")
        defaults.set(true, forKey: "graphicsResetRecovery")

        // AppModel's actions and its final watcher publication both run on the main queue.
        // These steps execute in one callback so the worker cannot win the race before Pause.
        var model = AppModel(defaults: defaults, trialDirectory: trialDirectory)
        XCTAssertFalse(model.monitoringPaused)
        model.observeForeverClients([root.path])
        model.observeForeverClients([])
        XCTAssertTrue(model.foreverSnapshotBusy)
        model.toggleMonitoring()
        model.toggleMonitoring()
        try await waitForSnapshot(model)
        XCTAssertEqual(try Data(contentsOf: target), placeholder, "Resume cannot revive a cancelled job")

        model.observeForeverClients([root.path])
        model.toggleMonitoring()
        model.observeForeverClients([])
        XCTAssertFalse(model.foreverSnapshotBusy, "An exit while paused must not start a snapshot")
        model = AppModel(defaults: defaults, trialDirectory: trialDirectory)
        XCTAssertTrue(model.monitoringPaused)
        XCTAssertTrue(model.autoSpan && model.foreverRecoveryEnabled && model.graphicsRecoveryEnabled)
        XCTAssertEqual(model.statusSummary.text, "Monitoring paused")
        XCTAssertTrue(model.diagnostics.contains("Background monitoring paused"))
        model.snapshotForeverNow()
        try await waitForSnapshot(model)
        let manual = try Data(contentsOf: target)
        XCTAssertNotEqual(manual, placeholder, "A manual snapshot remains available during Pause")

        try Data("OffhandDB = {test=2}".utf8).write(to: account)
        model.observeForeverClients([root.path])
        model.toggleMonitoring()
        model.observeForeverClients([])
        XCTAssertFalse(model.foreverSnapshotBusy, "Resume must not replay exits missed during Pause")
        model.observeForeverClients([root.path])
        model.observeForeverClients([])
        try await waitForSnapshot(model)
        XCTAssertNotEqual(try Data(contentsOf: target), manual, "Monitoring handles new exits after Resume")
        XCTAssertFalse(AppModel(defaults: defaults, trialDirectory: trialDirectory).monitoringPaused)
    }

    @MainActor
    private func waitForSnapshot(_ model: AppModel) async throws {
        let deadline = Date().addingTimeInterval(10)
        while model.foreverSnapshotBusy && Date() < deadline {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertFalse(model.foreverSnapshotBusy, "Timed out waiting for Forever recovery")
    }
}
