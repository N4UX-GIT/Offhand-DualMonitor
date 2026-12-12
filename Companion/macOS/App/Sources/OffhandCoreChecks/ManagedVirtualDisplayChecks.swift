import Foundation
import OffhandCore

private final class FakeDisplayProvider {
    let id = UUID()
    var name: String { "Offhand-" + id.uuidString }
    var exists = false, on = false, online = false, extended = true, keepOnline = false
    var blocked = false, partialInventory = false, duplicateTag = false, failAfterCreate = false
    var loseOffReply = false
    var legacyInventory = false
    var failConnectedAfterOff = false
    var bootsInHiDPI = false, configuredLoDPI = false
    var delayedMode = 0
    var resolution = ""
    var mutations: [[String]] = []
    var selectorMismatch = false

    func source() -> ManagedVirtualDisplay {
        ManagedVirtualDisplay(id: id, command: execute, ready: { id, _ in id == 9 && self.online && self.extended },
            checkRemoval: { id in
                if self.blocked || id != 9 { throw SourceDisplayError("Source occupied") }
            }, online: { $0 == 9 && self.online }, configureDisplay: { id, mode in
                if id == 9 && self.bootsInHiDPI {
                    self.configuredLoDPI = true
                    self.extended = true
                    self.resolution = mode.resolution
                }
            }, pause: {})
    }

    private func execute(_ args: [String]) throws -> String {
        if args == ["get", "-identifiers", "-json"] {
            if legacyInventory { throw SourceDisplayError("BetterDisplay rejected") }
            let names = ["Another virtual display"] + (exists ? [name] : [])
            let rows = names.map { ["target": ["name": $0]] }
            let info: [String: Any] = ["summary": ["coverage": partialInventory ? "partial" : "complete",
                                                    "outcome": "allSucceeded"], "results": rows]
            return String(decoding: try JSONSerialization.data(withJSONObject: info), as: UTF8.self)
        }
        if args == ["get", "-identifiers"] {
            let entries: [[String: Any]] = [
                ["name": "Another virtual display", "type": "VirtualScreen"],
                exists ? ["name": name, "type": "VirtualScreen", "tagID": 11] : nil
            ].compactMap { $0 }
            return String(decoding: try JSONSerialization.data(withJSONObject: entries), as: UTF8.self)
        }
        if args.first == "create" {
            guard !exists, args.contains("-virtualScreenName=" + name), args.contains("-type=VirtualScreen"),
                  args.contains("-virtualScreenHiDPI=off") else { throw SourceDisplayError("Unexpected create") }
            mutations.append(args)
            exists = true
            setMode(args)
            if failAfterCreate { on = true; online = true; throw SourceDisplayError("Create reply lost") }
            return ""
        }
        guard exists, args.contains("-type=VirtualScreen"), args.contains("-name=" + name) else {
            selectorMismatch = true
            throw SourceDisplayError("Unexpected target")
        }
        if args.contains("-objectType=display") {
            guard args.first == "get", on || online else { throw SourceDisplayError("No active display record") }
            if args.last == "-identifier=displayID" { return "9" }
            if args.last == "-resolution" {
                if delayedMode > 0 { delayedMode -= 1; return "0x0" }
                return resolution
            }
        } else if args.contains("-objectType=virtualScreen") {
            if args.first == "get" && args.last == "-identifier=tagID" { return duplicateTag ? "11\n12" : "11" }
            guard args.contains("-tagID=11") else { selectorMismatch = true; throw SourceDisplayError("Missing tag") }
            if args.first == "get", args.last == "-connected" {
                if failConnectedAfterOff && !on { throw SourceDisplayError("Transient v4 connected query error") }
                return on ? "on" : "off"
            }
            if args.first == "set" {
                mutations.append(args)
                if args.last == "-connected=on" {
                    on = true
                    online = true
                    if bootsInHiDPI {
                        extended = false
                        resolution = "1920x554"
                    }
                }
                else if args.last == "-connected=off" {
                    on = false
                    online = keepOnline
                    if loseOffReply { throw SourceDisplayError("Disconnect reply lost") }
                }
                else { setMode(args) }
                return ""
            }
        }
        throw SourceDisplayError("Unexpected arguments")
    }

    private func setMode(_ args: [String]) {
        if let option = args.first(where: { $0.hasPrefix("-resolutionList=") }) {
            resolution = String(option.dropFirst("-resolutionList=".count))
        }
    }
}

func checkManagedVirtualDisplay() {
    func rejects(_ body: () throws -> Void) -> Bool {
        do { try body(); return false } catch { return true }
    }
    do {
        let mode = try SourceDisplayMode(width: 4500, height: 1112)
        check(rejects { _ = try SourceDisplayMode(width: 0, height: 1080) }, "invalid source size")
        let fake = FakeDisplayProvider()
        fake.delayedMode = 2
        let service = fake.source()
        let id = try service.connect(mode)
        check(id == 9 && fake.on && fake.delayedMode == 0, "create and verify delayed source mode")
        let created = fake.mutations
        _ = try fake.source().connect(mode)
        check(created == fake.mutations, "a restarted Companion reuses the live source")
        let other = try SourceDisplayMode(width: 3840, height: 2160)
        check(rejects { _ = try service.connect(other) } && created == fake.mutations && fake.on,
              "a different requested mode preserves a previously connected source")
        fake.blocked = true
        check(rejects { try service.disconnect() } && fake.on && fake.mutations == created, "busy WoW prevents disconnect")
        fake.blocked = false
        fake.keepOnline = true
        check(rejects { try service.disconnect() } && !fake.on && fake.online, "provider off but macOS still online")
        check(rejects { try fake.source().disconnect() }, "retry checks lingering display")
        fake.online = false
        fake.keepOnline = false
        let count = fake.mutations.count
        try service.disconnect()
        check(fake.mutations.count == count, "disconnect twice is read-only")
        _ = try fake.source().connect(other)
        check(fake.resolution == other.resolution && fake.mutations.filter { $0.first == "create" }.count == 1,
              "reconfigure and reconnect the existing definition")
        fake.partialInventory = true
        let before = fake.mutations.count
        check(rejects { try service.disconnect() } && fake.mutations.count == before, "partial inventory refuses removal")
        fake.partialInventory = false
        fake.duplicateTag = true
        check(rejects { try service.disconnect() } && fake.mutations.count == before, "ambiguous target refuses removal")
        check(!fake.selectorMismatch, "all writes scoped to the owned definition")

        let wrong = FakeDisplayProvider()
        wrong.extended = false
        check(rejects { _ = try wrong.source().connect(mode) } && !wrong.on, "unusable new source rolls back")
        let partial = FakeDisplayProvider()
        partial.failAfterCreate = true
        check(rejects { _ = try partial.source().connect(mode) } && partial.exists && !partial.on,
              "recover from a provider failure after create takes effect")
        partial.failAfterCreate = false
        _ = try partial.source().connect(mode)
        check(partial.mutations.filter { $0.first == "create" }.count == 1, "partial creation retry reuses definition")

        let inUse = FakeDisplayProvider()
        inUse.extended = false
        inUse.blocked = true
        check(rejects { _ = try inUse.source().connect(mode) } && inUse.on, "cleanup preserves a newly occupied source")
        inUse.blocked = false
        try inUse.source().disconnect()
        check(!inUse.online, "cleanup can be retried after WoW leaves")

        let lost = FakeDisplayProvider()
        _ = try lost.source().connect(mode)
        lost.loseOffReply = true
        try lost.source().disconnect()
        check(!lost.online, "readback confirms disconnect even after its reply is lost")

        let legacyTransient = FakeDisplayProvider()
        legacyTransient.legacyInventory = true
        _ = try legacyTransient.source().connect(mode)
        legacyTransient.failConnectedAfterOff = true
        try legacyTransient.source().disconnect()
        check(!legacyTransient.online, "v4 disconnect succeeds when -connected transiently fails after display goes offline")

        let legacyStillOnline = FakeDisplayProvider()
        legacyStillOnline.legacyInventory = true
        _ = try legacyStillOnline.source().connect(mode)
        legacyStillOnline.keepOnline = true
        legacyStillOnline.failConnectedAfterOff = true
        check(rejects { try legacyStillOnline.source().disconnect() } && legacyStillOnline.online,
              "v4 disconnect still rejects while display remains online")

        let hidpi = FakeDisplayProvider()
        hidpi.bootsInHiDPI = true
        let hidpiMode = try SourceDisplayMode(width: 3840, height: 1108)
        let hidpiId = try hidpi.source().connect(hidpiMode)
        check(hidpiId == 9 && hidpi.configuredLoDPI && hidpi.resolution == "3840x1108" && hidpi.online,
              "auto-switches newly connected HiDPI virtual display to 1x LoDPI mode")
        let source = CGRect(x: -4500, y: 0, width: 4500, height: 1112)
        let safe = CGRect(x: 0, y: 50, width: 1920, height: 960)
        try SourceDisplayRemoval.check(bounds: source, isMain: false, screenCount: 2, windowsByGame: [[safe]])
        // Quartz coordinates for the upper primary monitor and the lower pair.
        let virtual = CGRect(x: 2560, y: -28, width: 3840, height: 1108)
        let restored = CGRect(x: 0, y: 166, width: 2560, height: 749)
        let lower = CGRect(x: 2056, y: 1155, width: 1920, height: 569)
        let oldWindow = CGRect(x: 2560, y: -28, width: 3834, height: 1108)
        for physical in [restored, lower] {
            let checked = SourceDisplayRemoval.framesToCheck(visible: [physical], hidden: [oldWindow, .zero],
                                                             accessibility: [physical])
            try SourceDisplayRemoval.check(bounds: virtual, isMain: false, screenCount: 4, windowsByGame: [checked])
            check(checked == [physical], "corroborated physical WoW window with offscreen surfaces")
        }
        for ax: [CGRect]? in [nil, [], [restored], [lower, oldWindow]] {
            let checked = SourceDisplayRemoval.framesToCheck(visible: [lower], hidden: [oldWindow], accessibility: ax)
            check(rejects { try SourceDisplayRemoval.check(bounds: virtual, isMain: false, screenCount: 4, windowsByGame: [checked]) },
                  "an incomplete or conflicting inventory cannot clear an offscreen overlap")
        }
        let overlap = lower.offsetBy(dx: 0, dy: -76)
        let current = SourceDisplayRemoval.framesToCheck(visible: [overlap], hidden: [.zero], accessibility: [overlap])
        check(rejects { try SourceDisplayRemoval.check(bounds: virtual, isMain: false, screenCount: 4, windowsByGame: [[restored], current]) },
              "one point of live overlap in another client blocks removal")
        for windows: [[CGRect?]] in [[[]], [[nil]], [[safe], [safe.offsetBy(dx: -1, dy: 0)]]] {
            check(rejects { try SourceDisplayRemoval.check(bounds: source, isMain: false, screenCount: 2, windowsByGame: windows) },
                  "missing, unreadable or overlapping game window blocks disconnect")
        }
        check(rejects { try SourceDisplayRemoval.check(bounds: source, isMain: true, screenCount: 2, windowsByGame: []) },
              "main display protected")
        check(rejects { try SourceDisplayRemoval.check(bounds: source, isMain: false, screenCount: 1, windowsByGame: []) },
              "sole remaining screen protected")

        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let stored = try VirtualDisplayIdentity.acquire(at: url)
        let recovered = try VirtualDisplayIdentity.acquire(at: url)
        check(stored == recovered, "ownership survives restart")
        try Data("invalid".utf8).write(to: url)
        check(rejects { _ = try VirtualDisplayIdentity.acquire(at: url) }, "damaged record never claims a new display")

        let v5 = #"{"schemaVersion":1,"summary":{"outcome":"allSucceeded","coverage":"complete"},"results":[{"target":{"name":"Studio Display","tagID":1}},{"target":{"name":"Offhand-Test","tagID":7}}]}"#
        let parsedV5 = try ManagedVirtualDisplay.parseInventory(v5)
        check(parsedV5.structured && parsedV5.names == ["Studio Display", "Offhand-Test"] && parsedV5.tagIDs["Offhand-Test"] == 7,
              "v5 structured inventory parses")
        let v5Partial = #"{"schemaVersion":1,"summary":{"outcome":"partiallySucceeded","coverage":"partial","incompleteFeatures":["identifiers"]},"results":[{"target":{"name":"Studio Display"}}]}"#
        check(rejects { _ = try ManagedVirtualDisplay.parseInventory(v5Partial) }, "v5 partial inventory rejects")
        let v4Single = #"{"name":"C27F390 (1)","UUID":"1234","tagID":"12","displayID":"3"}"#
        let parsedSingle = try ManagedVirtualDisplay.parseInventory(v4Single)
        check(!parsedSingle.structured && parsedSingle.names == ["C27F390 (1)"] && parsedSingle.tagIDs["C27F390 (1)"] == 12,
              "v4 single JSON object inventory parses")
        let v4Array = #"[{"name":"Monitor A","displayID":1,"tagID":3},{"name":"Offhand-Array","UUID":"abcd","tagID":9}]"#
        let parsedArray = try ManagedVirtualDisplay.parseInventory(v4Array)
        check(!parsedArray.structured && parsedArray.names == ["Monitor A", "Offhand-Array"] && parsedArray.tagIDs["Offhand-Array"] == 9,
              "v4 JSON array inventory parses")
        let v4Concat = "{\"name\":\"Display \\\"One\\\" {1}\",\"displayID\":\"1\",\"tagID\":\"4\"}\n{\"name\":\"Offhand-V4\",\"UUID\":\"xyz\",\"tagID\":\"15\"}"
        let parsedConcat = try ManagedVirtualDisplay.parseInventory(v4Concat)
        check(!parsedConcat.structured && parsedConcat.names == ["Display \"One\" {1}", "Offhand-V4"] && parsedConcat.tagIDs["Offhand-V4"] == 15,
              "v4 concatenated JSON objects inventory parses")
        let v533 = #"{"UUID":"F1","alphanumericSerial":"","deviceType":"Display","displayID":"123","name":"LG ULTRAWIDE","serial":"562549","tagID":"2"},{"UUID":"40","alphanumericSerial":"HCN1","deviceType":"Display","displayID":"3","name":"C27F390","serial":"809054551","tagID":"4"},{"UUID":"51","alphanumericSerial":"HCN2","deviceType":"Display","displayID":"2","name":"C27F390","serial":"809054551","tagID":"3"},{"UUID":"69","alphanumericSerial":"","deviceType":"VirtualScreen","displayID":"127","name":"Virtual 32:9","tagID":"5","tagID (Display)":"6","tagID (VirtualScreen)":"5"},{"deviceType":"DisplayGroup","name":"Default Group","tagID":"-1001"}"#
        let parsed533 = try ManagedVirtualDisplay.parseInventory(v533)
        check(!parsed533.structured && parsed533.names == ["LG ULTRAWIDE", "C27F390", "C27F390", "Virtual 32:9"] &&
              parsed533.duplicateNames.contains("C27F390") && parsed533.tagIDs["Virtual 32:9"] == 5,
              "BetterDisplay 5.3.3 comma-separated inventory with DisplayGroup parses")
        check(rejects { _ = try ManagedVirtualDisplay.parseInventory("{\"name\":\"A\",\"displayID\":1},{\"name\":\"B\",\"displayID\":2},") },
              "inventory with trailing comma rejects")
        check(rejects { _ = try ManagedVirtualDisplay.parseInventory("{\"name\":\"A\",\"displayID\":1},,{\"name\":\"B\",\"displayID\":2}") },
              "inventory with double comma rejects")
        check(rejects { _ = try ManagedVirtualDisplay.parseInventory("{\"name\":\"A\",\"displayID\":1} trailing") },
              "inventory with trailing garbage rejects")
        check(rejects { _ = try ManagedVirtualDisplay.parseInventory("plain text error") },
              "non-JSON inventory rejects")
    } catch { check(false, "managed virtual display: " + error.localizedDescription) }
}
