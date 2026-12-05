import Foundation
import OffhandCore
import XCTest
@testable import OffhandCompanion

final class TrialStartupTests: XCTestCase {
    func testClosedGameKeepRestoresOnlyItsBackupOnStartup() throws {
        enum Interruption: Error { case afterPublication }
        enum AfterQuit: CaseIterable { case unchanged, otherOwner, externalEdit }
        for situation in AfterQuit.allCases {
            let suite = "OffhandClosedKeep." + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(suite)
            let install = AddonInstall(wowFolder: root.appendingPathComponent("_retail_", isDirectory: true))
            let journalDir = root.appendingPathComponent("Trials")
            defer {
                defaults.removePersistentDomain(forName: suite)
                try? FileManager.default.removeItem(at: root)
            }
            let file = install.topologyFile
            try FileManager.default.createDirectory(at: install.coreFolder, withIntermediateDirectories: true)
            let original = Data([1, 0, 255])
            try original.write(to: file)
            let bridge = ManagedTopology(file: file, defaults: defaults)
            let session = "2147483647/previous-launch"
            let old = ManagedTopology.Access(session: session, launchedAt: Date(), sessions: [session])
            let other = ManagedTopology.Access(session: "other", launchedAt: Date(), sessions: ["other"])
            let offline = ManagedTopology.Access(session: nil, launchedAt: nil, sessions: [])
            let frame = ScreenRect(x: 0, y: 0, width: 600, height: 400)
            let panel = Display(number: 1, id: 5, name: "Test panel", frame: frame, scale: 1, isPrimary: true)
            let generated = Data("kept layout".utf8)
            do {
                let journal = try TrialJournal(directory: journalDir)
                try journal.begin(InterruptedWindowTrial(session: session, installPath: install.wowFolder.path,
                                                         windowID: 91, displays: [panel], before: frame, target: frame))
                let previous = try bridge.snapshot()
                do {
                    try bridge.write("kept layout", replacing: previous, as: old, beforePublication: { backup, prior in
                        try journal.markKeeping(generated, replacing: previous.contents, ownership: backup,
                                                replacingOwnership: prior, selection: "test layout", bridgeFile: file)
                    }) { text in
                        try Data(text.utf8).write(to: file, options: .atomic)
                        throw Interruption.afterPublication
                    }
                } catch Interruption.afterPublication { }
            }
            switch situation {
            case .unchanged: break
            case .otherOwner:
                try bridge.write("kept layout", replacing: bridge.snapshot(), as: other) { try Data($0.utf8).write(to: file) }
            case .externalEdit: try Data("external".utf8).write(to: file)
            }
            // A different selected install must not prevent file-only bookkeeping or
            // inherit any automatic placement from the game that closed.
            defaults.set(root.appendingPathComponent("_forever_").path, forKey: "wowFolder")
            let confirmation = "confirmedWindowLayout:" + file.standardizedFileURL.path
            let held = ["another-session"]
            defaults.set(held, forKey: "pausedWoWSessions")
            func exercise() throws {
                let model = AppModel(defaults: defaults, trialDirectory: journalDir)
                XCTAssertFalse(model.trialPending)
                XCTAssertNil(defaults.object(forKey: confirmation))
                XCTAssertEqual(defaults.stringArray(forKey: "pausedWoWSessions"), held)
                XCTAssertFalse(FileManager.default.fileExists(atPath: journalDir.appendingPathComponent(TrialJournal.filename).path))
                switch situation {
                case .unchanged:
                    XCTAssertEqual(try Data(contentsOf: file), generated)
                    XCTAssertTrue(try bridge.ownsCurrent(generated, as: old))
                    XCTAssertEqual(try bridge.restore(as: offline), .restored)
                    XCTAssertEqual(try Data(contentsOf: file), original)
                case .otherOwner:
                    XCTAssertTrue(try bridge.ownsCurrent(generated, as: other))
                    XCTAssertFalse(try bridge.ownsCurrent(generated, as: old))
                case .externalEdit:
                    XCTAssertEqual(try bridge.restore(as: offline), .unmanaged)
                    XCTAssertEqual(try Data(contentsOf: file), Data("external".utf8))
                }
            }
            if Thread.isMainThread { try exercise() }
            else { try DispatchQueue.main.sync { try exercise() } }
        }
    }

    func testStartupRejectsOtherSessionAndArchivesUnreadableRecord() throws {
        let suite = "OffhandTrialTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        let path = root.appendingPathComponent("_retail_")
        let trials = root.appendingPathComponent("Trials")
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }
        defaults.set(path.path, forKey: "wowFolder")
        defaults.set(true, forKey: "monitoringPaused")
        let rect = ScreenRect(x: 0, y: 0, width: 800, height: 600)
        let panel = Display(number: 1, id: 42, name: "Fixture", frame: rect, scale: 1, isPrimary: true)
        do {
            let journal = try TrialJournal(directory: trials)
            let session = "\(ProcessInfo.processInfo.processIdentifier)/stale"
            try journal.begin(InterruptedWindowTrial(session: session, installPath: path.path, windowID: 91,
                                                     displays: [panel], before: rect, target: rect))
        }
        func exercise() throws {
            let model = AppModel(defaults: defaults, trialDirectory: trials)
            let file = trials.appendingPathComponent(TrialJournal.filename)
            XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
            XCTAssertTrue(model.log.contains { $0.contains("session from the interrupted test has ended") })
            let corrupt = Data("incomplete record".utf8)
            try corrupt.write(to: file)
            model.refreshStatus()
            XCTAssertTrue(model.log.contains { $0.contains("interrupted test record was unreadable") })
            let remaining = try FileManager.default.contentsOfDirectory(at: trials, includingPropertiesForKeys: nil)
            XCTAssertEqual(remaining.count, 1)
            let archive = try XCTUnwrap(remaining.first)
            XCTAssertTrue(archive.lastPathComponent.hasPrefix("unreadable-"))
            XCTAssertEqual(try Data(contentsOf: archive), corrupt)
        }
        if Thread.isMainThread { try exercise() }
        else { try DispatchQueue.main.sync { try exercise() } }
    }
}
