import CryptoKit
import Darwin
import Foundation

public enum ForeverRecovery {
    private enum Problem: String, LocalizedError {
        case installation = "Select the Forever installation with Offhand and its saved account data."
        case running = "Close all WoW clients before creating a Forever recovery snapshot."
        case noAccount = "No valid account SavedVariables were found for this Forever installation."
        case character = "A character's SavedVariables could not be read as a complete table. The snapshot was preserved."
        case changed = "The recovery files changed during preparation. Try again after WoW exits."
        case busy = "Another process is preparing the Forever recovery snapshot."
        case file = "The recovery path must use regular files within the selected installation."
        case size = "The Forever recovery data exceeds the 16 MiB snapshot limit."
        var errorDescription: String? { rawValue }
    }

    private struct Source: Equatable {
        let file: URL
        let modified: Date
        let size: Int
        let inode: UInt64
    }

    /// The caller supplies a fresh process inventory, including clients with no visible window.
    public static func snapshot(in wowFolder: URL, allClientsClosed: () throws -> Bool) throws -> String {
        try snapshot(in: wowFolder, publishIfAllowed: { try $0() }, allClientsClosed: allClientsClosed)
    }

    public static func snapshot(in wowFolder: URL,
                                publishIfAllowed: (_ publish: () throws -> Void) throws -> Void,
                                allClientsClosed: () throws -> Bool) throws -> String {
        let root = wowFolder.resolvingSymlinksInPath().standardizedFileURL
        guard root.lastPathComponent.lowercased() == "_forever_" else { throw Problem.installation }
        guard try allClientsClosed() else { throw Problem.running }
        let install = AddonInstall(wowFolder: root)
        let core = install.coreFolder
        let accounts = root.appendingPathComponent("WTF/Account", isDirectory: true)
        try requireLocalPath(core)
        try requireLocalPath(accounts)
        guard install.status().installed, loadsBridge(install.addonFolder) else { throw Problem.installation }

        // Lock the existing directory rather than the bridge inode (atomic replacement changes that inode).
        let directory = open(core.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard directory >= 0 else { throw Problem.installation }
        defer { close(directory) }
        guard flock(directory, LOCK_EX | LOCK_NB) == 0 else { throw Problem.busy }

        let target = core.appendingPathComponent("ForeverState.lua")
        let backup = target.appendingPathExtension("bak")
        let previous = try source(target)
        let previousBackup = try source(backup)
        let candidates = try accountFiles(in: accounts)
        var chosen: Source?
        var payload = Data()
        for candidate in candidates {
            if let table = try? readTable(candidate, name: "OffhandDB") {
                chosen = candidate
                payload = table
                break
            }
        }
        guard let chosen = chosen else { throw Problem.noAccount }
        let account = chosen.file.deletingLastPathComponent().deletingLastPathComponent()
        let characters = try characterFiles(in: account)
        payload.append(contentsOf: "OffhandForeverCharacterRecovery = {schema=1, characters={}}\n".utf8)
        for file in characters {
            let record: Data
            do { record = try readTable(file, name: "OffhandCharDB") }
            catch SavedVariableTable.Invalid.size { throw Problem.size }
            catch { throw Problem.character }
            payload.append(contentsOf: "do\nlocal OffhandCharDB\n".utf8)
            guard payload.count + record.count <= SavedVariableTable.limit else { throw Problem.size }
            payload.append(record)
            payload.append(contentsOf: "table.insert(OffhandForeverCharacterRecovery.characters, OffhandCharDB)\nend\n".utf8)
        }
        guard payload.count <= SavedVariableTable.limit else { throw Problem.size }
        let generated = bridge(payload: payload)
        let unchanged = previous?.size == generated.count && (try? Data(contentsOf: target)) == generated

        // Stage on the same volume. FileManager can then replace the existing bridge and retain its old bytes as .bak.
        let temporary = core.appendingPathComponent(".Offhand-Forever-" + UUID().uuidString + ".tmp")
        if !unchanged { try generated.write(to: temporary, options: .withoutOverwriting) }
        defer { if !unchanged { try? FileManager.default.removeItem(at: temporary) } }

        guard try allClientsClosed() else { throw Problem.running }
        try requireLocalPath(core)
        try requireLocalPath(accounts)
        guard try candidates == accountFiles(in: accounts), try characters == characterFiles(in: account),
              try previous == source(target), try previousBackup == source(backup) else { throw Problem.changed }
        if unchanged { return "The Forever recovery snapshot is current." }
        try publishIfAllowed {
            // Verify the two destination files inside the publication lock.
            guard try previous == source(target), try previousBackup == source(backup) else { throw Problem.changed }
            if previous != nil {
                _ = try FileManager.default.replaceItemAt(target, withItemAt: temporary,
                    backupItemName: backup.lastPathComponent, options: [.withoutDeletingBackupItem])
            } else {
                try FileManager.default.moveItem(at: temporary, to: target)
            }
        }
        let noun = characters.count == 1 ? "character record" : "character records"
        return "Saved the Forever account layout and \(characters.count) \(noun)."
    }

    private static func loadsBridge(_ folder: URL) -> Bool {
        for name in ["Offhand_Forever.toc", "Offhand.toc"] {
            let url = folder.appendingPathComponent(name)
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            return text.split(whereSeparator: \.isNewline).contains {
                $0.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "\\", with: "/")
                    .lowercased() == "core/foreverstate.lua"
            }
        }
        return false
    }

    private static func requireLocalPath(_ url: URL) throws {
        guard url.resolvingSymlinksInPath().standardizedFileURL.path == url.standardizedFileURL.path else {
            throw Problem.file
        }
    }

    private static func source(_ url: URL) throws -> Source? {
        try requireLocalPath(url)
        let attributes: [FileAttributeKey: Any]
        do { attributes = try FileManager.default.attributesOfItem(atPath: url.path) }
        catch let error as NSError where error.domain == NSCocoaErrorDomain &&
            (error.code == NSFileReadNoSuchFileError || error.code == NSFileNoSuchFileError) { return nil }
        guard attributes[.type] as? FileAttributeType == .typeRegular,
              let date = attributes[.modificationDate] as? Date,
              let size = attributes[.size] as? NSNumber, let inode = attributes[.systemFileNumber] as? NSNumber
        else { throw Problem.file }
        return Source(file: url, modified: date, size: size.intValue, inode: inode.uint64Value)
    }

    private static func directories(_ folder: URL) throws -> [URL] {
        let urls = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey],
                                                               options: [.skipsHiddenFiles])
        return try urls.filter {
            guard try $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else { return false }
            try requireLocalPath($0)
            return true
        }.sorted { $0.path < $1.path }
    }

    private static func accountFiles(in root: URL) throws -> [Source] {
        try directories(root).compactMap { try source($0.appendingPathComponent("SavedVariables/Offhand.lua")) }
            .sorted { $0.modified == $1.modified ? $0.file.path < $1.file.path : $0.modified > $1.modified }
    }

    private static func characterFiles(in account: URL) throws -> [Source] {
        var result: [Source] = []
        for realm in try directories(account) where realm.lastPathComponent.lowercased() != "savedvariables" {
            for character in try directories(realm) {
                if let file = try source(character.appendingPathComponent("SavedVariables/Offhand.lua")) { result.append(file) }
            }
        }
        return result
    }

    private static func readTable(_ source: Source, name: String) throws -> Data {
        guard source.size <= SavedVariableTable.limit else { throw SavedVariableTable.Invalid.size }
        let handle = try FileHandle(forReadingFrom: source.file)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: SavedVariableTable.limit + 1) ?? Data()
        guard data.count == source.size else { throw Problem.changed }
        return try SavedVariableTable(data).assignment(to: name)
    }

    private static func bridge(payload: Data) -> Data {
        let version = SHA256.hash(data: payload).map { String(format: "%02x", $0) }.joined()
        let header = """
        -- Generated by Offhand Companion from closed-game Forever SavedVariables.
        local build = select(4, GetBuildInfo())
        if type(build) == "number" and build >= 16000 and build < 17000 then
        OffhandForeverStateBridgeVersion = "\(version)"
        local key = "offhandForeverRecoveryVersion"
        local register = RegisterCVar or (C_CVar and C_CVar.RegisterCVar)
        if register then pcall(register, key, "") end
        local get = GetCVar or (C_CVar and C_CVar.GetCVar)
        if not get or tostring(get(key) or "") ~= OffhandForeverStateBridgeVersion then
        """
        let footer = """
        local guid = UnitGUID and UnitGUID("player")
        if type(guid) == "string" and guid ~= "" then
            for _, character in ipairs(OffhandForeverCharacterRecovery.characters) do
                if character.characterGUID == guid then OffhandCharDB = character; break end
            end
        end
        end
        end
        """
        var bytes = Data((header + "\n").utf8)
        bytes.append(payload)
        bytes.append(contentsOf: (footer + "\n").utf8)
        return bytes
    }
}
