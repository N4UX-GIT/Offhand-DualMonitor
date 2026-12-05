import Foundation

/// The bridge belongs to one client installation.
public struct AddonInstall {
    private static let clientManifests = [
        "_forever_": "Offhand_Forever.toc",
        "_retail_": "Offhand_Mainline.toc",
        "_classic_": "Offhand_Classic.toc",
        "_classic_era_": "Offhand_Vanilla.toc",
        "_anniversary_": "Offhand_Classic.toc",
    ]

    public var wowFolder: URL

    public init(wowFolder: URL) { self.wowFolder = wowFolder }

    public var addonFolder: URL { wowFolder.appendingPathComponent("Interface/AddOns/Offhand", isDirectory: true) }
    public var coreFolder: URL { addonFolder.appendingPathComponent("Core", isDirectory: true) }
    public var topologyFile: URL { coreFolder.appendingPathComponent("CompanionTopology.lua") }

    public struct Status: Equatable {
        public var installed: Bool
        public var version: String?
        public var schemas: [Int]
        public var companionProtocol: String?
        public var minimumCompanionVersion: String? = nil
        public var maxWorkspaces: Int
        public var supportsDualDisplay: Bool {
            installed && (companionProtocol == nil || companionProtocol == "1") && (schemas.isEmpty || schemas.contains(1))
        }

        private static let testedBridgeVersion = "2.1.9-beta.4"

        public func supports(_ plan: SpanPlan) -> Bool { problem(for: plan) == nil }

        public func problem(for plan: SpanPlan) -> String? {
            guard installed else { return "Install the Offhand addon for the selected WoW client." }
            if let value = companionProtocol, value != "1" {
                return "This addon uses Companion protocol \(value). This Mac Companion supports protocol 1."
            }
            if plan.schema == 1 {
                return supportsDualDisplay ? nil : "The installed addon does not advertise standard display layouts."
            }
            guard companionProtocol == "1", schemas.contains(plan.schema) else {
                return "Update Offhand for this client to use custom layout schema \(plan.schema)."
            }
            if let minimum = minimumCompanionVersion {
                guard let required = Self.releaseKey(minimum), let tested = Self.releaseKey(Self.testedBridgeVersion) else {
                    return "The selected addon's minimum Companion version is unrecognized: \(minimum)."
                }
                if tested.lexicographicallyPrecedes(required) {
                    return "This layout requires bridge \(minimum). This Mac Companion targets \(Self.testedBridgeVersion)."
                }
            }
            if plan.regions.count > maxWorkspaces {
                return "The installed addon allows \(maxWorkspaces) workspaces. This layout uses \(plan.regions.count)."
            }
            return nil
        }

        // Compare the core version, then place stable releases after all betas of the same version.
        private static func releaseKey(_ text: String) -> [Int]? {
            var value = text.lowercased()
            if value.hasPrefix("v") { value.removeFirst() }
            guard value.range(of: #"^[0-9]+\.[0-9]+\.[0-9]+(-beta\.[0-9]+)?$"#,
                              options: .regularExpression) != nil else { return nil }
            let parts = value.components(separatedBy: "-beta.")
            let numbers = parts[0].split(separator: ".").compactMap { Int($0) }
            guard numbers.count == 3 else { return nil }
            if parts.count == 1 { return numbers + [1, 0] }
            guard let beta = Int(parts[1]) else { return nil }
            return numbers + [0, beta]
        }

    }

    /// "## Key: value" lines of a TOC
    public static func metadata(tocText: String) -> [String: String] {
        var out: [String: String] = [:]
        for raw in tocText.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("##"), let colon = line.firstIndex(of: ":") else { continue }
            let key = line[line.index(line.startIndex, offsetBy: 2)..<colon].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            if !key.isEmpty { out[key] = value }
        }
        return out
    }

    public static func status(fromTOC text: String?, coreExists: Bool) -> Status {
        guard coreExists, let text = text else {
            return Status(installed: false, version: nil, schemas: [], companionProtocol: nil, maxWorkspaces: 0)
        }
        let m = metadata(tocText: text)
        let schemas = m["X-Offhand-Topology-Schemas"].map { raw in
            raw.components(separatedBy: ",").map { Int($0.trimmingCharacters(in: .whitespaces)) ?? -1 }
        } ?? []
        let maxWorkspaces = m["X-Offhand-Max-Workspaces"].map { max(0, Int($0) ?? 0) } ?? 2
        let version = [m["Version"], m["X-Offhand-Addon-Release"]].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "-")
        return Status(installed: true, version: version.isEmpty ? nil : version, schemas: schemas,
                      companionProtocol: m["X-Offhand-Companion-Protocol"],
                      minimumCompanionVersion: m["X-Offhand-Companion-Min-Version"], maxWorkspaces: maxWorkspaces)
    }

    /// Read metadata for the selected client, falling back to the common TOC.
    public func status() -> Status {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        let coreExists = fm.fileExists(atPath: coreFolder.path, isDirectory: &isDir) && isDir.boolValue
        var text: String?
        for name in [Self.clientManifests[wowFolder.lastPathComponent.lowercased()], "Offhand.toc"].compactMap({ $0 }) {
            let url = addonFolder.appendingPathComponent(name)
            if let t = try? String(contentsOf: url, encoding: .utf8) { text = t; break }
        }
        return AddonInstall.status(fromTOC: text, coreExists: coreExists)
    }

    /// With several installed clients, use the player's selection or a running client's path.
    public static func findDefault() -> URL? {
        let roots = ["/Applications/World of Warcraft", NSHomeDirectory() + "/Applications/World of Warcraft"]
        let folders = roots.flatMap { root in clientManifests.keys.map {
            URL(fileURLWithPath: root, isDirectory: true).appendingPathComponent($0, isDirectory: true)
        } }.filter { AddonInstall(wowFolder: $0).status().installed }
        let unique = Set(folders.map { $0.resolvingSymlinksInPath().standardizedFileURL })
        return unique.count == 1 ? unique.first : nil
    }

    public static func clientFolder(forBundle bundle: URL) -> URL? {
        var dir = bundle.resolvingSymlinksInPath().standardizedFileURL.deletingLastPathComponent()
        while dir.path != "/" && !dir.path.isEmpty {
            if clientManifests[dir.lastPathComponent.lowercased()] != nil ||
                FileManager.default.fileExists(atPath: dir.appendingPathComponent("Interface/AddOns").path) {
                return dir
            }
            let parent = dir.deletingLastPathComponent()
            guard parent.path != dir.path else { break }
            dir = parent
        }
        return nil
    }

    /// A live process and the destination of its layout must agree. PID choices expire with the process.
    public static func targetIndex(clientIDs: [String], folders: [URL?], selection: String, install: URL?) -> Int? {
        guard let install = install, clientIDs.count == folders.count else { return nil }
        let index = selection.isEmpty && clientIDs.count == 1 ? 0 : clientIDs.firstIndex(of: selection)
        guard let i = index, let detected = folders[i],
              detected.resolvingSymlinksInPath().standardizedFileURL.path == install.resolvingSymlinksInPath().standardizedFileURL.path
        else { return nil }
        return i
    }

    public func write(_ text: String) throws {
        try text.write(to: topologyFile, atomically: true, encoding: .utf8)
    }
}
