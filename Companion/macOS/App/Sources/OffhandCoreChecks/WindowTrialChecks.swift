import Foundation
import OffhandCore

func checkWindowTrials() {
    let clockFrame = ScreenRect(x: 0, y: 0, width: 800, height: 600)
    let clockStart = Date(timeIntervalSince1970: 1000)
    let clock = WindowTrial(before: clockFrame, applied: clockFrame, started: clockStart, uptime: 100)
    check(clock.remaining(now: clockStart.addingTimeInterval(-10), uptime: 120) == 0,
          "changing the system clock cannot extend the confirmation deadline")
    let before = ScreenRect(x: 100, y: 50, width: 1280, height: 720)
    let applied = ScreenRect(x: -1280, y: 0, width: 3200, height: 1080)
    let start = Date(timeIntervalSince1970: 400)
    let trial = WindowTrial(before: before, applied: applied, started: start)
    check(trial.canKeep(current: applied, now: start.addingTimeInterval(19)), "Keep within trial on the owned frame")
    check(!trial.canKeep(current: applied, now: start.addingTimeInterval(20)), "Keep expires after 20 seconds")
    check(!trial.canKeep(current: before, now: start) && !trial.canKeep(current: nil, now: start), "Keep rejects a changed or unreadable frame")

    var current: ScreenRect? = applied
    var writes = 0
    func set(_ frame: ScreenRect) -> Bool { writes += 1; current = frame; return true }
    check(trial.undo(read: { current }, set: set) == .restored && current == before && writes == 1, "Undo verifies the original window")
    check(trial.undo(read: { current }, set: set) == .restored && writes == 1, "Undo already restored")
    current = ScreenRect(x: -4, y: 5, width: 1300, height: 720)
    check(trial.undo(read: { current }, set: set) == .changed && writes == 1, "Undo preserves another window move")
    current = nil
    check(trial.undo(read: { current }, set: set) == .unverified && writes == 1, "Undo cannot move an unreadable window")
    current = applied
    check(trial.undo(read: { current }, set: { _ in true }) == .unverified, "AX success without readback is not a restored window")
    let left = ScreenRect(x: -1280, y: 24, width: 1280, height: 1000)
    let right = ScreenRect(x: 0, y: 24, width: 1920, height: 1000)
    let clamped = ScreenRect(x: -1280, y: 20, width: 3200, height: 1040)
    let sliver = ScreenRect(x: -2, y: 0, width: 1922, height: 1080)
    check(clamped.coversRequestedWorkAreas(of: applied, workAreas: [left, right]), "display work areas permit the Dock and menu bar")
    check(!sliver.coversRequestedWorkAreas(of: applied, workAreas: [left, right]), "a sliver on the second display cannot qualify as a span")
    checkInterruptedWindowTrials()
}

private func checkInterruptedWindowTrials() {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("Trial-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let session = "42/100"
    let path = "/Games/_retail_"
    let panel = Display(number: 1, id: 7, name: "Panel", frame: ScreenRect(x: 0, y: 0, width: 1920, height: 1080),
                        scale: 1, isPrimary: true, persistentID: "screen-1")
    let before = ScreenRect(x: 80, y: 50, width: 800, height: 600)
    let target = panel.frame
    let adjusted = ScreenRect(x: 0, y: 24, width: 1920, height: 1056)
    let trial = InterruptedWindowTrial(session: session, installPath: path, windowID: 56,
                                     displays: [panel], before: before, target: target)
    var current: ScreenRect? = before
    var moves = 0
    func resolve(_ record: InterruptedWindowTrial, sessionID: String = "42/100", install: String = "/Games/_retail_",
                 window: UInt32 = 56, screens: [Display]? = nil) -> WindowTrial.UndoResult {
        record.resolve(session: sessionID, installPath: install, windowID: window, displays: screens ?? [panel],
                       read: { current }, set: { frame in moves += 1; current = frame; return true })
    }
    do {
        do {
            let journal = try TrialJournal(directory: directory)
            try journal.begin(trial)
            do {
                _ = try TrialJournal(directory: directory)
                check(false, "another Companion must not claim a live test")
            } catch TrialJournal.Problem.busy { check(true, "another Companion cannot claim a live test") }
        }
        let journal = try TrialJournal(directory: directory)
        guard let intent = try journal.pending() else { check(false, "trial survives reopen"); return }
        check(resolve(intent) == .restored && moves == 0, "crash before moving leaves original bounds")
        current = target
        check(resolve(intent) == .restored && current == before && moves == 1,
              "crash after target move and before readback restores original bounds")
        try journal.recordApplied(adjusted)
        guard let observed = try journal.pending() else { check(false, "adjusted frame persisted"); return }
        current = adjusted
        check(resolve(observed, sessionID: "42/200") == .changed && resolve(observed, install: "/Games/_forever_") == .changed
              && resolve(observed, window: 57) == .changed && resolve(observed, screens: []) == .changed && moves == 1,
              "reused PID, different install, replacement window and changed displays cannot move the game")
        var changed = panel
        changed.scale = 2
        check(resolve(observed, screens: [changed]) == .changed && moves == 1, "changed display scale preserves window")
        current = target
        check(resolve(observed) == .changed && moves == 1, "manual move after adjusted readback survives reopening")
        current = nil
        check(resolve(observed) == .unverified && moves == 1, "no readback defers recovery")
        current = adjusted
        check(resolve(observed) == .restored && resolve(observed) == .restored && current == before && moves == 2,
              "adjusted readback is restored once even if interrupted again before journal cleanup")
        let generated = Data("kept layout".utf8)
        check(!observed.wasPublished(contents: generated), "only Keep can commit the trial")
        try journal.markKeeping(generated)
        guard let keeping = try journal.pending() else { check(false, "Keep intent persisted"); return }
        check(keeping.wasPublished(contents: generated) && !keeping.wasPublished(contents: nil)
              && !keeping.wasPublished(contents: Data("unrelated".utf8)),
              "interrupted Keep recognizes its exact published bytes")
        check(keeping.keepState(contents: nil) == .original && keeping.keepState(contents: Data()) == .changed,
              "competing publication after an initially absent bridge preserves the current layout")
        let previous = Data("prior".utf8)
        try journal.markKeeping(generated, replacing: previous)
        let race = try journal.pending()
        check(race?.keepState(contents: previous) == .original && race?.keepState(contents: generated) == .published
              && race?.keepState(contents: Data("elsewhere".utf8)) == .changed && race?.keepState(contents: nil) == .changed,
              "an interrupted Keep distinguishes rollback from publication, deletion and another writer")
        let suite = "TrialOwnership-" + UUID().uuidString
        guard let defaults = UserDefaults(suiteName: suite) else { check(false, "isolated test preferences"); return }
        defer { defaults.removePersistentDomain(forName: suite) }
        let file = directory.appendingPathComponent("bridge.lua")
        let bridge = ManagedTopology(file: file, defaults: defaults)
        let access = ManagedTopology.Access(session: session, launchedAt: Date(), sessions: [session])
        enum Interrupt: Error { case afterFileWrite }
        func interruptKeep() throws -> InterruptedWindowTrial {
            let snapshot = try bridge.snapshot()
            do {
                try bridge.write("kept layout", replacing: snapshot, as: access, beforePublication: { encoded, old in
                    try journal.markKeeping(generated, replacing: snapshot.contents, ownership: encoded,
                                            replacingOwnership: old, selection: "Test layout")
                }) { text in
                    try Data(text.utf8).write(to: file, options: .atomic)
                    throw Interrupt.afterFileWrite
                }
            } catch Interrupt.afterFileWrite { }
            guard let saved = try journal.pending() else { throw TrialJournal.Problem.invalid }
            return saved
        }
        try previous.write(to: file)
        let interrupted = try interruptKeep()
        let didFinish = try bridge.finishInterruptedKeep(interrupted, as: access)
        let idempotentFinish = try bridge.finishInterruptedKeep(interrupted, as: access)
        check(didFinish && idempotentFinish && interrupted.confirmedSelection == "Test layout",
              "interrupted publication recovers exact Keep backup idempotently and retains confirmed selection")
        _ = try bridge.restore(as: access)
        check(try Data(contentsOf: file) == previous, "Restore after interrupted Keep recovers preceding file bytes")
        let contested = try interruptKeep()
        let other = ManagedTopology.Access(session: "other", launchedAt: Date(), sessions: ["other"])
        try bridge.write("kept layout", replacing: bridge.snapshot(), as: other) { try Data($0.utf8).write(to: file) }
        check(try !bridge.finishInterruptedKeep(contested, as: access),
              "another owner's byte-identical publication survives interrupted Keep")
        try bridge.write("prior", replacing: bridge.snapshot(), as: other) { try Data($0.utf8).write(to: file) }
        check(try !bridge.stillPrecedesInterruptedKeep(contested),
              "another owner's return to the original bytes cannot enable automatic rollback")
        do {
            try journal.begin(trial)
            check(false, "new test cannot replace unresolved trial")
        } catch TrialJournal.Problem.pending { check(true, "new test cannot replace unresolved trial") }
        try journal.clear()
        check(try journal.pending() == nil, "Keep or Undo consumes the recovery record")
        let malformed = directory.appendingPathComponent(TrialJournal.filename)
        try Data("{}".utf8).write(to: malformed)
        do {
            _ = try journal.pending()
            check(false, "corrupt record must not trigger a window move")
        } catch TrialJournal.Problem.invalid { check(true, "corrupt record must not trigger a window move") }
        try journal.archiveUnreadable()
        try journal.begin(trial)
        check(try journal.pending()?.windowID == trial.windowID, "next test works after archiving unreadable data")
    } catch { check(false, "interrupted window trial checks threw \(error)") }
}

func checkManagedTopology() {
    let unique = UUID().uuidString
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("OffhandChecks-" + unique)
    let file = folder.appendingPathComponent("CompanionTopology.lua")
    let suite = "OffhandChecks-" + unique
    guard let defaults = UserDefaults(suiteName: suite) else { check(false, "isolated test preferences"); return }
    let bridge = ManagedTopology(file: file, defaults: defaults)
    let a = ManagedTopology.Access(session: "42/1", launchedAt: Date(timeIntervalSince1970: 1), sessions: ["42/1", "43/2"])
    let b = ManagedTopology.Access(session: "43/2", launchedAt: Date(timeIntervalSince1970: 2), sessions: ["42/1", "43/2"])
    let offline = ManagedTopology.Access(session: nil, launchedAt: nil, sessions: [])
    defer {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: suite)
    }
    func write(_ text: String) throws { try text.write(to: file, atomically: true, encoding: .utf8) }
    do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        check(try bridge.fileState() == .missing, "missing bridge has its own diagnostic state")
        try write(TopologyWriter.inert.replacingOccurrences(of: "\r\n", with: "\n"))
        check(try bridge.fileState() == .placeholder, "diagnostics recognize a packaged LF placeholder")
        let prior = Data([0, 42, 255])
        try prior.write(to: file)
        check(try bridge.fileState() == .unmanaged, "diagnostics can identify an unowned file without decoding it")
        try bridge.write("A", replacing: bridge.snapshot(), as: a, using: write)
        check(try bridge.fileState() == .published, "diagnostics recognize the last verified bytes")
        try bridge.write("B", replacing: bridge.snapshot(), as: a, using: write)
        // A new model obtains the same backup across Companion launches.
        let reopened = ManagedTopology(file: file, defaults: defaults)
        let recovery = try reopened.restore(as: a)
        let restored = try reopened.current()
        check(recovery == .restored && restored == prior, "repeated spans restore exact previous bytes")
        let noBackup = try reopened.restore(as: a)
        check(noBackup == .unmanaged, "restoring an unowned bridge leaves it alone")

        try bridge.write("C", replacing: bridge.snapshot(), as: a, using: write)
        let c = try bridge.snapshot()
        try write("external")
        check(try bridge.fileState() == .changed, "reporting an external edit preserves the restore record")
        do {
            try bridge.write("stale", replacing: c, as: a, using: write)
            check(false, "a stale trial must not publish")
        } catch ManagedTopology.Conflict.changed {
            check(true, "Keep rejects a file replaced during the trial")
        }
        let preserved = try bridge.restore(as: a)
        let external = try bridge.current()
        check(preserved == .externalChange && external == Data("external".utf8), "Restore preserves external edits")

        try FileManager.default.removeItem(at: file)
        try bridge.write("A", replacing: bridge.snapshot(), as: offline, using: write)
        _ = try bridge.restore(as: offline)
        let inert = try bridge.current()
        check(inert == Data(TopologyWriter.inert.utf8), "missing packaged placeholder recovers to inert layout")

        try bridge.write("same", replacing: bridge.snapshot(), as: a, using: write)
        let aTrial = try bridge.snapshot()
        try bridge.write("same", replacing: aTrial, as: b, using: write)
        do {
            try bridge.write("stale trial", replacing: aTrial, as: a, using: write)
            check(false, "another client took ownership during the trial")
        } catch ManagedTopology.Conflict.changed {
            check(true, "Keep detects another owner even when the bytes are identical")
        }
        let restoreA = try bridge.restore(as: a)
        check(restoreA == .otherClient, "A cannot restore B's published topology")
        do {
            try bridge.write("auto A", replacing: bridge.snapshot(), as: a, automatic: true, using: write)
            check(false, "A cannot automatically claim B's layout")
        } catch ManagedTopology.Conflict.otherClient {
            check(true, "A automatic write preserves B's layout")
        }
        let aAlone = ManagedTopology.Access(session: a.session, launchedAt: a.launchedAt, sessions: ["42/1"])
        let afterExit = try bridge.canManage(bridge.snapshot(), as: aAlone)
        check(!afterExit, "after B quits, an overlapping older A still respects B's last write")
        let restarted = ManagedTopology.Access(session: "43/new", launchedAt: Date().addingTimeInterval(1), sessions: ["43/new"])
        try bridge.write("new launch", replacing: bridge.snapshot(), as: restarted, automatic: true, using: write)
        let restoredB = try bridge.restore(as: restarted)
        check(restoredB == .restored, "a later sole WoW launch can inherit a stopped client's layout")

        let generated = Data("verified".utf8)
        try prior.write(to: file)
        let mayReplacePrior = try bridge.canWriteAutomatically(bridge.snapshot(), as: a)
        check(!mayReplacePrior, "automatic span preserves an unowned layout")
        try bridge.write("verified", replacing: bridge.snapshot(), as: a, using: write)
        func repair(_ access: ManagedTopology.Access, matches: Bool = true) throws -> Bool {
            try bridge.repairConfirmed(generated, access: { access }, matchesWindow: { matches })
        }
        try FileManager.default.removeItem(at: file)
        let otherOwner = try repair(b)
        let shared = try repair(a)
        let movedWindow = try repair(aAlone, matches: false)
        let staleBytes = try bridge.repairConfirmed(Data("older".utf8), access: { aAlone }, matchesWindow: { true })
        check(!otherOwner && !shared && !movedWindow && !staleBytes, "repair requires the sole owner, exact window and confirmed bytes")
        let filled = try repair(aAlone)
        let filledBytes = try bridge.current()
        let duplicate = try repair(aAlone)
        check(filled && filledBytes == generated && !duplicate, "repair restores a missing file once")
        for placeholder in [TopologyWriter.inert, TopologyWriter.inert.replacingOccurrences(of: "\r\n", with: "\n")] {
            try write(placeholder)
            let repaired = try repair(aAlone)
            check(repaired, "repair recognizes the packaged layout with either line ending")
        }
        try write(TopologyWriter.inert)
        let raced = try bridge.repairConfirmed(generated, access: { aAlone }, matchesWindow: {
            try? write("external edit")
            return true
        })
        let repairedEdit = try repair(aAlone)
        let mayReplaceEdit = try bridge.canWriteAutomatically(bridge.snapshot(), as: a)
        check(!raced && !repairedEdit && !mayReplaceEdit, "file edits during and after readback survive automatic repair")
        do {
            try bridge.write("automatic", replacing: bridge.snapshot(), as: a, automatic: true, using: write)
            check(false, "automatic write took over an edited file")
        } catch ManagedTopology.Conflict.changed {
            let bytes = try bridge.current()
            check(bytes == Data("external edit".utf8), "automatic publication rechecks foreign edits at write time")
        }
        try write(TopologyWriter.inert)
        try bridge.write("reapplied", replacing: bridge.snapshot(), as: a, automatic: true, using: write)
        _ = try bridge.restore(as: a)
        let afterRepair = try bridge.current()
        check(afterRepair == prior, "addon update and automatic reapplication retain the exact pre-span backup")

        // Original releases stored prior/generated bytes without a launch identity.
        let legacy = try PropertyListSerialization.data(fromPropertyList: ["prior": prior, "generated": Data("legacy".utf8)],
                                                       format: .binary, options: 0)
        defaults.set(legacy, forKey: "managedTopology:" + file.standardizedFileURL.path)
        try write("legacy")
        let ambiguous = ManagedTopology.Access(session: nil, launchedAt: nil, sessions: ["42/1", "43/2"])
        let legacyState = try bridge.snapshot()
        let canAutoLegacy = try bridge.canManage(legacyState, as: a)
        let unresolved = try bridge.restore(as: ambiguous)
        check(!canAutoLegacy && unresolved == .otherClient, "legacy ownership stays protected when several clients share the file")
        do {
            try bridge.write("ambiguous", replacing: legacyState, as: ambiguous, using: write)
            check(false, "folder-only writes must resolve active clients")
        } catch ManagedTopology.Conflict.otherClient {
            check(true, "ambiguous folder-only write is refused")
        }
        try bridge.write("adopted", replacing: legacyState, as: b, using: write)
        _ = try bridge.restore(as: b)
        let restoredLegacy = try bridge.current()
        check(restoredLegacy == prior, "manual adoption migrates old backup and preserves original bytes")

        let targetDisplay = ScreenRect(x: 0, y: 0, width: 1920, height: 1080)
        let exactTarget = ScreenRect(x: 100, y: 100, width: 1280, height: 720)
        let fallbackTarget = ScreenRect(x: 192, y: 108, width: 1536, height: 864)
        let aspectClamped = ScreenRect(x: 200, y: 140, width: 1400, height: 788)
        let straddling = ScreenRect(x: -400, y: 100, width: 1920, height: 900)
        check(WindowRestore.verified(settled: exactTarget, targetAX: exactTarget,
                                     targetDisplayCocoa: targetDisplay, primaryHeight: 1080, exact: true),
              "exact restore matches saved bounds")
        check(!WindowRestore.verified(settled: aspectClamped, targetAX: exactTarget,
                                      targetDisplayCocoa: targetDisplay, primaryHeight: 1080, exact: true),
              "exact restore rejects mismatched bounds even inside display")
        check(WindowRestore.verified(settled: aspectClamped, targetAX: fallbackTarget,
                                     targetDisplayCocoa: targetDisplay, primaryHeight: 1080, exact: false),
              "fallback restore accepts aspect-clamped window inside target display")
        check(!WindowRestore.verified(settled: straddling, targetAX: fallbackTarget,
                                      targetDisplayCocoa: targetDisplay, primaryHeight: 1080, exact: false),
              "fallback restore rejects window straddling outside target display")
        check(!WindowRestore.verified(settled: nil, targetAX: fallbackTarget,
                                      targetDisplayCocoa: targetDisplay, primaryHeight: 1080, exact: false),
              "fallback restore rejects unsettled window")
    } catch {
        check(false, "managed topology threw \(error)")
    }
}
