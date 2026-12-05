import SwiftUI
import OffhandCore

private let workspaceSlots = ["A", "B", "C"]

struct WorkspaceRegionEditor: View {
    @EnvironmentObject private var model: AppModel
    @State private var editing = "game"

    private enum Template: String, CaseIterable {
        case column = "Game and workspace column"
        case separate = "Split the workspace display"
        case whole = "One display per role"
    }

    private var limit: Int {
        guard let addon = model.addon, addon.installed else { return workspaceSlots.count }
        return min(workspaceSlots.count, max(0, addon.maxWorkspaces))
    }

    private var available: [Display] {
        model.displays.filter { display in
            guard let uuid = display.persistentID else { return false }
            return !uuid.isEmpty && model.displays.filter { $0.persistentID == uuid }.count == 1
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Menu("Start from a template") {
                    ForEach(Template.allCases, id: \.self) { template in
                        Button(template.rawValue) { use(template) }
                            .disabled(!hasDisplays(for: template))
                    }
                }
                .fixedSize()
                Button("Identify displays") { model.identifyDisplays() }
            }
            if let config = model.layoutSettings.regions {
                roleControls(config)
                if let selection = area(in: config) {
                    areaControls(config, area: selection)
                }
                if let problem = model.planProblem {
                    Text(problem)
                        .font(.caption).foregroundColor(Theme.amber)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(limit == 0 ? "This addon does not advertise any workspaces." :
                     "Connect a display that macOS can uniquely identify, then choose a template.")
                    .font(.caption).foregroundColor(Theme.amber)
            }
        }
        .onAppear {
            guard model.layoutSettings.regions == nil else { return }
            let order: [Template] = available.count >= 3 ? [.whole, .separate, .column] : [.separate, .column, .whole]
            let choices = order.compactMap(makeTemplate)
            let usable = choices.filter(fits)
            if let selected = usable.first(where: { $0.workspaces.count >= 2 }) ?? usable.first ?? choices.first {
                model.setRegionLayout(selected)
            }
        }
        .disabled(model.trialPending)
    }

    private func roleControls(_ config: MultiWorkspaceLayout) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Picker("Edit", selection: $editing) {
                    Text("Mainhand (game)").tag("game")
                    ForEach(config.workspaces, id: \.id) { w in
                        Text("Workspace \(w.id)").tag(w.id)
                    }
                }
                Button("Add workspace") { add(to: config) }
                    .disabled(config.workspaces.count >= limit)
                Button("Remove") { remove(from: config) }
                    .disabled(editing == "game" || config.workspaces.count <= 1)
            }
            Picker("Primary workspace", selection: Binding(get: { config.primaryWorkspace }, set: { id in
                var next = config
                next.primaryWorkspace = id
                model.setRegionLayout(next)
            })) {
                ForEach(config.workspaces, id: \.id) { w in Text("Workspace \(w.id)").tag(w.id) }
            }
            .help("The addon uses this workspace as the default destination for panels.")
        }
        .onChange(of: config.workspaces.map(\.id)) { ids in
            if editing != "game", !ids.contains(editing) { editing = "game" }
        }
    }

    private func area(in config: MultiWorkspaceLayout) -> RegionSelection? {
        if editing == "game" { return config.game }
        return config.workspaces.first { $0.id == editing }?.area
    }

    private func setArea(_ area: RegionSelection, in config: MultiWorkspaceLayout) {
        var next = config
        if editing == "game" {
            next.game = area
        } else if let index = next.workspaces.firstIndex(where: { $0.id == editing }) {
            next.workspaces[index].area = area
        } else { return }
        model.setRegionLayout(next)
    }

    @ViewBuilder
    private func areaControls(_ config: MultiWorkspaceLayout, area: RegionSelection) -> some View {
        let display = available.first { $0.persistentID == area.displayID }
        HStack {
            Picker("Display", selection: Binding(get: { area.displayID }, set: { id in
                setArea(RegionSelection(displayID: id, rect: area.rect), in: config)
            })) {
                if display == nil { Text("Choose a connected display").tag(area.displayID) }
                ForEach(available) { d in
                    Text("Display \(d.number) · \(d.name)").tag(d.persistentID ?? "")
                }
            }
            Picker("Area", selection: Binding(get: { area.rect != nil }, set: { custom in
                guard let d = display else { return }
                let full = PixelRect(x: 0, y: 0, width: d.pixelWidth, height: d.pixelHeight)
                setArea(RegionSelection(displayID: area.displayID, rect: custom ? full : nil), in: config)
            })) {
                Text("Whole display").tag(false)
                Text("Rectangle").tag(true)
            }
            .labelsHidden()
            .disabled(display == nil)
        }
        if let rect = area.rect {
            HStack(spacing: 8) {
                pixelField("X", \.x, rect, area, config)
                pixelField("Y", \.y, rect, area, config)
                pixelField("Width", \.width, rect, area, config)
                pixelField("Height", \.height, rect, area, config)
            }
            Text("Pixels from the display’s bottom-left corner." +
                 (display.map { " Display \($0.number) is \($0.pixelWidth) × \($0.pixelHeight) px." } ?? ""))
                .font(.caption).foregroundColor(Theme.muted)
        }
    }

    private func pixelField(_ label: String, _ key: WritableKeyPath<PixelRect, Int>, _ rect: PixelRect,
                            _ area: RegionSelection, _ config: MultiWorkspaceLayout) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption)
            TextField(label, value: Binding(get: { rect[keyPath: key] }, set: { value in
                var changed = rect
                changed[keyPath: key] = value
                setArea(RegionSelection(displayID: area.displayID, rect: changed), in: config)
            }), format: .number.grouping(.never))
            .accessibilityLabel("\(label) in pixels")
        }
    }

    private func split(_ rect: PixelRect, horizontal: Bool) -> (PixelRect, PixelRect)? {
        var first = rect, second = rect
        if horizontal {
            guard rect.width >= 2 else { return nil }
            first.width = rect.width / 2
            second.x += first.width
            second.width -= first.width
        } else {
            guard rect.height >= 2 else { return nil }
            first.height = rect.height / 2
            second.y += first.height
            second.height -= first.height
        }
        return (first, second)
    }

    private func fits(_ config: MultiWorkspaceLayout) -> Bool {
        guard let plan = try? Planner.plan(displays: model.displays, mainhand: 0, workspace: 0,
                                           titleBar: model.currentTitleBar(), layout: .regions(config)) else { return false }
        if let addon = model.addon, addon.installed { return addon.supports(plan) }
        return true
    }

    private func add(to config: MultiWorkspaceLayout) {
        guard config.workspaces.count < limit,
              let id = workspaceSlots.first(where: { slot in !config.workspaces.contains { $0.id == slot } }) else { return }
        var candidates: [MultiWorkspaceLayout] = []
        let used = [config.game.displayID] + config.workspaces.map(\.area.displayID)
        for d in available {
            guard let uuid = d.persistentID, !used.contains(uuid) else { continue }
            var next = config
            next.workspaces.append(NamedWorkspace(id: id, area: RegionSelection(displayID: uuid)))
            candidates.append(next)
        }
        // Also try splitting an existing area. Validate both directions against the game's actual scale and title bar.
        let order = config.workspaces.indices.sorted { lhs, rhs in
            config.workspaces[lhs].id == config.primaryWorkspace && config.workspaces[rhs].id != config.primaryWorkspace
        }
        for index in order {
            let area = config.workspaces[index].area
            guard let d = available.first(where: { $0.persistentID == area.displayID }) else { continue }
            let rect = area.rect ?? PixelRect(x: 0, y: 0, width: d.pixelWidth, height: d.pixelHeight)
            guard rect.width > 0, rect.height > 0, rect.x >= 0, rect.y >= 0,
                  rect.x <= d.pixelWidth, rect.width <= d.pixelWidth - rect.x,
                  rect.y <= d.pixelHeight, rect.height <= d.pixelHeight - rect.y else { continue }
            for horizontal in [true, false] {
                guard let (a, b) = split(rect, horizontal: horizontal) else { continue }
                var next = config
                next.workspaces[index].area.rect = a
                next.workspaces.append(NamedWorkspace(id: id, area: RegionSelection(displayID: area.displayID, rect: b)))
                candidates.append(next)
            }
        }
        guard let next = candidates.first(where: fits) ?? candidates.first else { return }
        model.setRegionLayout(next)
        editing = id
    }

    private func remove(from config: MultiWorkspaceLayout) {
        guard config.workspaces.count > 1, editing != "game" else { return }
        var next = config
        next.workspaces.removeAll { $0.id == editing }
        if next.primaryWorkspace == editing { next.primaryWorkspace = next.workspaces[0].id }
        editing = next.primaryWorkspace
        model.setRegionLayout(next)
    }

    private func use(_ template: Template) {
        guard let layout = makeTemplate(template) else { return }
        editing = "game"
        model.setRegionLayout(layout)
    }

    private func hasDisplays(for template: Template) -> Bool {
        switch template {
        case .column: return limit >= 1 && !available.isEmpty
        case .separate: return limit >= 2 && available.count >= 2
        case .whole: return limit >= 1 && available.count >= 2
        }
    }

    // Rank complete layouts using the same planner as Test and Span. A layout that needs
    // editing remains accessible when the player's hardware cannot fit any template.
    private func makeTemplate(_ template: Template) -> MultiWorkspaceLayout? {
        guard hasDisplays(for: template),
              let game = available.first(where: { $0.id == model.mainhandID }) ?? available.first,
              let uuid = game.persistentID else { return nil }
        var others = available.filter { $0.id != game.id }
        if let preferred = others.firstIndex(where: { $0.id == model.workspaceID }) {
            let display = others.remove(at: preferred)
            others.insert(display, at: 0)
        }
        var choices: [MultiWorkspaceLayout] = []
        var gameArea = RegionSelection(displayID: uuid)
        func layout(_ areas: [RegionSelection]) -> MultiWorkspaceLayout {
            let spaces = areas.enumerated().map { index, area in NamedWorkspace(id: workspaceSlots[index], area: area) }
            return MultiWorkspaceLayout(game: gameArea, workspaces: spaces, primaryWorkspace: "A")
        }
        func pairs(_ displayID: String, rect: PixelRect) {
            for horizontal in [true, false] {
                if let (a, b) = split(rect, horizontal: horizontal) {
                    choices.append(layout([RegionSelection(displayID: displayID, rect: a),
                                           RegionSelection(displayID: displayID, rect: b)]))
                }
            }
        }
        switch template {
        case .whole:
            let areas = others.compactMap { $0.persistentID.map { RegionSelection(displayID: $0) } }
            for count in (1...min(limit, areas.count)).reversed() { choices.append(layout(Array(areas.prefix(count)))) }
        case .separate:
            for work in others {
                guard let workID = work.persistentID else { continue }
                pairs(workID, rect: PixelRect(x: 0, y: 0, width: work.pixelWidth, height: work.pixelHeight))
            }
        case .column:
            let w = game.pixelWidth, h = game.pixelHeight
            guard w >= 2, h > 0 else { return nil }
            let usual = min(w - 1, max(480, w / 3))
            var widths = [usual]
            if usual < 960 && w >= 1920 { widths.append(960) }
            if limit >= 2 {
                for strip in widths {
                    gameArea.rect = PixelRect(x: 0, y: 0, width: w - strip, height: h)
                    pairs(uuid, rect: PixelRect(x: w - strip, y: 0, width: strip, height: h))
                }
            }
            gameArea.rect = PixelRect(x: 0, y: 0, width: w - usual, height: h)
            choices.append(layout([RegionSelection(displayID: uuid, rect: PixelRect(x: w - usual, y: 0, width: usual, height: h))]))
        }
        return choices.first(where: fits) ?? choices.first
    }
}
