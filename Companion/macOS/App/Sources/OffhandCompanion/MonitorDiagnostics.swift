import AppKit
import OffhandCore

/// Compare reports across a dock reconnect without logging persistent identifiers.
/// Aliases live only in this AppModel and are never used to select a screen.
struct MonitorDiagnostics {
    private var models: [CursorMonitor.Model: Int] = [:]
    private var keys: [CursorMonitor: Int] = [:]
    private var uuids: [String: Int] = [:]

    private static func label<T: Hashable>(_ key: T, in labels: inout [T: Int]) -> Int {
        if let existing = labels[key] { return existing }
        let value = labels.count + 1
        labels[key] = value
        return value
    }

    @MainActor mutating func capture(displays: [Display], roles: [UInt32: [String]]) -> [String] {
        let ids = Set(displays.map(\.id))
        guard ids.count == displays.count, displays == Screens.read() else { return Self.retry }
        let inventory = CursorMonitor.inventory(ids, diagnostics: true)
        guard displays == Screens.read() else { return Self.retry }
        return lines(displays: displays, roles: roles, inventory: inventory,
                     online: VirtualSourceController.onlineIDs())
    }

    private static let retry = ["Monitor identity unavailable during display changes. Copy again once displays settle."]

    mutating func lines(displays: [Display], roles: [UInt32: [String]], inventory: CursorMonitor.Inventory,
                        online: Set<UInt32>?) -> [String] {
        let registry = inventory.registry
        let physical = inventory.physicalIDs
        let lists = online.map { $0 == Set(displays.map(\.id)) ? "agree" : "differ" } ?? "unknown"
        var result = [
            "Monitor identity (aliases reset on quit). M=model, K=model+numeric serial, U=display UUID. AppKit/Quartz=\(lists).",
            "  IOKit readable/services: \(registry.scans.joined(separator: " ")). Driver keys and distinct text serials are counts per model.",
        ]
        for display in displays {
            let id = display.id
            var parts = ["  Display \(display.number)"]
            if let names = roles[id] { parts.append("projection=" + names.joined(separator: "+")) }
            if let uuid = display.persistentID {
                let shared = displays.contains { $0.id != id && $0.persistentID == uuid }
                let alias = Self.label(uuid, in: &uuids)
                parts.append("uuid=U\(alias)" + (shared ? "(shared)" : "(unique)"))
            } else {
                parts.append("uuid=missing")
            }

            let evidence: String
            if let key = inventory.keys[id] {
                let model = Self.label(key.model, in: &models)
                let alias = Self.label(key, in: &keys)
                let peers = inventory.keys.values.filter { $0.model == key.model }
                let shared = peers.filter { $0 == key }.count > 1
                let drivers = registry.keys.filter { $0.model == key.model }
                parts.append("model=M\(model) screens=\(peers.count) key=K\(alias)" + (shared ? "(shared)" : ""))
                parts.append("serial=" + (key.serial == 0 ? "unknown" : "present"))
                parts.append("driverKeys=\(drivers.count) exact=\(drivers.contains(key) ? "yes" : "no")")
                parts.append("textSerials=\(registry.textSerials[key.model]?.count ?? 0)")
                if physical.contains(id) {
                    evidence = key.serial == 0 ? "model-only" : "serial-match"
                } else if shared {
                    evidence = "ambiguous"
                } else {
                    evidence = drivers.isEmpty ? "no-driver-match" : "serial-mismatch"
                }
            } else {
                evidence = "missing-key"
            }
            parts.append("hardware=" + (inventory.builtIn.contains(id) ? "built-in" : evidence))
            result.append(parts.joined(separator: " "))
        }
        result.append("  Hardware is a snapshot. Model-only cannot distinguish twins. Cursor fallback also checks screen identity and state after loss.")
        return result
    }
}
