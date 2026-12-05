import Foundation
import OffhandCore

func checkForeverRecovery() {
    let fm = FileManager.default
    let temporary = fm.temporaryDirectory.appendingPathComponent("OffhandForeverChecks-" + UUID().uuidString)
    let root = temporary.appendingPathComponent("_forever_", isDirectory: true)
    let addon = root.appendingPathComponent("Interface/AddOns/Offhand", isDirectory: true)
    let core = addon.appendingPathComponent("Core", isDirectory: true)
    let target = core.appendingPathComponent("ForeverState.lua")
    let backup = target.appendingPathExtension("bak")
    let accounts = root.appendingPathComponent("WTF/Account")
    func saved(_ relative: String) -> URL { accounts.appendingPathComponent(relative + "/SavedVariables/Offhand.lua") }
    func put(_ value: String, at url: URL) throws {
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(value.utf8).write(to: url, options: .atomic)
    }
    func stamp(_ url: URL, _ date: TimeInterval) throws {
        try fm.setAttributes([.modificationDate: Date(timeIntervalSince1970: date)], ofItemAtPath: url.path)
    }
    func refused(_ message: String, _ operation: () throws -> Void) {
        do { try operation(); check(false, message) }
        catch { check(true, message) }
    }
    func snapshot() throws -> String { try ForeverRecovery.snapshot(in: root, allClientsClosed: { true }) }
    defer { try? fm.removeItem(at: temporary) }

    do {
        try fm.createDirectory(at: temporary, withIntermediateDirectories: true)
        let standIn = temporary.appendingPathComponent("WowClassic")
        try fm.copyItem(at: URL(fileURLWithPath: "/bin/sleep"), to: standIn)
        let game = Process()
        game.executableURL = standIn
        game.arguments = ["20"]
        try game.run()
        defer { if game.isRunning { game.terminate(); game.waitUntilExit() } }
        let visibleWhileRunning = try MacWoWProcesses.runningPIDs()
        check(visibleWhileRunning.contains(game.processIdentifier), "native process guard finds a bare WowClassic without a window")
        game.terminate()
        game.waitUntilExit()
        let afterExit = try MacWoWProcesses.runningPIDs()
        check(!afterExit.contains(game.processIdentifier), "native process guard observes the stand-in exit")
        check(MacWoWProcesses.isGameExecutable("/Game/World of Warcraft")
              && MacWoWProcesses.isGameExecutable("/Game/WowClassicEra")
              && !MacWoWProcesses.isGameExecutable("/Game/World of Warcraft Launcher")
              && !MacWoWProcesses.isGameExecutable("/Game/World of Warcraft Updater")
              && !MacWoWProcesses.isGameExecutable("/Game/Battle.net"),
              "native executable matching recognizes game editions and leaves launchers and updaters alone")
        let placeholder = "-- packaged fixture\n"
        try put(placeholder, at: target)
        try put("## Interface: 16001\n## Version: 2.1.5\nCore\\ForeverState.lua\n", at: addon.appendingPathComponent("Offhand_Forever.toc"))
        let account = saved("Primary")
        let a = saved("Primary/Realm/Alpha"), b = saved("Primary/Realm/Beta")
        let accountText = "OffhandDB = {foreverPersistenceRevision=41,profiles={Default={enabled=true,marker=\"mac-account\"}}}"
        let alpha = "OffhandCharDB = {characterGUID=\"Player-TEST-ALPHA\",marker=\"alpha\",activeProfile=\"Default\"}"
        let beta = "OffhandCharDB = {characterGUID=\"Player-TEST-BETA\",marker=\"beta\",activeProfile=\"Default\"}"
        let invalid = saved("Broken")
        try put("OffhandDB = {marker='other-account'}", at: saved("Old"))
        try stamp(saved("Old"), 10)
        try put("OffhandCharDB={characterGUID='other-character'}", at: saved("Old/AnotherRealm/Character"))
        try put("\u{feff}-- WoW fixture\r\n" + accountText, at: account)
        try stamp(account, 20)
        try put("OffhandDB = {", at: invalid)
        try stamp(invalid, 30)
        try put(alpha, at: a)
        try put(beta, at: b)

        refused("Forever snapshot requires all games closed") {
            _ = try ForeverRecovery.snapshot(in: root, allClientsClosed: { false })
        }
        refused("Forever snapshot rejects a different edition") {
            _ = try ForeverRecovery.snapshot(in: temporary.appendingPathComponent("_retail_"), allClientsClosed: { true })
        }
        var reads = 0
        refused("Forever snapshot cancels when a game starts during preparation") {
            _ = try ForeverRecovery.snapshot(in: root) { reads += 1; return reads == 1 }
        }
        var inventoryChecks = 0
        refused("Forever snapshot preserves the previous bridge when the final process inventory is unreadable") {
            _ = try ForeverRecovery.snapshot(in: root) {
                inventoryChecks += 1
                if inventoryChecks == 2 { throw CocoaError(.fileReadUnknown) }
                return true
            }
        }
        refused("pausing after preparation cancels the final Forever publication") {
            _ = try ForeverRecovery.snapshot(in: root, publishIfAllowed: { _ in throw CancellationError() },
                                            allClientsClosed: { true })
        }
        let lateCharacter = saved("Primary/Realm/Arrived")
        var finalChecks = 0, reachedPublish = false
        refused("revalidate the source inventory after the final game and monitoring check") {
            _ = try ForeverRecovery.snapshot(in: root, publishIfAllowed: { publish in
                reachedPublish = true
                try publish()
            }, allClientsClosed: {
                finalChecks += 1
                if finalChecks == 2 { try put(alpha, at: lateCharacter) }
                return true
            })
        }
        check(finalChecks == 2 && !reachedPublish, "late character changes stop the worker before the rename")
        try fm.removeItem(at: lateCharacter)
        let preserved = try Data(contentsOf: target)
        check(preserved == Data(placeholder.utf8) && !fm.fileExists(atPath: backup.path),
              "cancelled snapshots leave the bridge and backup intact")
        let firstResult = try snapshot()
        let first = try Data(contentsOf: target)
        let lua = String(decoding: first, as: UTF8.self)
        let firstBackup = try Data(contentsOf: backup)
        check(firstResult.contains("2 character records") && firstBackup == Data(placeholder.utf8),
              "published snapshot backs up the previous bridge and reports both characters")
        check(lua.contains("mac-account") && lua.contains("Player-TEST-ALPHA") && lua.contains("Player-TEST-BETA")
              && !lua.contains("other-account") && !lua.contains("other-character"),
              "newest valid account is selected and only its characters are included")
        check(lua.contains("offhandForeverRecoveryVersion") && lua.contains("character.characterGUID == guid"),
              "Forever bridge guards consumed versions and matches the active character")
        check(lua.contains("OffhandForeverStateBridgeVersion = \"92ee776a58c285b158328901f03644660b629fd877030afe3ab214e7111612f8\""),
              "Forever payload hash matches the Linux 0.8.4 producer on the same two characters")
        let targetTime = try fm.attributesOfItem(atPath: target.path)[.modificationDate] as? Date
        let alsoCurrent = try snapshot()
        let sameTime = try fm.attributesOfItem(atPath: target.path)[.modificationDate] as? Date
        let sameBackup = try Data(contentsOf: backup)
        check(alsoCurrent.contains("current") && targetTime == sameTime && sameBackup == firstBackup,
              "unchanged data leaves the bridge and backup alone")
        if let path = ProcessInfo.processInfo.environment["OFFHAND_FOREVER_TEST_OUTPUT"] {
            // Only the deterministic test bytes from this temporary installation are exported.
            try first.write(to: URL(fileURLWithPath: path), options: .atomic)
        }

        for malformed in [
            "OffhandCharDB = {}", // valid table followed by another assignment
            "OffhandCharDB = {marker = someValue}", "OffhandCharDB = {unfinished =",
            "OffhandCharDB = {[nil]=1}", "OffhandCharDB = {end=1}",
            "OffhandCharDB = {1.2.3}", "OffhandCharDB = " + String(repeating: "{", count: 104) + String(repeating: "}", count: 104)
        ].enumerated() {
            let text = malformed.offset == 0 ? malformed.element + "\nOtherVariable={}" : malformed.element
            try put(text, at: b)
            refused("refuse malformed character fixture \(malformed.offset)") { _ = try snapshot() }
        }
        let afterInvalid = try Data(contentsOf: target), backupAfterInvalid = try Data(contentsOf: backup)
        check(first == afterInvalid && firstBackup == backupAfterInvalid, "invalid character preserves the complete previous snapshot and backup")
        let handle = try FileHandle(forWritingTo: b)
        try handle.truncate(atOffset: 16 * 1024 * 1024 + 1)
        try handle.close()
        refused("refuse oversized character data") { _ = try snapshot() }
        try put(beta, at: b)

        // Exercise the lock with a second invocation during preparation in the same process.
        var calls = 0, concurrentRefused = false
        _ = try ForeverRecovery.snapshot(in: root) {
            calls += 1
            if calls == 2 {
                do { _ = try snapshot() } catch { concurrentRefused = true }
            }
            return true
        }
        check(concurrentRefused, "simultaneous requests for one installation are serialized or refused")

        try put("OffhandCharDB={characterGUID='Player-TEST-BETA', marker='changed'}", at: b)
        calls = 0
        refused("preserve a bridge replaced by another process during preparation") {
            _ = try ForeverRecovery.snapshot(in: root) {
                calls += 1
                if calls == 2 { try? put("-- intervening update", at: target) }
                return true
            }
        }
        let alternate = try Data(contentsOf: target), backupAfterRace = try Data(contentsOf: backup)
        check(alternate == Data("-- intervening update".utf8) && backupAfterRace == firstBackup,
              "raced bridge publication preserves the intervening bytes and prior backup")
        let changed = try snapshot()
        let changedData = try Data(contentsOf: target), changedBackup = try Data(contentsOf: backup)
        check(changed.contains("2 character records") && changedData != first && changedBackup == alternate,
              "next permitted refresh rotates the exact previous bridge")

        calls = 0
        refused("cancel if a SavedVariables file changes during preparation") {
            _ = try ForeverRecovery.snapshot(in: root) {
                calls += 1
                if calls == 2 { try? put(beta, at: b) }
                return true
            }
        }
        let unchangedAfterRace = try Data(contentsOf: target)
        let untouchedAccount = try String(contentsOf: account, encoding: .utf8)
        let untouchedChar = try String(contentsOf: a, encoding: .utf8)
        check(unchangedAfterRace == changedData && untouchedAccount.hasSuffix(accountText) && untouchedChar == alpha,
              "recovery only reads the account and character files")

        try fm.removeItem(at: backup)
        let external = temporary.appendingPathComponent("outside-backup")
        try put("outside", at: external)
        try fm.createSymbolicLink(at: backup, withDestinationURL: external)
        refused("refuse a linked backup destination") { _ = try snapshot() }
        let outsideBytes = try Data(contentsOf: external)
        check(outsideBytes == Data("outside".utf8), "a linked file outside the client is left intact")
    } catch {
        check(false, "Forever recovery checks: \(error.localizedDescription)")
    }
}
