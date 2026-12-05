import SwiftUI
import OffhandCore

struct LayoutPresetsCard: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage(AppModel.savedLayoutsKey) private var stored = Data()
    @State private var selection: UUID?
    @State private var newName = ""
    @State private var renaming: UUID?
    @State private var renameText = ""
    @FocusState private var renameFocused: Bool
    @State private var message = ""

    private func library() throws -> LayoutPresets {
        if stored.isEmpty { return LayoutPresets() }
        return try JSONDecoder().decode(LayoutPresets.self, from: stored)
    }

    var body: some View {
        Card("Saved layouts", trailing: { EmptyView() }) {
            VStack(alignment: .leading, spacing: 6) {
                if let id = renaming {
                    HStack {
                        TextField("Layout name", text: $renameText)
                            .focused($renameFocused)
                            .onAppear { renameFocused = true }
                            .onSubmit { rename(id) }
                        Button("Save name") { rename(id) }
                        Button("Cancel") { renaming = nil; message = "" }
                    }
                } else {
                    HStack {
                        TextField("New layout name", text: $newName)
                        Button("Save new") { save(replacing: false) }
                            .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                HStack {
                    Picker("Saved layout", selection: $selection) {
                        Text("Choose a layout").tag(nil as UUID?)
                        ForEach((try? library().items) ?? []) { preset in
                            Text(preset.name).tag(Optional(preset.id))
                        }
                    }
                    .labelsHidden()
                    Button("Load", action: load).disabled(selection == nil)
                    Button("Update") { save(replacing: true) }.disabled(selection == nil)
                    Button("Rename", action: beginRename).disabled(selection == nil)
                    Button("Remove", action: remove).disabled(selection == nil)
                }
                .disabled(renaming != nil)
                if !message.isEmpty {
                    Text(message).font(.system(size: 11)).foregroundColor(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .disabled(model.trialPending)
        }
    }

    private func beginRename() {
        do {
            guard let item = try library().items.first(where: { $0.id == selection }) else { throw LayoutPreset.Problem.missing }
            renameText = item.name
            renaming = item.id
            message = ""
        } catch { message = error.localizedDescription }
    }

    private func rename(_ id: UUID) {
        do {
            let item = try model.renameSavedLayout(id, to: renameText)
            renaming = nil
            message = "Renamed layout to \(item.name)."
        } catch { message = error.localizedDescription }
    }

    private func save(replacing: Bool) {
        do {
            var saved = try library()
            let plan = try model.selectedPlan(titleBar: model.currentTitleBar())
            guard Screens.read() == model.displays else { throw LayoutPreset.Problem.display }
            let preset: LayoutPreset
            if replacing {
                guard let existing = saved.items.first(where: { $0.id == selection }) else { throw LayoutPreset.Problem.missing }
                preset = try LayoutPreset(id: existing.id, name: existing.name, plan: plan, connected: model.displays)
            } else {
                preset = try LayoutPreset(name: newName, plan: plan, connected: model.displays)
            }
            try saved.save(preset)
            stored = try JSONEncoder().encode(saved)
            selection = preset.id
            if case .regions = plan.layout {
                var settings = model.layoutSettings
                settings.regionProfileID = preset.id
                settings.regionProfileName = preset.name
                model.layoutSettings = settings
            }
            if !replacing { newName = "" }
            message = "Saved \(preset.name)."
        } catch { message = error.localizedDescription }
    }

    private func load() {
        do {
            guard let preset = try library().items.first(where: { $0.id == selection }) else { throw LayoutPreset.Problem.missing }
            // Resolve and validate everything before changing the player's configured layout.
            let connected = Screens.read()
            let plan = try preset.resolve(connected, titleBar: model.currentTitleBar())
            if model.displays != connected { model.refreshDisplays() }
            guard model.displays == connected else { throw LayoutPreset.Problem.display }
            var settings = model.layoutSettings
            settings.regionProfileID = nil
            settings.regionProfileName = nil
            switch plan.layout {
            case .dual:
                settings.mode = .dual
            case let .split(gameOnLeft):
                settings.mode = .split
                settings.gameOnLeft = gameOnLeft
            case let .partial(occupiedWidth, workspaceWidth, occupiedRight, gameOnLeft):
                settings.mode = .partial
                settings.gameOnLeft = gameOnLeft
                settings.occupiedRight = occupiedRight
                settings.occupiedWidth = occupiedWidth
                settings.workspaceWidth = workspaceWidth
            case .regions(let config):
                settings.mode = .regions
                settings.regions = config
                settings.regionProfileID = preset.id
                settings.regionProfileName = preset.name
            }
            model.autoSpan = false
            if settings.mode != .regions {
                model.chooseDisplays(main: plan.mainhand.id, workspace: plan.layout.isSingleDisplay ? 0 : plan.workspace.id)
            }
            model.layoutSettings = settings
            message = "Loaded \(preset.name). Review it and choose Test WoW Span or Span WoW Now. Auto-span is off."
        } catch { message = error.localizedDescription }
    }

    private func remove() {
        do {
            var saved = try library()
            guard let id = selection, let item = saved.items.first(where: { $0.id == id }) else { throw LayoutPreset.Problem.missing }
            saved.remove(id)
            stored = try JSONEncoder().encode(saved)
            selection = nil
            if model.layoutSettings.regionProfileID == id {
                var settings = model.layoutSettings
                settings.regionProfileID = nil
                settings.regionProfileName = nil
                model.layoutSettings = settings
            }
            message = "Removed \(item.name)."
        } catch { message = error.localizedDescription }
    }
}
