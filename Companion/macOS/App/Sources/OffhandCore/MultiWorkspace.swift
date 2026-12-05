import Foundation

/// The rectangle uses the display's own backing pixels from its bottom-left.
/// A nil rectangle selects the full display, including the strip under a window title bar.
public struct RegionSelection: Codable, Equatable {
    public var displayID: String
    public var rect: PixelRect?

    public init(displayID: String, rect: PixelRect? = nil) {
        self.displayID = displayID
        self.rect = rect
    }
}

public struct NamedWorkspace: Codable, Equatable {
    public var id: String
    public var area: RegionSelection

    public init(id: String, area: RegionSelection) {
        self.id = id
        self.area = area
    }
}

public struct PlannedWorkspace {
    public let id: String
    public let display: Display
    public let rect: PixelRect
}

public struct MultiWorkspaceLayout: Codable, Equatable {
    public var game: RegionSelection
    public var workspaces: [NamedWorkspace]
    public var primaryWorkspace: String

    public init(game: RegionSelection, workspaces: [NamedWorkspace], primaryWorkspace: String) {
        self.game = game
        self.workspaces = workspaces
        self.primaryWorkspace = primaryWorkspace
    }

    public enum Problem: LocalizedError {
        case invalidIDs, display, bounds, overlap, desktopCutout, placement, regionSize, canvas

        public var errorDescription: String? {
            switch self {
            case .invalidIDs: return "Choose one to three workspaces with distinct IDs and select a primary workspace."
            case .display: return "Reconnect each selected display, or choose a unique connected display for each region."
            case .bounds: return "Each rectangle must fit within its selected display."
            case .overlap: return "The game and workspace rectangles must be separate. Use extended displays for this layout."
            case .desktopCutout: return "Part of the WoW window would cover unused desktop space. Extend the regions to cover that space or move them closer together."
            case .placement: return "WoW did not keep the custom window's requested width or position. Review the window and layout."
            case .regionSize: return "After allowing for the title bar, Mainhand needs at least 960 by 600 pixels and each workspace needs 480 by 600."
            case .canvas: return "The window exceeds Offhand's limits of 16384 pixels per axis and four times the Mainhand area, or its display coordinates are out of range."
            }
        }
    }

    private struct Area {
        let display: Display
        let frame: ScreenRect

        init(_ selection: RegionSelection, displays: [Display]) throws {
            let matches = displays.filter { $0.persistentID == selection.displayID }
            guard !selection.displayID.isEmpty, matches.count == 1, let d = matches.first,
                  displays.filter({ $0.id == d.id }).count == 1 else { throw Problem.display }
            display = d
            guard let r = selection.rect else { frame = d.frame; return }
            guard r.x >= 0, r.y >= 0, r.width > 0, r.height > 0,
                  r.width <= d.pixelWidth, r.height <= d.pixelHeight,
                  r.x <= d.pixelWidth - r.width, r.y <= d.pixelHeight - r.height
            else { throw Problem.bounds }
            // Map shared edges identically for adjacent regions. Snap the last edge to the native display frame.
            let x = d.frame.x + Double(r.x) / d.scale, y = d.frame.y + Double(r.y) / d.scale
            let right = r.x + r.width == d.pixelWidth ? d.frame.right : d.frame.x + Double(r.x + r.width) / d.scale
            let top = r.y + r.height == d.pixelHeight ? d.frame.top : d.frame.y + Double(r.y + r.height) / d.scale
            frame = ScreenRect(x: x, y: y, width: right - x, height: top - y)
        }
    }

    private static func validID(_ value: String) -> Bool {
        (1...32).contains(value.utf8.count) && value != "game" &&
        value.utf8.allSatisfy { (65...90).contains($0) || (97...122).contains($0) ||
                               (48...57).contains($0) || $0 == 45 || $0 == 95 }
    }

    /// Check physical desktop coverage before rounding. A physical gap between monitors has no desktop in it.
    private func validateCoverage(_ areas: [Area], displays: [Display], window: ScreenRect) throws {
        for (i, area) in areas.enumerated() {
            for other in areas.prefix(i) {
                if let overlap = area.frame.intersection(other.frame),
                   overlap.width > 0.0000001 && overlap.height > 0.0000001 { throw Problem.overlap }
            }
        }
        for d in displays {
            guard let covered = window.intersection(d.frame) else { continue }
            let used = areas.filter { $0.display.id == d.id }.reduce(0.0) {
                $0 + ($1.frame.intersection(covered)?.area ?? 0)
            }
            // Accommodate floating-point edge conversion only. Integer coverage is checked again below.
            guard abs(covered.area - used) <= max(1, covered.area) * 1e-12 else { throw Problem.desktopCutout }
        }
    }

    func plan(displays: [Display], titleBar: Double, scale: Double?, frame: ScreenRect?) throws -> SpanPlan {
        let ids = workspaces.map(\.id)
        guard (1...3).contains(ids.count), ids.allSatisfy(Self.validID), Set(ids).count == ids.count,
              let primaryIndex = ids.firstIndex(of: primaryWorkspace) else { throw Problem.invalidIDs }
        guard titleBar.isFinite, titleBar >= 0, displays.allSatisfy({
            $0.frame.x.isFinite && $0.frame.y.isFinite && $0.frame.right.isFinite && $0.frame.top.isFinite &&
            $0.scale.isFinite && $0.scale > 0 && (1...32768).contains($0.frame.width * $0.scale) &&
            (1...32768).contains($0.frame.height * $0.scale)
        }) else { throw Problem.bounds }
        let main = try Area(game, displays: displays)
        let spaces = try workspaces.map { try Area($0.area, displays: displays) }
        let areas = [main] + spaces
        let target = ScreenRect.union(areas.map(\.frame))
        try validateCoverage(areas, displays: displays, window: target)
        let window = frame ?? target
        // Accessibility may trim the outer top/bottom for system UI. Never translate a region onto another display.
        let epsilon = 0.0000001
        guard abs(window.x - target.x) <= epsilon, abs(window.right - target.right) <= epsilon,
              window.y >= target.y - epsilon, window.top <= target.top + epsilon, window.height > titleBar
        else { throw Problem.placement }
        let content = ScreenRect(x: window.x, y: window.y, width: window.width, height: window.height - titleBar)
        let s = scale ?? Planner.windowScale(displays, frame: content)
        guard s.isFinite, s > 0 else { throw Problem.canvas }
        guard (1...16384).contains(content.width * s), (1...16384).contains(content.height * s)
        else { throw Problem.canvas }

        func pixels(_ area: Area, minimumWidth: Int) throws -> PixelRect {
            guard let intersection = area.frame.intersection(content) else { throw Problem.regionSize }
            let r = Planner.pixelRect(intersection, content: content, scale: s)
            guard r.width >= minimumWidth, r.height >= 600 else { throw Problem.regionSize }
            return r
        }
        let gamePixels = try pixels(main, minimumWidth: 960)
        let regions = try zip(workspaces, spaces).map { definition, area in
            try PlannedWorkspace(id: definition.id, display: area.display, rect: pixels(area, minimumWidth: 480))
        }
        let width = Geometry.roundInt(content.width * s), height = Geometry.roundInt(content.height * s)
        guard width * height <= 4 * gamePixels.width * gamePixels.height else { throw Problem.canvas }
        let primary = regions[primaryIndex]
        let separate = Set(areas.map { $0.display.id }).count == areas.count
        let schema = separate && main.frame == main.display.frame ? 2 : 3
        let result = SpanPlan(layout: .regions(self), mainhand: main.display, workspace: primary.display,
                              frame: window, content: content, titleBar: titleBar, scale: s,
                              physicalWidth: width, physicalHeight: height, game: gamePixels, workspaceRect: primary.rect,
                              mixedScale: areas.contains { $0.display.scale != main.display.scale },
                              schema: schema, regions: regions, primaryWorkspace: primaryWorkspace)
        try validateOutput(result, displays: displays)
        return result
    }

    private func validateOutput(_ p: SpanPlan, displays: [Display]) throws {
        let assigned = [(p.mainhand.id, p.game)] + p.regions.map { ($0.display.id, $0.rect) }
        for (i, item) in assigned.enumerated() {
            let r = item.1
            guard r.x >= 0, r.y >= 0, r.x + r.width <= p.physicalWidth, r.y + r.height <= p.physicalHeight
            else { throw Problem.bounds }
            if assigned.prefix(i).contains(where: { $0.1.overlaps(r) }) { throw Problem.overlap }
        }
        for d in displays {
            guard let inside = d.frame.intersection(p.content) else { continue }
            let surface = Planner.pixelRect(inside, content: p.content, scale: p.scale)
            let used = assigned.filter { $0.0 == d.id }
            guard used.allSatisfy({ surface.contains($0.1) }),
                  used.reduce(0, { $0 + $1.1.width * $1.1.height }) == surface.width * surface.height
            else { throw Problem.desktopCutout }
        }
        if p.schema == 3 {
            var previous: [PixelRect] = []
            for d in p.selectedDisplays {
                let f = d.frame
                let values = [(f.x - p.content.x) * p.scale, (f.y - p.content.y) * p.scale,
                              f.width * p.scale, f.height * p.scale]
                guard values.allSatisfy({ $0.isFinite && abs($0) < 32769 }) else { throw Problem.canvas }
                let r = p.displayRect(d)
                guard (-32768...32768).contains(r.x), (-32768...32768).contains(r.y),
                      (1...32768).contains(r.width), (1...32768).contains(r.height) else { throw Problem.canvas }
                if previous.contains(where: { $0.overlaps(r) }) { throw Problem.overlap }
                previous.append(r)
            }
        }
    }
}

private extension PixelRect {
    func overlaps(_ r: PixelRect) -> Bool {
        x < r.x + r.width && r.x < x + width && y < r.y + r.height && r.y < y + height
    }
    func contains(_ r: PixelRect) -> Bool {
        x <= r.x && y <= r.y && r.x + r.width <= x + width && r.y + r.height <= y + height
    }
}
