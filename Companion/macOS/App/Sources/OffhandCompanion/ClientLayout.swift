import AppKit
import OffhandCore

enum LayoutMode: String, Codable, CaseIterable {
    case dual, split, partial, regions

    var title: String {
        switch self {
        case .dual: return "Two displays"
        case .split: return "Split a display"
        case .partial: return "Part of a display"
        case .regions: return "Custom workspaces"
        }
    }
}

struct LayoutSettings: Codable, Equatable {
    var mode = LayoutMode.dual
    var gameOnLeft = true
    var occupiedRight = false
    var occupiedWidth = 2560
    var workspaceWidth = 640
    var regions: MultiWorkspaceLayout?
    var regionProfileID: UUID?
    var regionProfileName: String?

    var layout: SpanLayout? {
        switch mode {
        case .dual: return .dual
        case .split: return .split(gameOnLeft: gameOnLeft)
        case .partial:
            return .partial(occupiedWidth: occupiedWidth, workspaceWidth: workspaceWidth,
                            occupiedRight: occupiedRight, gameOnLeft: gameOnLeft)
        case .regions: return regions.map { .regions($0) }
        }
    }
}

struct RunningClient: Equatable, Identifiable {
    let id: String
    let pid: pid_t
    let name: String
    let folder: URL?

    var label: String { "\(folder?.lastPathComponent ?? name) (PID \(pid))" }
}

extension AppModel {
    /// Confirmation keys from existing installs contain the complete generated layout. The label of the
    /// same profile may change without changing which displays, window bounds, or workspaces were approved.
    static func matchesSelection(_ previous: String?, _ current: String, profileID: String?) -> Bool {
        guard let previous = previous else { return false }
        if previous == current { return true }
        guard let id = profileID else { return false }
        let field = "\r\n  workspaceProfileID = " + TopologyWriter.luaString(id) + ", workspaceProfileName = \""
        func withoutLabel(_ key: String) -> String? {
            guard let start = key.range(of: field),
                  let end = key.range(of: "\r\n", range: start.upperBound..<key.endIndex),
                  key[start.upperBound..<end.lowerBound].hasSuffix("\",") else { return nil }
            return String(key[..<start.upperBound]) + String(key[end.lowerBound...])
        }
        guard let old = withoutLabel(previous), let new = withoutLabel(current) else { return false }
        return old == new
    }

    func setRegionLayout(_ config: MultiWorkspaceLayout) {
        guard !trialPending else { return }
        var settings = layoutSettings
        settings.mode = .regions
        if settings.regions != config {
            settings.regionProfileID = nil
            settings.regionProfileName = nil
        }
        settings.regions = config
        layoutSettings = settings
    }

    func selectedPlan(titleBar: Double, frame: ScreenRect? = nil) throws -> SpanPlan {
        guard let layout = layoutSettings.layout else { throw PlanError.noWorkspace }
        if case .regions = layout {
            // Each custom role is bound to a display UUID. The two-display pickers are independent.
            var plan = try Planner.plan(displays: displays, mainhand: 0, workspace: 0,
                                        titleBar: titleBar, frame: frame, layout: layout)
            if let id = layoutSettings.regionProfileID, let name = layoutSettings.regionProfileName {
                plan.profileID = id.uuidString.replacingOccurrences(of: "-", with: "").lowercased()
                plan.profileName = name
            }
            return plan
        }
        guard let main = display(mainhandID) else { throw PlanError.noMainhand }
        let workspace = layout.isSingleDisplay ? main : display(workspaceID)
        guard let work = workspace else { throw PlanError.noWorkspace }
        return try Planner.plan(displays: displays, mainhand: main.number, workspace: work.number,
                                titleBar: titleBar, frame: frame, layout: layout)
    }

    func liveClients() -> [(choice: RunningClient, app: NSRunningApplication)] {
        NSWorkspace.shared.runningApplications.filter(WowWindow.isWoW).map { app in
            let pid = app.processIdentifier
            let folder = app.bundleURL.flatMap { AddonInstall.clientFolder(forBundle: $0) }
            let session = "\(pid)/\(app.launchDate?.timeIntervalSince1970 ?? 0)"
            return (choice: RunningClient(id: session, pid: pid, name: app.localizedName ?? "WoW", folder: folder), app: app)
        }.sorted { $0.choice.pid < $1.choice.pid }
    }

    func selectedWowApp() -> NSRunningApplication? {
        let clients = liveClients()
        let index = AddonInstall.targetIndex(clientIDs: clients.map { $0.choice.id },
                                             folders: clients.map { $0.choice.folder },
                                             selection: selectedClientID, install: wowFolder)
        return index.map { clients[$0].app }
    }

    func selectedWowWindow() -> WowWindow? {
        guard let app = selectedWowApp() else { return nil }
        return WowWindow.find(app: app)
    }
}
