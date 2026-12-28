import OffhandCore
import SwiftUI

/// The dashboard, laid out as N4UX's Windows Offhand Companion: the header, Setup and Advanced tabs, the main
/// actions, System Status, Configuration, and the footer.
struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @State private var advanced: Bool
    @State private var bodyHeight: CGFloat = 500
    private let statusExpanded: Bool
    private let fullHeight: Bool

    init(advanced: Bool = false, statusExpanded: Bool = false, fullHeight: Bool = false) {
        _advanced = State(initialValue: advanced)
        self.statusExpanded = statusExpanded
        self.fullHeight = fullHeight
    }

    private var availableBodyHeight: CGFloat {
        let screen = NSApp.keyWindow?.screen ?? NSScreen.main
        return max(240, (screen?.visibleFrame.height ?? 764) - 174)
    }

    private var dashboard: some View {
        VStack(spacing: 12) {
            TabsView(advanced: $advanced)
            if model.graphicsRecoveryAvailable {
                HStack {
                    Text("WoW returned to its earlier window size.").font(.callout)
                    Spacer()
                    Button("Reapply Confirmed Span") { model.recoverGraphicsReset() }
                }
            }
            if advanced {
                StartupCard()
                ClientRecoveryCard()
                LayoutPresetsCard()
                if #available(macOS 14.0, *) {
                    WorkspaceProjectionCard(projector: model.projector, source: model.virtualSource,
                                            checkSource: model.checkSourceChange, start: model.openProjection)
                }
                DiagnosticsCard()
                ActivityLogCard()
            } else {
                ActionsRow()
                if let latest = model.log.first {
                    Text(verbatim: latest).font(.caption)
                        .frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
                }
                StatusCard(expanded: statusExpanded)
                ConfigurationCard()
            }
            FooterRow()
        }.padding(16)
    }

    var body: some View {
        VStack(spacing: 0) {
            HeaderView()
            if model.trialPending { TrialActions().padding(.horizontal, 16).padding(.vertical, 8) }
            if fullHeight {
                dashboard
            } else {
                ScrollView {
                    dashboard.background(GeometryReader { geo in
                        Color.clear.preference(key: DashboardHeight.self, value: geo.size.height)
                    })
                }
                .frame(height: min(bodyHeight, availableBodyHeight - (model.trialPending ? 120 : 0)))
                .onPreferenceChange(DashboardHeight.self) { if $0 > 0 { bodyHeight = $0 } }
            }
        }
        // fits its content, as the Windows dashboard does: the window grows or shrinks with the tab
        .frame(width: 548)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.background)
        .foregroundColor(Theme.text)
        .preferredColorScheme(.dark)
        .alert("Review WoW Span", isPresented: $model.reviewingSpan) {
            Button("Start Test") { model.testSpan() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(model.spanReviewSummary)
        }
        .sheet(isPresented: $model.showHelp) { HelpView() }
        .onAppear {
            model.refreshStatus()
            model.updatePlan()
        }
    }
}

@MainActor private struct WorkspaceProjectionCard: View {
    @EnvironmentObject private var model: AppModel
    @State private var sizingMessage = ""
    @State private var calculatedMode: SourceDisplayMode?
    @ObservedObject var projector: WorkspaceProjector
    @ObservedObject var source: VirtualSourceController
    let checkSource: @MainActor () throws -> Void
    @AppStorage("virtualSourceWidth") private var width = "4500"
    @AppStorage("virtualSourceHeight") private var height = "1112"
    let start: @MainActor () -> Void

    init(projector: WorkspaceProjector, source: VirtualSourceController,
         checkSource: @escaping @MainActor () throws -> Void, start: @escaping @MainActor () -> Void) {
        self.projector = projector
        self.source = source
        self.checkSource = checkSource
        self.start = start
    }

    private func calculateSourceSize() {
        do {
            guard model.layoutSettings.mode == .dual, let game = model.display(model.mainhandID),
                  let work = model.display(model.workspaceID), game.name != source.name, work.name != source.name else {
                throw SourceDisplayError("In Setup, choose Two displays and select the Mainhand and Workspace monitors.")
            }
            let size = try ProjectionSourceSize(displays: model.displays, mainhandID: game.id, workspaceID: work.id,
                                                titleBar: model.currentTitleBar())
            width = String(size.mode.width)
            height = String(size.mode.height)
            calculatedMode = size.mode
            sizingMessage = "Calculated \(size.mode.resolution) for Mainhand \(game.number) and Workspace \(work.number). \(size.setupInstructions)"
            model.note(sizingMessage)
        } catch {
            calculatedMode = nil
            sizingMessage = error.localizedDescription
        }
    }

    var body: some View {
        GroupBox("Virtual display projection (experimental)") {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Source size (px)").font(.caption)
                    TextField("Width", text: $width).frame(width: 64)
                    Text("×")
                    TextField("Height", text: $height).frame(width: 64)
                    Button("Size from Selected Monitors") { calculateSourceSize() }
                        .disabled(source.busy || projector.running)
                }
                if !sizingMessage.isEmpty, calculatedMode.map({ width == String($0.width) && height == String($0.height) }) ?? true {
                    Text(sizingMessage).font(.caption).textSelection(.enabled)
                }
                HStack {
                    Text("Provider").font(.caption)
                    Picker("Provider", selection: $source.provider) {
                        ForEach(VirtualSourceController.ProviderKind.allCases) { kind in
                            Text(kind.label).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .disabled(source.isSourceConnected || source.busy || projector.running)
                }
                if source.provider == .native {
                    Text("If macOS asks what to show, select Extended Display. To save that choice, tick Set as Default if available, then click Choose Display. Recreate the display after reopening Companion.")
                        .font(.caption).fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Button("Create / Connect Source") { source.connect(width: width, height: height, allowed: checkSource) }
                    Button("Disconnect Source") { source.disconnect(allowed: checkSource) }
                        .disabled(!source.canDisconnectSource)
                }
                .disabled(source.busy || projector.running)
                if source.provider == .native && (source.activeNativeDisplayID != nil || source.hasPosition) {
                    HStack {
                        Button("Remember Position") { source.rememberPosition() }
                            .disabled(source.activeNativeDisplayID == nil)
                        Button("Forget Position") { source.forgetPosition() }
                            .disabled(!source.hasPosition)
                    }.disabled(source.busy || projector.running)
                    Text("Move the virtual display in System Settings > Displays > Arrange, then remember its position. Companion will try to restore it when you reconnect with the same monitors and size.")
                        .font(.caption).fixedSize(horizontal: false, vertical: true)
                }
                if let name = source.name { Text(name).font(.caption).textSelection(.enabled) }
                if !source.status.isEmpty { Text(source.status).font(.caption).textSelection(.enabled) }
                Text("Keep Mainhand and one Workspace on the same extended virtual display.")
                    .font(.caption)
                Picker("Projection outputs", selection: Binding<ProjectionSides.Side?>(
                    get: { projector.outputSides?.mainhand },
                    set: { projector.setOutputSide($0, source: source.activeNativeDisplayID, allowed: checkSource) }
                )) {
                    Text("Saved screens").tag(Optional<ProjectionSides.Side>.none)
                    Text("Mainhand left").tag(Optional(ProjectionSides.Side.left))
                    Text("Mainhand right").tag(Optional(ProjectionSides.Side.right))
                }
                .pickerStyle(.segmented)
                .disabled(source.busy || projector.running || model.trialPending || model.startingPreview)
                Text(projector.outputSides == nil
                    ? "Move the windows to remember their screens. For two identical monitors, choose a side to follow the arrangement in macOS Displays."
                    : "Workspace opens on the opposite side of the matching pair. Check left and right in macOS Displays before projecting.")
                    .font(.caption).fixedSize(horizontal: false, vertical: true)
                Toggle("Use system capture rate", isOn: Binding(
                    get: { projector.systemCaptureRate },
                    set: { projector.setSystemCaptureRate($0) }
                )).disabled(projector.running)
                Text("Removes the 60 fps limit until you quit Companion. May use more power. Stop projection to change this setting.")
                    .font(.caption).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button(projector.running ? "Stop Projection" : "Open Projection") {
                        if projector.running { projector.stop() } else { start() }
                    }.disabled(source.busy)
                    if projector.running {
                        Button(projector.borderless ? "Show Title Bars" : "Borderless") {
                            projector.toggleBorderless()
                        }
                        Button(projector.showPointerOverlay ? "Hide Pointer" : "Pointer Overlay") {
                            projector.togglePointerOverlay()
                        }
                    }
                    if projector.ready {
                        let enable = !projector.inputEnabled
                        Button(enable ? "Enable Input (Ctrl+Opt+Cmd+O)" : "Disable Input (Ctrl+Opt+Cmd+O)") {
                            let timestamp = NSApp.currentEvent?.cgEvent?.timestamp ?? DispatchTime.now().uptimeNanoseconds
                            projector.requestInput(enable, timestamp: timestamp)
                        }.disabled(projector.verifyingWindow)
                    }
                }
                if !projector.status.isEmpty {
                    Text(projector.status).font(.caption).textSelection(.enabled)
                }
                Text("Tips: 'Displays have separate Spaces' can stay ON with Split a display. Set macOS 'Click wallpaper to reveal desktop' to 'Only in Stage Manager'. Config.wtf vsync \"0\", gxTripleBuffer \"0\", maxFPSBk \"60\" cut input lag.")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct DashboardHeight: PreferenceKey {
    static let defaultValue: CGFloat = 500
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

// MARK: - header

struct HeaderView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            LogoView(size: 74)
            VStack(alignment: .leading, spacing: 3) {
                Text("OFFHAND")
                    .font(Theme.georgia(30))
                    .foregroundColor(Theme.gold)
                Text("Dual-wield your monitors")
                    .font(.system(size: 12, weight: .bold))
                Text("Multi-Monitor Companion for World of Warcraft")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.brass)
                Text(model.headerVersion)
                    .font(.system(size: 10).italic())
                    .foregroundColor(Theme.muted)
                HStack(spacing: 8) {
                    Button("Website") { model.open(AppModel.Link.website) }
                    Button("Discord") { model.open(AppModel.Link.discord) }
                    Button("CurseForge") { model.open(AppModel.Link.curseForge) }
                }
                .buttonStyle(OffhandButtonStyle(height: 25, fontSize: 11))
                .padding(.top, 4)
            }
            Spacer(minLength: 0)
            Button("?") { model.showHelp = true }
                .font(Theme.georgia(18))
                .buttonStyle(OffhandButtonStyle(kind: .primary, height: 34, fontSize: 18))
                .frame(width: 40)
                .accessibilityLabel("Companion Help and Setup Guide")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.header)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.border).frame(height: 2) }
    }
}

/// Offhand's logo (bundled by build-app.sh); a gold outline while running without it
struct LogoView: View {
    let size: CGFloat

    var body: some View {
        if let logo = Theme.logo {
            Image(nsImage: logo)
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
                .accessibilityLabel("Offhand logo")
        } else {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Theme.gold, lineWidth: 2)
                .frame(width: size, height: size)
        }
    }
}

// MARK: - tabs and actions

struct TabsView: View {
    @Binding var advanced: Bool

    var body: some View {
        HStack(spacing: 12) {
            tab("Setup", selected: !advanced) { advanced = false }
            tab("Advanced", selected: advanced) { advanced = true }
        }
    }

    private func tab(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(selected ? Theme.text : Theme.muted)
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(selected ? Theme.card : Theme.buttonBg)
                .overlay(Rectangle().stroke(selected ? Theme.border : Theme.borderDim, lineWidth: 1))
                .overlay(alignment: .bottom) { Rectangle().fill(selected ? Theme.gold : Color.clear).frame(height: 2) }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title + " tab")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct ActionsRow: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(spacing: 8) {
            Button("Span WoW Now") { model.span() }
                .buttonStyle(OffhandButtonStyle(kind: .primary, height: 44, fontSize: 13, fill: true))
                .keyboardShortcut(.defaultAction)
                .help("Move the WoW window to the selected display layout. Then type /reload in WoW to load the layout in Offhand.")
                .disabled(model.planProblem != nil)
            Button("Test WoW Span") { model.reviewSpan() }
                .buttonStyle(OffhandButtonStyle(height: 44, fontSize: 12, fill: true))
                .help("Try the window placement for 20 seconds. Keep it to write the addon layout.")
            Button("Restore Window") { model.restore() }
                .buttonStyle(OffhandButtonStyle(height: 44, fontSize: 12, fill: true))
                .help("Restore the selected client's saved window and layout.")
        }
        .disabled(model.trialPending)
    }
}

struct TrialActions: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if model.startingPreview {
                Text("Opening view-only previews…").font(.headline)
            } else {
                Text(model.previewPending
                     ? "Check both views. Keep Span opens projection, then type /reload in WoW."
                     : "Does the WoW window cover the area shown in the preview?")
                    .font(.headline).fixedSize(horizontal: false, vertical: true)
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text("Undoing in \(model.trialSecondsLeft) seconds.").font(.caption).monospacedDigit()
                }
            }
            HStack {
                Button("Keep Span") { model.keepTrial() }.disabled(model.startingPreview)
                Button("Undo Span") { model.undoTrial() }.keyboardShortcut(.cancelAction)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - System Status

struct StatusDot: View {
    let level: AppModel.Level

    var body: some View {
        Circle()
            .fill(level == .good ? Theme.green : (level == .attention ? Theme.amber : Theme.muted))
            .frame(width: 8, height: 8)
    }
}

struct StatusCard: View {
    @EnvironmentObject private var model: AppModel
    @State private var expanded: Bool

    init(expanded: Bool = false) {
        _expanded = State(initialValue: expanded)
    }

    var body: some View {
        Card("System Status", trailing: {
            if !expanded {
                HStack(spacing: 6) {
                    StatusDot(level: model.statusSummary.level)
                    Text(model.statusSummary.text)
                        .font(.system(size: 12))
                        .foregroundColor(model.statusSummary.level == .attention ? Theme.amber : Theme.muted)
                        .lineLimit(1)
                }
                .padding(.leading, 24)
            }
            Spacer()
            Button(expanded ? "Hide" : "Show") { expanded.toggle() }
                .buttonStyle(OffhandButtonStyle(height: 22, fontSize: 11))
        }) {
            if expanded {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(model.statusLines) { line in
                        HStack(spacing: 8) {
                            StatusDot(level: line.level)
                            Text(line.text)
                                .font(.system(size: 12))
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 6)
                            if let title = line.button, let action = line.action {
                                Button(title, action: action)
                                    .buttonStyle(OffhandButtonStyle(height: 22, fontSize: 11))
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Configuration

struct ConfigurationCard: View {
    @EnvironmentObject private var model: AppModel
    @State private var expanded = true

    var body: some View {
        Card("Configuration", trailing: {
            Spacer()
            Button(expanded ? "Hide" : "Show") { expanded.toggle() }
                .buttonStyle(OffhandButtonStyle(height: 22, fontSize: 11))
        }) {
            if expanded {
                if !model.runningClients.isEmpty {
                    Picker("WoW client", selection: Binding(get: {
                        model.selectedWowApp().flatMap { app in model.runningClients.first { $0.pid == app.processIdentifier }?.id } ?? ""
                    }, set: model.chooseClient)) {
                        Text("Select a running client").tag("")
                        ForEach(model.runningClients) { client in Text(client.label).tag(client.id) }
                    }
                    .disabled(model.trialPending)
                }
                Picker("Layout", selection: $model.layoutSettings.mode) {
                    ForEach(LayoutMode.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .disabled(model.trialPending)
                if model.layoutSettings.mode == .regions {
                    WorkspaceRegionEditor()
                } else if model.layoutSettings.mode == .dual {
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Span displays").font(.system(size: 12))
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(model.displays) { d in
                                Toggle(isOn: Binding(get: { model.isSpanned(d.id) }, set: { _ in model.toggleSpan(d.id) })) {
                                    Text(model.label(for: d, long: true)).font(.system(size: 12))
                                }
                                .toggleStyle(.checkbox)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
                        .background(Theme.field)
                        .help("Select the two displays WoW's window should cover.")
                        Button("Identify Displays") { model.identifyDisplays() }
                            .buttonStyle(OffhandButtonStyle(height: 30, fontSize: 12, fill: true))
                            .help("Label every connected screen with the same Display number and role Offhand uses.")
                    }
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Mainhand (game)").font(.system(size: 12))
                        if model.spanIDs.count == 2 {
                            Picker("Mainhand (game)", selection: Binding(get: { model.mainhandID }, set: { model.chooseMainhand($0) })) {
                                ForEach(model.displays.filter { model.isSpanned($0.id) }) { d in
                                    Text(model.label(for: d, long: false)).tag(d.id)
                                }
                            }
                            .labelsHidden()
                            .help("The display with the 3D game view and Blizzard's combat UI. The other selected display becomes the Offhand workspace.")
                        } else {
                            Text("Select two displays.")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.amber)
                        }
                        if let problem = model.planProblem, model.spanIDs.count == 2 {
                            Text(problem)
                                .font(.system(size: 11))
                                .foregroundColor(Theme.amber)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .disabled(model.trialPending)
                } else {
                    Picker("Display", selection: Binding(get: { model.mainhandID }, set: model.chooseSingleDisplay)) {
                        if model.display(model.mainhandID) == nil { Text("Select a display").tag(UInt32(0)) }
                        ForEach(model.displays) { d in Text(model.label(for: d, long: true)).tag(d.id) }
                    }
                    .disabled(model.trialPending)
                    HStack {
                        Picker("Game", selection: $model.layoutSettings.gameOnLeft) {
                            Text("Left").tag(true)
                            Text("Right").tag(false)
                        }
                        if model.layoutSettings.mode == .partial {
                            Picker("Place window on", selection: $model.layoutSettings.occupiedRight) {
                                Text("Left edge").tag(false)
                                Text("Right edge").tag(true)
                            }
                        }
                    }
                    .disabled(model.trialPending)
                    if model.layoutSettings.mode == .partial {
                        HStack {
                            Text("Window width (px)")
                            TextField("Window width", value: $model.layoutSettings.occupiedWidth, format: .number.grouping(.never))
                            Text("Workspace (px)")
                            TextField("Workspace width", value: $model.layoutSettings.workspaceWidth, format: .number.grouping(.never))
                        }
                        .disabled(model.trialPending)
                    }
                    if let problem = model.planProblem { Text(problem).font(.caption).foregroundColor(Theme.amber) }
                }
                if model.layoutSettings.mode == .regions {
                    Text(model.preview == nil ? "Requested areas" : "Window preview")
                        .font(.caption).foregroundColor(Theme.muted)
                }
                DisplayMap(displays: model.displays, mainhandID: model.mainhandID, workspaceID: model.workspaceID,
                           plan: model.preview, draft: model.layoutSettings.mode == .regions ? model.layoutSettings.regions : nil)
                    .frame(height: model.layoutSettings.mode == .regions ? 126 : 80)
            }
        }
    }
}

// MARK: - Advanced

struct StartupCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Card("Workspace and Startup", trailing: { Spacer() }) {
            Toggle("Auto-span WoW on launch", isOn: $model.autoSpan)
                .toggleStyle(.checkbox)
                .font(.system(size: 12))
                .help("Off by default. When on, Offhand spans WoW each time it starts, and again when displays change. Span WoW Now stays available either way.")
            HStack(spacing: 10) {
                Text("Auto-span delay (sec)").font(.system(size: 12))
                Stepper(value: $model.autoSpanDelay, in: 0...60) {
                    Text("\(model.autoSpanDelay)")
                        .font(.system(size: 12).monospacedDigit())
                        .frame(minWidth: 24, alignment: .trailing)
                }
                .help("Wait time after WoW's window appears before spanning it (0–60 seconds).")
            }
            Text("Test your layout with Span WoW Now before turning on automatic spanning.")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
        }
    }
}

struct ClientRecoveryCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if model.selectedForeverFolder != nil {
            Card("Forever layout recovery", trailing: { Spacer() }) {
                Toggle("Save a layout snapshot after WoW exits", isOn: Binding(
                    get: { model.foreverRecoveryEnabled }, set: model.setForeverRecovery))
                    .toggleStyle(.checkbox)
                Text("Uses the latest valid account and its character layouts in this Forever installation. Close all WoW clients to save a snapshot.")
                    .font(.caption).foregroundColor(Theme.muted)
                Button(model.foreverSnapshotBusy ? "Saving snapshot…" : "Save Snapshot Now") { model.snapshotForeverNow() }
                    .disabled(model.foreverSnapshotBusy || !model.runningClients.isEmpty || model.addon?.installed != true)
            }
        } else if GraphicsResetRecovery.supports(clientFolder: model.wowFolder?.lastPathComponent ?? "") {
            Card("Graphics reset recovery", trailing: { Spacer() }) {
                Toggle("Offer to reapply a confirmed span", isOn: $model.graphicsRecoveryEnabled)
                    .toggleStyle(.checkbox)
                Text("If WoW returns to its earlier window size, you can reapply the confirmed span from the dashboard or menu bar.")
                    .font(.caption).foregroundColor(Theme.muted)
            }
        }
    }
}

struct DiagnosticsCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Card("Display Diagnostics", trailing: { Spacer() }) {
            DisplayMap(displays: model.displays, mainhandID: model.mainhandID, workspaceID: model.workspaceID,
                       plan: model.preview, draft: model.layoutSettings.mode == .regions ? model.layoutSettings.regions : nil)
                .frame(height: 130)
            if let problem = model.planProblem {
                Text(problem).font(.system(size: 11)).foregroundColor(Theme.amber)
            } else {
                Text(model.planSummary)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                Button("Write Layout From Window") { model.writeLayoutFromWindow() }
                    .buttonStyle(OffhandButtonStyle(height: 30, fontSize: 12, fill: true))
                    .disabled(model.trialPending || model.planProblem != nil || !model.wowRunning)
                    .help("Read the selected game window and write its layout after you place it manually.")
                Button("Write Planned Layout") { model.span(move: false) }
                    .buttonStyle(OffhandButtonStyle(height: 30, fontSize: 12, fill: true))
                    .disabled(model.trialPending || model.planProblem != nil)
                    .help("Write the preview dimensions for a window you plan to place manually.")
            }
            HStack(spacing: 10) {
                Button("Display Troubleshooting") { model.showHelp = true }
                    .buttonStyle(OffhandButtonStyle(height: 30, fontSize: 12, fill: true))
                Button("Copy Display Diagnostics") { model.copyDiagnostics() }
                    .buttonStyle(OffhandButtonStyle(height: 30, fontSize: 12, fill: true))
            }
        }
    }
}

struct ActivityLogCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Card("Activity Log", trailing: { Spacer() }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(model.log.enumerated()), id: \.offset) { item in
                        Text(verbatim: item.element)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(Theme.logText)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(6)
            }
            .frame(height: 140)
            .background(Theme.logBg)
        }
    }
}

// MARK: - footer

struct FooterRow: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            Button("Hide to Menu Bar") { NSApp.keyWindow?.close() }
                .buttonStyle(OffhandButtonStyle(kind: .quiet, height: 30, fontSize: 12, fill: true))
                .help("Hide the dashboard. Offhand Companion keeps running in the menu bar, so auto-span still works.")
            Button("Mac Test Builds") { model.open(AppModel.Link.macBuilds) }
                .buttonStyle(OffhandButtonStyle(height: 30, fontSize: 12, fill: true))
                .help("Open the Mac build downloads on GitHub. Testers can also get the ZIPs in the Mac contributor thread on Discord.")
            Button("Exit Companion") { NSApp.terminate(nil) }
                .buttonStyle(OffhandButtonStyle(kind: .danger, height: 30, fontSize: 12, fill: true))
                .help("Stop monitoring and quit. WoW's window stays where it is.")
        }
        .padding(.top, 4)
    }
}

// MARK: - help

struct HelpView: View {
    @Environment(\.dismiss) private var dismiss

    private let steps: [(String, String)] = [
        ("Window control", "Allow Offhand Companion in System Settings > Privacy & Security > Accessibility. It moves WoW's window. After a new build of the app, macOS may ask again."),
        ("One window across displays", "Turn off \"Displays have separate Spaces\" in System Settings > Desktop & Dock > Mission Control, then log out and back in."),
        ("WoW client", "Select the running client in Setup. With several clients open, check the installation and PID. The WoW Folder button selects the client folder containing Interface/AddOns/Offhand."),
        ("Windowed mode", "In WoW: Options > Graphics > Display Mode > Windowed."),
        ("Workspaces", "Choose a layout in Setup. For multiple workspaces, select a template, assign each area to a display and choose the primary workspace. All visible parts of the WoW window must belong to the game or a workspace."),
        ("Span", "Choose Test WoW Span and check the window against the preview. Choose Keep Span within 20 seconds, then type /reload in WoW. Check panel placement and clicks in each workspace."),
        ("Report and restore", "Before restoring, use Copy Display Diagnostics in Advanced and run /offhand diag full in WoW. Restore Window returns WoW to its saved single-display position when available, or centers it on a display."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Companion Help and Setup Guide")
                .font(Theme.georgia(18))
                .foregroundColor(Theme.gold)
            ForEach(steps, id: \.0) { step in
                VStack(alignment: .leading, spacing: 3) {
                    Text(step.0).font(.system(size: 12, weight: .bold))
                    Text(step.1)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack {
                Spacer()
                Button("Close") { dismiss() }
                    .buttonStyle(OffhandButtonStyle(kind: .primary, height: 30, fontSize: 12))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 460)
        .background(Theme.background)
        .foregroundColor(Theme.text)
    }
}

// MARK: - display map

/// The displays as macOS arranges them, coloured as N4UX's layout diagrams: game green, workspace amber.
struct DisplayMap: View {
    let displays: [Display]
    let mainhandID: UInt32
    let workspaceID: UInt32
    var plan: SpanPlan? = nil
    var draft: MultiWorkspaceLayout? = nil

    private struct Block: Identifiable {
        let id: String
        let label: String
        let color: Color
        let rect: ScreenRect
    }

    private func workspace(_ id: String, primary: String?, rect: ScreenRect) -> Block {
        let color: Color
        switch id {
        case "B": color = Theme.rgb(56, 99, 150)
        case "C": color = Theme.rgb(128, 78, 137)
        default: color = Theme.workspaceArea
        }
        return Block(id: id, label: id == primary ? "\(id) · primary" : id, color: color, rect: rect)
    }

    private func draftRect(_ selection: RegionSelection) -> ScreenRect? {
        let matches = displays.filter { $0.persistentID == selection.displayID }
        guard matches.count == 1, let screen = matches.first, screen.scale > 0 else { return nil }
        guard let rect = selection.rect else { return screen.frame }
        guard rect.width > 0, rect.height > 0 else { return nil }
        let box = ScreenRect(x: screen.frame.x + Double(rect.x) / screen.scale,
                             y: screen.frame.y + Double(rect.y) / screen.scale,
                             width: Double(rect.width) / screen.scale, height: Double(rect.height) / screen.scale)
        return screen.frame.intersection(box)
    }

    private var blocks: [Block] {
        if let p = plan {
            let game = Block(id: "game", label: "Mainhand", color: Theme.gameArea, rect: p.desktopRect(p.game))
            if case .regions = p.layout {
                return [game] + p.regions.map { workspace($0.id, primary: p.primaryWorkspace, rect: p.desktopRect($0.rect)) }
            }
            return [game, Block(id: "workspace", label: "Offhand", color: Theme.workspaceArea,
                                rect: p.desktopRect(p.workspaceRect))]
        }
        guard let config = draft else { return [] }
        var result: [Block] = []
        if let game = draftRect(config.game) { result.append(Block(id: "game", label: "Mainhand", color: Theme.gameArea, rect: game)) }
        result += config.workspaces.compactMap { w in
            draftRect(w.area).map { workspace(w.id, primary: config.primaryWorkspace, rect: $0) }
        }
        return result
    }

    private var outline: ScreenRect? {
        if let plan = plan { return plan.frame }
        let areas = blocks.map(\.rect)
        return areas.isEmpty ? nil : ScreenRect.union(areas)
    }

    var body: some View {
        GeometryReader { geo in
            let all = ScreenRect.union(displays.map { $0.frame })
            let viewW = Double(geo.size.width), viewH = Double(geo.size.height)
            let k = DisplayMap.fit(all, width: viewW, height: viewH)
            let offsetX = (viewW - all.width * k) / 2
            let offsetY = (viewH - all.height * k) / 2
            ZStack(alignment: .topLeading) {
                ForEach(displays) { d in
                    let isGame = d.id == mainhandID
                    let isWork = d.id == workspaceID
                    Rectangle().fill(Theme.field)
                        .overlay(Rectangle().strokeBorder(isGame || isWork ? Theme.border : Theme.borderDim))
                        .frame(width: d.frame.width * k, height: d.frame.height * k)
                        .offset(x: offsetX + (d.frame.x - all.x) * k, y: offsetY + (all.top - d.frame.top) * k)
                }
                ForEach(blocks) { area in
                    region(area.label, color: area.color, rect: area.rect, scale: k)
                        .opacity(plan == nil ? 0.68 : 1)
                        .offset(x: offsetX + (area.rect.x - all.x) * k, y: offsetY + (all.top - area.rect.top) * k)
                }
                if let frame = outline {
                    Rectangle().strokeBorder(plan == nil ? Theme.dangerText : Theme.gold,
                                             style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .frame(width: frame.width * k, height: frame.height * k)
                        .offset(x: offsetX + (frame.x - all.x) * k, y: offsetY + (all.top - frame.top) * k)
                        .accessibilityHidden(true)
                }
                ForEach(displays) { d in
                    if d.frame.width * k >= 15, d.frame.height * k >= 19 {
                        Text("\(d.number)").font(.system(size: 10, weight: .bold))
                            .foregroundColor(Theme.text)
                            .padding(.horizontal, 3)
                            .background(Theme.card)
                            .offset(x: offsetX + (d.frame.x - all.x) * k + 2,
                                    y: offsetY + (all.top - d.frame.top) * k + 2)
                            .accessibilityLabel("Display \(d.number), \(d.name), \(d.pixelWidth) by \(d.pixelHeight)")
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
    }

    private func region(_ label: String, color: Color, rect: ScreenRect, scale: Double) -> some View {
        Rectangle().fill(color)
            .overlay {
                if rect.width * scale >= 45, rect.height * scale >= 22 {
                    Text(verbatim: label).font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.text)
                }
            }
            .frame(width: rect.width * scale, height: rect.height * scale)
            .accessibilityLabel(Text(verbatim: label))
    }

    /// the scale that fits every display in the view, with a small margin
    static func fit(_ all: ScreenRect, width: Double, height: Double) -> Double {
        guard all.width > 0, all.height > 0 else { return 0 }
        return max(0, min((width - 8) / all.width, (height - 8) / all.height))
    }
}

// MARK: - Identify Displays

/// One screen's label, as the Windows Companion's display identifier shows it.
struct IdentifyView: View {
    let number: Int
    let role: String
    let details: String
    let close: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Text(verbatim: "DISPLAY \(number)")
                .font(Theme.georgia(64))
                .foregroundColor(Theme.goldBright)
            Text(role)
                .font(.system(size: 30, weight: .bold))
                .foregroundColor(Theme.text)
            Text(details)
                .font(.system(size: 19))
                .foregroundColor(Theme.text)
            Spacer()
            Text("Closes automatically • Click to close now")
                .font(.system(size: 13))
                .foregroundColor(Theme.gold)
                .padding(.bottom, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .overlay(Rectangle().stroke(Theme.gold, lineWidth: 4))
        .contentShape(Rectangle())
        .onTapGesture(perform: close)
    }
}
