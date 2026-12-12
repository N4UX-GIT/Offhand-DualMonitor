import Foundation

public struct SourceDisplayError: LocalizedError {
    private let message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}

public struct SourceDisplayMode {
    public let width: Int
    public let height: Int
    public var resolution: String { "\(width)x\(height)" }

    public init(width: Int, height: Int) throws {
        guard (960...16384).contains(width), (600...16384).contains(height) else {
            throw SourceDisplayError("Choose a width from 960 to 16384 and a height from 600 to 16384 pixels.")
        }
        self.width = width
        self.height = height
    }
}

public enum SourceDisplayRemoval {
    /// WindowServer can retain offscreen surfaces after a move. Only discard those
    /// extras when every AX window is accounted for by a distinct visible window.
    public static func framesToCheck(visible: [CGRect?], hidden: [CGRect?], accessibility: [CGRect]?) -> [CGRect?] {
        guard !hidden.isEmpty, let accessibility, !accessibility.isEmpty,
              accessibility.count == visible.count else { return visible + hidden }
        var unmatched = visible
        for frame in accessibility {
            guard let index = unmatched.firstIndex(of: frame), unmatched.lastIndex(of: frame) == index
            else { return visible + hidden }
            unmatched.remove(at: index)
        }
        return visible
    }

    public static func check(bounds: CGRect, isMain: Bool, screenCount: Int, windowsByGame: [[CGRect?]]) throws {
        guard !isMain, screenCount > 1 else {
            throw SourceDisplayError("Choose another display as the main display before disconnecting the source.")
        }
        guard !bounds.isEmpty, !bounds.isInfinite else { throw SourceDisplayError("Cannot verify the source display bounds.") }
        for windows in windowsByGame {
            guard !windows.isEmpty else { throw SourceDisplayError("Show or exit the running WoW client before disconnecting.") }
            for window in windows {
                guard let frame = window, !frame.isEmpty, !frame.isInfinite else {
                    throw SourceDisplayError("Cannot verify a WoW window. Show all WoW windows or exit WoW, then retry Disconnect Source.")
                }
                guard frame.intersection(bounds).isEmpty else {
                    throw SourceDisplayError("Restore WoW to a physical display or move it fully off the source, then disconnect.")
                }
            }
        }
    }
}

/// Keep the identity across disconnects and app restarts. A missing file is the only reason to allocate one.
public enum VirtualDisplayIdentity {
    public static func read(from url: URL) throws -> UUID? {
        do {
            let bytes = try Data(contentsOf: url)
            guard let text = String(data: bytes, encoding: .utf8), let id = UUID(uuidString: text),
                  text == id.uuidString else { throw SourceDisplayError("Cannot read the saved virtual display identity.") }
            return id
        } catch let error as NSError where
            (error.domain == NSCocoaErrorDomain && error.code == CocoaError.fileReadNoSuchFile.rawValue) ||
            (error.domain == NSPOSIXErrorDomain && error.code == Int(POSIXErrorCode.ENOENT.rawValue)) { return nil }
    }

    /// Caller holds the source directory lock across this read and atomic publication.
    public static func acquire(at url: URL) throws -> UUID {
        if let saved = try read(from: url) { return saved }
        let id = UUID()
        try Data(id.uuidString.utf8).write(to: url, options: .atomic)
        return id
    }
}

public struct DisplayInventory {
    public let names: [String]
    public let tagIDs: [String: UInt32]
    public let duplicateNames: Set<String>
    public let structured: Bool

    public init(names: [String], tagIDs: [String: UInt32], duplicateNames: Set<String>, structured: Bool) {
        self.names = names
        self.tagIDs = tagIDs
        self.duplicateNames = duplicateNames
        self.structured = structured
    }
}

public struct ManagedVirtualDisplay {
    public let name: String
    private let command: ([String]) throws -> String
    private let pause: () -> Void
    private let ready: (UInt32, SourceDisplayMode) -> Bool
    private let configureDisplay: (UInt32, SourceDisplayMode) -> Void
    private let checkRemoval: (UInt32) throws -> Void
    private let online: (UInt32) -> Bool

    /// All commands run serially off the UI thread. The owner holds its operation lock throughout.
    public init(id: UUID, command: @escaping ([String]) throws -> String,
                ready: @escaping (UInt32, SourceDisplayMode) -> Bool,
                checkRemoval: @escaping (UInt32) throws -> Void, online: @escaping (UInt32) -> Bool,
                configureDisplay: @escaping (UInt32, SourceDisplayMode) -> Void = { _, _ in },
                pause: @escaping () -> Void = { Thread.sleep(forTimeInterval: 0.5) }) {
        self.name = "Offhand-" + id.uuidString
        self.command = command
        self.ready = ready
        self.configureDisplay = configureDisplay
        self.checkRemoval = checkRemoval
        self.online = online
        self.pause = pause
    }

    private enum ParsedEntry {
        case display(name: String, tagID: UInt32?)
        case ignored
    }

    private static func sanitizedExcerpt(_ text: String) -> String {
        let collapsed = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return String(collapsed.prefix(120))
    }

    private static func parseTagID(_ raw: Any?) -> UInt32? {
        if let n = raw as? UInt32, n > 0 { return n }
        if let n = raw as? Int, n > 0, let u = UInt32(exactly: n) { return u }
        if let n = raw as? NSNumber, n.int64Value > 0, let u = UInt32(exactly: n.int64Value) { return u }
        if let s = raw as? String, let u = UInt32(s.trimmingCharacters(in: .whitespacesAndNewlines)), u > 0 { return u }
        return nil
    }

    private static func extractIdentifierEntry(_ dict: [String: Any]) -> ParsedEntry? {
        if (dict["deviceType"] as? String) == "DisplayGroup", dict["name"] is String {
            return .ignored
        }
        guard let rawName = dict["name"] as? String else { return nil }
        let trimmedName = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return nil }
        let identifierKeys = ["UUID", "uuid", "displayID", "tagID", "type", "deviceType",
                              "productName", "alphanumericSerial", "serial"]
        guard identifierKeys.contains(where: { dict[$0] != nil }) else { return nil }
        let tag = parseTagID(dict["tagID (VirtualScreen)"]) ?? parseTagID(dict["tagID"])
        return .display(name: trimmedName, tagID: tag)
    }

    private static func splitTopLevelJSONObjects(_ text: String) -> [String]? {
        var objects: [String] = []
        var depth = 0
        var inString = false
        var escaped = false
        var sawComma = false
        var startIndex: String.Index?

        for idx in text.indices {
            let ch = text[idx]
            if inString {
                if escaped {
                    escaped = false
                } else if ch == "\\" {
                    escaped = true
                } else if ch == "\"" {
                    inString = false
                }
                continue
            }
            if ch == "\"" {
                guard depth > 0 else { return nil }
                inString = true
            } else if ch == "{" {
                if depth == 0 {
                    sawComma = false
                    startIndex = idx
                }
                depth += 1
            } else if ch == "}" {
                guard depth > 0 else { return nil }
                depth -= 1
                if depth == 0, let start = startIndex {
                    objects.append(String(text[start...idx]))
                    startIndex = nil
                }
            } else if depth == 0 {
                if ch == "," {
                    guard !objects.isEmpty && !sawComma else { return nil }
                    sawComma = true
                } else if !ch.isWhitespace {
                    return nil
                }
            }
        }
        guard depth == 0, !inString, !sawComma, objects.count >= 2 else { return nil }
        return objects
    }

    private static func buildInventory(entries: [(name: String, tagID: UInt32?)], structured: Bool) -> DisplayInventory {
        var names: [String] = []
        var tagIDs: [String: UInt32] = [:]
        var seen: Set<String> = []
        var duplicates: Set<String> = []
        for entry in entries {
            names.append(entry.name)
            if !seen.insert(entry.name).inserted {
                duplicates.insert(entry.name)
                tagIDs.removeValue(forKey: entry.name)
            } else if let tag = entry.tagID {
                tagIDs[entry.name] = tag
            }
        }
        return DisplayInventory(names: names, tagIDs: tagIDs, duplicateNames: duplicates, structured: structured)
    }

    public static func parseInventory(_ text: String) throws -> DisplayInventory {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw SourceDisplayError("BetterDisplay returned an empty display inventory.")
        }

        if let obj = try? JSONSerialization.jsonObject(with: Data(trimmed.utf8)) {
            if let root = obj as? [String: Any], root["summary"] != nil {
                guard let summary = root["summary"] as? [String: Any],
                      summary["coverage"] as? String == "complete",
                      summary["outcome"] as? String == "allSucceeded",
                      let results = root["results"] as? [[String: Any]],
                      !results.isEmpty else {
                    let summary = root["summary"] as? [String: Any]
                    let outcome = summary?["outcome"] as? String ?? "unknown"
                    let coverage = summary?["coverage"] as? String ?? "unknown"
                    let incomplete = (summary?["incompleteFeatures"] as? [String])?.joined(separator: ",") ?? ""
                    let incompleteSuffix = incomplete.isEmpty ? "" : ", incomplete=\(incomplete)"
                    throw SourceDisplayError("BetterDisplay could not provide a complete display inventory (outcome=\(outcome), coverage=\(coverage)\(incompleteSuffix)).")
                }
                let entries = try results.map { row -> (name: String, tagID: UInt32?) in
                    let target = row["target"] as? [String: Any]
                    let value = row["value"] as? [String: Any]
                    guard let rawName = target?["name"] as? String ?? value?["name"] as? String ?? row["name"] as? String,
                          !rawName.isEmpty else {
                        throw SourceDisplayError("BetterDisplay returned an unrecognized display inventory.")
                    }
                    let tag = parseTagID(target?["tagID"]) ?? parseTagID(value?["tagID"]) ?? parseTagID(row["tagID"])
                    return (rawName, tag)
                }
                return buildInventory(entries: entries, structured: true)
            }

            if let single = obj as? [String: Any] {
                switch extractIdentifierEntry(single) {
                case .display(let name, let tag):
                    return buildInventory(entries: [(name, tag)], structured: false)
                case .ignored, nil:
                    break
                }
            }

            if let array = obj as? [[String: Any]], !array.isEmpty {
                var entries: [(name: String, tagID: UInt32?)] = []
                var valid = true
                for item in array {
                    switch extractIdentifierEntry(item) {
                    case .display(let name, let tag):
                        entries.append((name, tag))
                    case .ignored:
                        continue
                    case nil:
                        valid = false
                    }
                    if !valid { break }
                }
                if valid && !entries.isEmpty {
                    return buildInventory(entries: entries, structured: false)
                }
            }
        }

        if let chunks = splitTopLevelJSONObjects(trimmed) {
            var entries: [(name: String, tagID: UInt32?)] = []
            var valid = true
            for chunk in chunks {
                guard let obj = try? JSONSerialization.jsonObject(with: Data(chunk.utf8)) as? [String: Any],
                      let parsed = extractIdentifierEntry(obj) else {
                    valid = false
                    break
                }
                switch parsed {
                case .display(let name, let tag):
                    entries.append((name, tag))
                case .ignored:
                    continue
                }
            }
            if valid && !entries.isEmpty {
                return buildInventory(entries: entries, structured: false)
            }
        }

        throw SourceDisplayError("BetterDisplay could not provide a complete display inventory. Response: \(sanitizedExcerpt(trimmed))")
    }

    public static func probeInventory(command: ([String]) throws -> String) throws -> DisplayInventory {
        do {
            let output = try command(["get", "-identifiers", "-json"])
            return try parseInventory(output)
        } catch let error as SourceDisplayError where (error.errorDescription ?? "").contains("BetterDisplay rejected") {
            let fallback = try command(["get", "-identifiers"])
            return try parseInventory(fallback)
        }
    }

    private func definitionTag() throws -> (tag: UInt32, structured: Bool)? {
        // Inventory can establish absence. A failed targeted query alone cannot.
        let inventory = try Self.probeInventory(command: command)
        guard inventory.names.contains(name) else { return nil }
        do {
            let value = try command(["get", "-type=VirtualScreen", "-objectType=virtualScreen", "-name=" + name, "-identifier=tagID"])
            if let tag = UInt32(value), tag > 0 { return (tag, inventory.structured) }
        } catch {
            if inventory.structured {
                throw SourceDisplayError("Cannot identify a unique Offhand virtual display definition.")
            }
        }
        if !inventory.structured {
            if let value = try? command(["get", "-type=VirtualScreen", "-name=" + name, "-identifier=tagID"]),
               let tag = UInt32(value), tag > 0 {
                return (tag, false)
            }
            if !inventory.duplicateNames.contains(name), let tag = inventory.tagIDs[name] {
                return (tag, false)
            }
        }
        throw SourceDisplayError("Cannot identify a unique Offhand virtual display definition.")
    }

    private func definition(_ op: String, _ tag: UInt32, _ features: [String], structured: Bool) throws -> String {
        do {
            return try command([op, "-type=VirtualScreen", "-objectType=virtualScreen", "-name=" + name, "-tagID=\(tag)"] + features)
        } catch let error as SourceDisplayError where !structured && (error.errorDescription ?? "").contains("BetterDisplay rejected") {
            return try command([op, "-type=VirtualScreen", "-name=" + name, "-tagID=\(tag)"] + features)
        }
    }

    private func connected(_ tag: UInt32, structured: Bool) throws -> Bool {
        switch try definition("get", tag, ["-connected"], structured: structured) {
        case "on": return true
        case "off": return false
        default: throw SourceDisplayError("BetterDisplay could not confirm the connection state.")
        }
    }

    private func screen(_ feature: String, structured: Bool) throws -> String {
        do {
            return try command(["get", "-type=VirtualScreen", "-objectType=display", "-name=" + name, feature])
        } catch let error as SourceDisplayError where !structured && (error.errorDescription ?? "").contains("BetterDisplay rejected") {
            return try command(["get", "-type=VirtualScreen", "-name=" + name, feature])
        }
    }

    private func displayID(structured: Bool) throws -> UInt32 {
        guard let id = UInt32(try screen("-identifier=displayID", structured: structured)), id > 0 else {
            throw SourceDisplayError("Cannot identify the connected Offhand display.")
        }
        return id
    }

    private func setDisplayMode(_ mode: SourceDisplayMode, structured: Bool) {
        do {
            _ = try command(["set", "-type=VirtualScreen", "-objectType=display", "-name=" + name,
                             "-resolution=" + mode.resolution, "-hiDPI=off"])
        } catch let error as SourceDisplayError where !structured && (error.errorDescription ?? "").contains("BetterDisplay rejected") {
            _ = try? command(["set", "-type=VirtualScreen", "-name=" + name,
                              "-resolution=" + mode.resolution, "-hiDPI=off"])
        } catch {
        }
    }

    private func waitForMode(_ mode: SourceDisplayMode, tag: UInt32, structured: Bool, allowConfigure: Bool) throws -> UInt32 {
        let deadline = ProcessInfo.processInfo.systemUptime + 8
        var configured = false
        for attempt in 0..<16 {
            if (try? connected(tag, structured: structured)) == true,
               let id = try? displayID(structured: structured) {
                let matchesCore = ready(id, mode)
                let providerRes = try? screen("-resolution", structured: structured)
                if matchesCore, (providerRes == mode.resolution || (configured && providerRes == nil)) {
                    return id
                }
                if allowConfigure && !configured {
                    configured = true
                    setDisplayMode(mode, structured: structured)
                    configureDisplay(id, mode)
                    if ready(id, mode) {
                        let updatedRes = try? screen("-resolution", structured: structured)
                        if updatedRes == nil || updatedRes == mode.resolution { return id }
                    }
                }
            }
            if ProcessInfo.processInfo.systemUptime >= deadline { break }
            if attempt < 15 { pause() }
        }
        throw SourceDisplayError("The provider and macOS did not confirm an extended \(mode.resolution) display at 1×. If already connected, disconnect before changing size.")
    }

    public func connect(_ mode: SourceDisplayMode) throws -> UInt32 {
        let existing = try definitionTag()
        if let existing, try connected(existing.tag, structured: existing.structured) {
            return try waitForMode(mode, tag: existing.tag, structured: existing.structured, allowConfigure: false)
        }
        let settings = ["-useResolutionList=on", "-resolutionList=" + mode.resolution, "-virtualScreenHiDPI=off"]
        do {
            let tag: UInt32
            let structured: Bool
            if let existing {
                tag = existing.tag
                structured = existing.structured
                _ = try definition("set", tag, settings, structured: structured)
            } else {
                _ = try command(["create", "-type=VirtualScreen", "-virtualScreenName=" + name] + settings)
                var created: (tag: UInt32, structured: Bool)?
                for attempt in 0..<8 {
                    if let found = try definitionTag() { created = found; break }
                    if attempt < 7 { pause() }
                }
                guard let created else { throw SourceDisplayError("The new definition is not visible yet.") }
                tag = created.tag
                structured = created.structured
            }
            _ = try definition("set", tag, ["-connected=on"], structured: structured)
            return try waitForMode(mode, tag: tag, structured: structured, allowConfigure: true)
        } catch {
            let cause = error.localizedDescription
            do { try disconnect() }
            catch { throw SourceDisplayError(cause + " Cleanup needs attention. " + error.localizedDescription) }
            throw SourceDisplayError(cause + " The provider currently reports no connected Offhand source.")
        }
    }

    public func disconnect() throws {
        guard let found = try definitionTag() else { return }
        let tag = found.tag
        let structured = found.structured
        guard try connected(tag, structured: structured) else {
            if let id = try? displayID(structured: structured), online(id) {
                throw SourceDisplayError("macOS still lists the source. Wait and retry Disconnect.")
            }
            return
        }
        let id = try displayID(structured: structured)
        try checkRemoval(id)
        // A lost command reply can follow a successful disconnect. Both readbacks decide the result.
        var detail = ""
        do { _ = try definition("set", tag, ["-connected=off"], structured: structured) }
        catch { detail = " " + error.localizedDescription }
        let deadline = ProcessInfo.processInfo.systemUptime + 12
        var lastStateDesc = "unknown"
        var lastOnline = true
        for attempt in 0..<24 {
            let state = try? connected(tag, structured: structured)
            let stillOnline = online(id)
            lastStateDesc = state.map { $0 ? "on" : "off" } ?? "nil"
            lastOnline = stillOnline
            if !stillOnline {
                if state == false { return }
                if !structured && state == nil && (try? displayID(structured: structured)) == nil {
                    return
                }
            }
            if ProcessInfo.processInfo.systemUptime >= deadline { break }
            if attempt < 23 { pause() }
        }
        throw SourceDisplayError("Disconnection is unconfirmed (connected=\(lastStateDesc), online=\(lastOnline)). Check the Offhand source and retry Disconnect." + detail)
    }
}
