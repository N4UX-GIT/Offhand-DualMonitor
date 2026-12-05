import Foundation

/// A saved layout is bound to the identity and display mode of every monitor it uses.
public struct LayoutPreset: Codable, Equatable, Identifiable {
    public let id: UUID
    public fileprivate(set) var name: String
    public let layout: SpanLayout
    private let main: Monitor
    private let workspace: Monitor?
    private let regionMonitors: [Monitor]?

    public enum Problem: LocalizedError {
        case name, duplicate, full, missing, display, displayMode
        public var errorDescription: String? {
            switch self {
            case .name: return "Use a layout name of 1 to 48 characters without control characters or vertical bars."
            case .duplicate: return "A saved layout already has that name."
            case .full: return "You can keep up to 20 saved layouts."
            case .missing: return "Choose a saved layout first."
            case .display: return "A saved display is disconnected or cannot be uniquely identified."
            case .displayMode: return "A saved display's resolution or scale changed. Review the configuration and update the saved layout."
            }
        }
    }

    private struct Monitor: Codable, Equatable {
        let uuid: String
        let width: Int
        let height: Int
        let scale: Double

        init(_ display: Display, among connected: [Display]) throws {
            guard let uuid = display.persistentID, !uuid.isEmpty else { throw Problem.display }
            self.uuid = uuid
            width = display.pixelWidth
            height = display.pixelHeight
            scale = display.scale
            _ = try resolve(connected)
        }

        func resolve(_ connected: [Display]) throws -> Display {
            let matches = connected.filter { $0.persistentID == uuid }
            guard matches.count == 1 else { throw Problem.display }
            let display = matches[0]
            guard display.pixelWidth == width, display.pixelHeight == height, display.scale == scale else {
                throw Problem.displayMode
            }
            return display
        }
    }

    fileprivate static func validatedName(_ name: String) throws -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...48).contains(name.utf16.count), !name.contains("|"),
              name.rangeOfCharacter(from: .controlCharacters) == nil else { throw Problem.name }
        return name
    }

    public init(id: UUID = UUID(), name: String, plan: SpanPlan, connected: [Display]) throws {
        self.id = id
        self.name = try Self.validatedName(name)
        layout = plan.layout
        main = try Monitor(plan.mainhand, among: connected)
        if case .regions = plan.layout {
            regionMonitors = try plan.selectedDisplays.map { try Monitor($0, among: connected) }
            workspace = nil
        } else {
            regionMonitors = nil
            workspace = plan.layout.isSingleDisplay ? nil : try Monitor(plan.workspace, among: connected)
        }
    }

    public func resolve(_ connected: [Display], titleBar: Double) throws -> SpanPlan {
        let game = try main.resolve(connected)
        if case .regions = layout {
            guard let monitors = regionMonitors, !monitors.isEmpty else { throw Problem.display }
            for monitor in monitors { _ = try monitor.resolve(connected) }
        }
        let work = try workspace?.resolve(connected) ?? game
        return try Planner.plan(displays: connected, mainhand: game.number, workspace: work.number,
                                titleBar: titleBar, layout: layout)
    }
}

public struct LayoutPresets: Codable {
    public private(set) var items: [LayoutPreset] = []

    public init() {}

    public mutating func save(_ item: LayoutPreset) throws {
        if items.contains(where: { $0.id != item.id && $0.name.caseInsensitiveCompare(item.name) == .orderedSame }) {
            throw LayoutPreset.Problem.duplicate
        }
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items[index] = item
        } else {
            guard items.count < 20 else { throw LayoutPreset.Problem.full }
            items.append(item)
        }
    }

    public mutating func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
    }

    public mutating func rename(_ id: UUID, to name: String) throws -> LayoutPreset {
        guard var item = items.first(where: { $0.id == id }) else { throw LayoutPreset.Problem.missing }
        item.name = try LayoutPreset.validatedName(name)
        try save(item)
        return item
    }
}
