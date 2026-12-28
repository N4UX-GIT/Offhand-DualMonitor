import AppKit
import CoreGraphics
import SwiftUI
import OffhandCore
import WorkspaceProjection

/// The app's state and actions. Everything runs on the main thread (SwiftUI, timers and the notifications it
/// listens to are all delivered there).
final class AppModel: ObservableObject {
    static let savedLayoutsKey = "namedLayoutsV1"
    @Published private(set) var displays: [Display] = []
    @Published private(set) var mainhandID: UInt32 = 0 { didSet { if mainhandID != oldValue { updatePlan() } } }
    @Published private(set) var workspaceID: UInt32 = 0 { didSet { if workspaceID != oldValue { updatePlan() } } }
    @Published private(set) var wowFolder: URL?
    @Published private(set) var addon: AddonInstall.Status?
    @Published private(set) var runningClients: [RunningClient] = []
    @Published private(set) var selectedClientID = ""
    @Published private(set) var monitoringPaused = false
    private var monitoringGeneration = UUID()
    @Published private var foreverFolders = Set<String>()
    @Published private var snapshotJobs = Set<String>()
    private var automaticSnapshotWrites: [String: SnapshotWritePermission] = [:]
    private var repeatSnapshotAfterExit = Set<String>()
    private var foreverExitWatch = ForeverExitWatch()
    private let snapshotQueue = DispatchQueue(label: "Offhand.ForeverRecovery", qos: .utility)
    @Published private(set) var preview: SpanPlan?
    @Published var layoutSettings = LayoutSettings() {
        didSet {
            guard !loading, layoutSettings != oldValue else { return }
            if !demoTitleBar, let saved = try? JSONEncoder().encode(layoutSettings) { defaults.set(saved, forKey: "layoutSettings") }
            updatePlan()
        }
    }
    @Published var autoSpan = false { didSet { if autoSpan != oldValue { defaults.set(autoSpan, forKey: Keys.autoSpan); note("Auto-Span on launch: \(autoSpan)") } } }
    /// seconds to wait after WoW's window appears before spanning it (the Windows Companion's default: 15)
    @Published var autoSpanDelay = 15 { didSet { if autoSpanDelay != oldValue { defaults.set(autoSpanDelay, forKey: Keys.autoSpanDelay) } } }
    @Published var graphicsRecoveryEnabled = false {
        didSet {
            guard !loading, oldValue != graphicsRecoveryEnabled else { return }
            defaults.set(graphicsRecoveryEnabled, forKey: Keys.graphicsRecovery)
            monitorConfirmedGraphicsSpan()
        }
    }
    @Published private(set) var graphicsRecoveryAvailable = false
    @Published private(set) var trusted = false
    @Published private(set) var separateSpaces = false
    @Published private(set) var wowRunning = false
    @Published private(set) var wowWindow = ""
    @Published private(set) var planSummary = ""
    @Published private(set) var planProblem: String?
    @Published private(set) var log: [String] = []
    @Published private(set) var trialPending = false
    /// the Help / Setup Guide sheet
    @Published var showHelp = false

    private enum Keys {
        static let wowFolder = "wowFolder"
        static let mainhandID = "mainhandID", mainhandName = "mainhandName"
        static let workspaceID = "workspaceID", workspaceName = "workspaceName"
        static let mainUUID = "mainhandUUID", workspaceUUID = "workspaceUUID"
        static let autoSpan = "autoSpan", autoSpanDelay = "autoSpanDelay"
        static let monitoringPaused = "monitoringPaused"
        static let chosen = "displaysChosen"
        static let graphicsRecovery = "graphicsResetRecovery"
    }

    private let defaults: UserDefaults
    private var observers: [NSObjectProtocol] = []
    private var statusTimer: Timer?
    private var statusPollPeak: TimeInterval = 0
    private var pollPeaks: [String: TimeInterval] = [:]
    private let passivePoll = PassiveWindowPoll()

    private func timedPoll(_ name: String, _ work: () -> Void) {
        let start = ProcessInfo.processInfo.systemUptime
        work()
        pollPeaks[name] = max(pollPeaks[name] ?? 0, ProcessInfo.processInfo.systemUptime - start)
    }

    var pollSummary: String {
        let stages = pollPeaks.keys.sorted().map { "\($0)=\(Int(((pollPeaks[$0] ?? 0) * 1000).rounded()))" }
        return "Poll stage peaks since launch (ms): " + stages.joined(separator: " ")
            + " backgroundAX=\(Int((passivePoll.peak * 1000).rounded())) skipped=\(passivePoll.skipped) expired=\(passivePoll.expired)"
    }
    private var launchTimer: Timer?
    private var displayTimer: Timer?
    private var launchApp: NSRunningApplication?
    private var originalWindows: [pid_t: (window: WowWindow, frame: ScreenRect, display: Display)] = [:]
    private struct PendingTrial {
        let window: WowWindow
        var frames: WindowTrial
        let screens: [Display]
        let install: AddonInstall
        let bridgeBefore: ManagedTopology.Snapshot
        let selection: String
        let layout: SpanPlan
    }
    private let windowCoverage = WindowCoverage()
    private var lastFailedPlacement: [String] = []
    private var lastAspectPreparation: String?
    private var lastVerifiedRestore: WowWindow?
    private var placementID: UUID? { didSet { passivePoll.invalidate() } }
    private var trial: PendingTrial?
    private var spanPreview: SpanPreview?
    @Published private(set) var startingPreview = false
    var previewPending: Bool { spanPreview != nil }

    private func previews(_ layout: SpanPlan) -> Bool {
        if #available(macOS 14, *) {
            return layout.mainhand.id == virtualSource.activeNativeDisplayID &&
                layout.selectedDisplays.count == 1 && layout.regions.count <= 1
        }
        return false
    }
    private var trialDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Offhand Companion/Window Trial", isDirectory: true)
    private var activeTrialJournal: TrialJournal?
    private var lastTrialNotice: String?
    let projector = WorkspaceProjector()
    let virtualSource = VirtualSourceController()
    // Placement actions and observers execute on the main thread. Install teardown when opening the UI.
    private var endProjection: (() -> Void)?
    private var confirmedSpan: (placement: PendingTrial, contents: Data)?
    private var nextRepairCheck: TimeInterval = 0
    private var repairError: String?
    private var graphicsRecovery: GraphicsResetRecovery?
    var trialSecondsLeft: Int { Int(ceil(trial?.frames.remaining(now: Date()) ?? 0)) }
    var nativeTrialPending: Bool {
        guard let source = virtualSource.activeNativeDisplayID else { return false }
        return trial?.layout.mainhand.id == source
    }
    private var trialTimer: Timer?
    private var launchTries = 0, launchSeen = 0
    private var windowSince: Date?
    private var identifyWindows: [NSWindow] = []
    private var loading = true

    init(defaults: UserDefaults = .standard, trialDirectory: URL? = nil) {
        self.defaults = defaults
        if let trialDirectory { self.trialDirectory = trialDirectory }
        monitoringPaused = defaults.bool(forKey: Keys.monitoringPaused)
        foreverFolders = Set(defaults.stringArray(forKey: "foreverRecoveryFolders") ?? [])
        if let data = defaults.data(forKey: "layoutSettings"),
           var saved = try? JSONDecoder().decode(LayoutSettings.self, from: data) {
            // The library owns the name if Companion quit between the two preference writes.
            if let id = saved.regionProfileID, let data = defaults.data(forKey: Self.savedLayoutsKey),
               let library = try? JSONDecoder().decode(LayoutPresets.self, from: data),
               let item = library.items.first(where: { $0.id == id }) { saved.regionProfileName = item.name }
            layoutSettings = saved
        }
        if let path = defaults.string(forKey: Keys.wowFolder) {
            wowFolder = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            wowFolder = AddonInstall.findDefault()
        }
        autoSpan = defaults.bool(forKey: Keys.autoSpan)
        graphicsRecoveryEnabled = defaults.bool(forKey: Keys.graphicsRecovery)
        if let delay = defaults.object(forKey: Keys.autoSpanDelay) as? Int { autoSpanDelay = min(60, max(0, delay)) }
        refreshDisplays()
        refreshStatus()
        loading = false
        updatePlan()

        let workspace = NSWorkspace.shared.notificationCenter
        observers.append(workspace.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication, WowWindow.isWoW(app) else { return }
            self?.observeForeverLaunch(app)
            self?.refreshStatus()
            self?.watchLaunch(app)
        })
        observers.append(workspace.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication, WowWindow.isWoW(app) else { return }
            if self?.launchApp == app { self?.launchTimer?.invalidate(); self?.launchApp = nil }
            self?.originalWindows.removeValue(forKey: app.processIdentifier)
            if self?.confirmedSpan?.placement.window.app == app { self?.confirmedSpan = nil }
            self?.setAutoHold(false, for: app)
            if self?.lastVerifiedRestore?.app == app { self?.lastVerifiedRestore = nil }
            if self?.trial?.window.app == app { self?.undoTrial() }
            self?.refreshStatus()
        })
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            self?.displaysChanged()
        })
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            self?.endProjection?()
            self?.stopObservingPlacement()
            self?.undoTrial()
            self?.passivePoll.invalidate()
            try? self?.windowCoverage.withdraw()
        })
        for event in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            observers.append(workspace.addObserver(forName: event, object: nil, queue: .main) { [weak self] _ in
                self?.endProjection?()
                if self?.previewPending == true { self?.undoTrial() }
                self?.stopObservingPlacement()
                self?.stopGraphicsRecovery()
                self?.passivePoll.invalidate()
                try? self?.windowCoverage.withdraw()
            })
        }
        statusTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pollStatus() }
        }
        note("Offhand Companion for macOS started. Offhand is made by N4UX.")
    }

    /// A fixed example state for --render-screens (no timers, no notifications, nothing read from this Mac):
    /// a MacBook's built-in display as the workspace and a 2560 x 1440 monitor as Mainhand.
    init(demo firstRun: Bool) {
        defaults = .standard
        displays = [
            Display(number: 1, id: 1, name: "Built-in Retina Display", frame: ScreenRect(x: 0, y: 0, width: 1470, height: 956), scale: 2, isPrimary: true, persistentID: "demo-retina"),
            Display(number: 2, id: 2, name: "LG HDR QHD", frame: ScreenRect(x: 1470, y: 0, width: 2560, height: 1440), scale: 1, isPrimary: false, persistentID: "demo-main"),
        ]
        mainhandID = 2
        workspaceID = 1
        wowFolder = URL(fileURLWithPath: "/Applications/World of Warcraft/_forever_", isDirectory: true)
        addon = AddonInstall.status(fromTOC: "## Version: 2.1.5-beta.44\n## X-Offhand-Topology-Schemas: 1,2,3\n## X-Offhand-Companion-Protocol: 1\n## X-Offhand-Max-Workspaces: 3\n", coreExists: true)
        trusted = !firstRun
        separateSpaces = firstRun
        wowRunning = !firstRun
        wowWindow = firstRun ? "" : "4030 x 1440 points, windowed"
        autoSpan = !firstRun
        log = firstRun ? [
            "13:38:02  WoW folder: /Applications/World of Warcraft/_forever_. Offhand 2.1.5-beta.33 found.",
            "13:38:01  Offhand Companion for macOS started. Offhand is made by N4UX.",
        ] : [
            "13:41:07  Layout written: WoW draws 4030 x 1412 pixels. In WoW: /reload, then /offhand diag.",
            "13:41:07  WoW's window now covers both displays.",
            "13:40:52  WoW started: spanning once its window is up.",
            "13:40:31  WoW folder: /Applications/World of Warcraft/_forever_. Offhand 2.1.5-beta.33 found.",
            "13:40:30  Auto-Span on launch: true",
            "13:40:30  Offhand Companion for macOS started. Offhand is made by N4UX.",
        ]
        loading = false
        demoTitleBar = true
        updatePlan()
    }

    /// set by the demo state: plan with WoW's standard title bar without asking macOS for WoW's window
    private var demoTitleBar = false

    func configureMultiWorkspaceDemo() {
        guard demoTitleBar else { return }
        let left = RegionSelection(displayID: "demo-retina", rect: PixelRect(x: 0, y: 0, width: 1470, height: 1912))
        let right = RegionSelection(displayID: "demo-retina", rect: PixelRect(x: 1470, y: 0, width: 1470, height: 1912))
        setRegionLayout(MultiWorkspaceLayout(game: RegionSelection(displayID: "demo-main"),
            workspaces: [NamedWorkspace(id: "A", area: left), NamedWorkspace(id: "B", area: right)], primaryWorkspace: "B"))
        log = ["Example layout for a MacBook and an external display."]
    }

    deinit {
        statusTimer?.invalidate()
        launchTimer?.invalidate()
        trialTimer?.invalidate()
        displayTimer?.invalidate()
        for o in observers {
            NSWorkspace.shared.notificationCenter.removeObserver(o)
            NotificationCenter.default.removeObserver(o)
        }
    }

    // MARK: - state

    func toggleMonitoring() {
        if previewPending { undoTrial() }
        endProjection?()
        monitoringPaused.toggle()
        defaults.set(monitoringPaused, forKey: Keys.monitoringPaused)
        passivePoll.invalidate()
        monitoringGeneration = UUID()
        launchTimer?.invalidate()
        launchApp = nil
        displayTimer?.invalidate()
        stopGraphicsRecovery()
        foreverExitWatch = ForeverExitWatch()
        repeatSnapshotAfterExit.removeAll()
        // A timed test was explicitly requested and keeps its own rollback deadline.
        if monitoringPaused {
            try? windowCoverage.withdraw()
            for write in automaticSnapshotWrites.values { write.cancel() }
            note("Background monitoring paused. Manual controls remain available.")
        } else {
            note("Background monitoring resumed.")
            refreshDisplays()
            updatePlan()
            refreshStatus()
            guard trial == nil, !recoverDisconnectedDisplay() else { return }
            if let app = selectedWowApp(), confirmedSpan?.placement.window.app != app {
                watchLaunch(app)
            }
            monitorConfirmedGraphicsSpan()
        }
    }

    var install: AddonInstall? { wowFolder.map { AddonInstall(wowFolder: $0) } }

    func display(_ id: UInt32) -> Display? { displays.first(where: { $0.id == id }) }

    func refreshDisplays() {
        displays = Screens.read()
        // the saved choice: by macOS's display ID, else by name (IDs can change when displays reconnect)
        mainhandID = match(savedID: Keys.mainhandID, savedName: Keys.mainhandName, savedUUID: Keys.mainUUID, current: mainhandID)
        workspaceID = match(savedID: Keys.workspaceID, savedName: Keys.workspaceName, savedUUID: Keys.workspaceUUID, current: workspaceID)
        guard !defaults.bool(forKey: Keys.chosen) else { return }
        // until displays are chosen: the main display plays, the next is the workspace
        if mainhandID == 0, let primary = displays.first(where: { $0.isPrimary }) ?? displays.first { mainhandID = primary.id }
        if workspaceID == 0 || workspaceID == mainhandID, let other = displays.first(where: { $0.id != mainhandID }) {
            workspaceID = other.id
        }
    }

    private func match(savedID: String, savedName: String, savedUUID: String, current: UInt32) -> UInt32 {
        if let uuid = defaults.string(forKey: savedUUID) {
            let matches = displays.filter { $0.persistentID == uuid }
            return matches.count == 1 ? matches[0].id : 0
        }
        let name = defaults.string(forKey: savedName)
        if let d = display(current), name == nil || name == d.name { return d.id }
        let id = UInt32(truncatingIfNeeded: defaults.integer(forKey: savedID))
        if let d = display(id), name == nil || name == d.name { return d.id }
        if let name = name {
            let matches = displays.filter { $0.name == name }
            if matches.count == 1 { return matches[0].id }
        }
        return 0
    }

    func chooseDisplays(main: UInt32, workspace: UInt32) {
        defaults.set(true, forKey: Keys.chosen)
        defaults.set(Int(main), forKey: Keys.mainhandID)
        defaults.set(display(main)?.name, forKey: Keys.mainhandName)
        defaults.set(display(main)?.persistentID, forKey: Keys.mainUUID)
        defaults.set(Int(workspace), forKey: Keys.workspaceID)
        defaults.set(display(workspace)?.name, forKey: Keys.workspaceName)
        defaults.set(display(workspace)?.persistentID, forKey: Keys.workspaceUUID)
        mainhandID = main
        workspaceID = workspace
    }

    func chooseSingleDisplay(_ id: UInt32) {
        guard display(id) != nil else { return }
        chooseDisplays(main: id, workspace: workspaceID == id ? mainhandID : workspaceID)
    }

    private static let recordingGuidance = "Allow Screen Recording. Open System Settings > Privacy & Security > Screen & System Audio Recording. Enable Offhand Companion, or use + to add the copy you are running. Quit and reopen Companion."

    @MainActor func pollStatus() {
        let started = ProcessInfo.processInfo.systemUptime
        if projector.running {
            // Avoid synchronous cross-process AX requests on the frame delivery
            // thread. The watchdog validates the kept window and stops on change.
            // Launch, termination and display notifications remain active.
            let allowed = Accessibility.isTrusted()
            if trusted != allowed { trusted = allowed }
            if !allowed && projector.inputEnabled { projector.disarm(statusMessage: "Allow Accessibility to resume input.") }
            timedPoll("projectedCoverage") {
                guard !demoTitleBar else { return }
                projector.requestCoverage { [weak self] coverage in
                    guard let self else { return }
                    self.timedPoll("publishCoverage") {
                        self.observeWindowCoverage(projected: coverage)
                    }
                }
            }
            projector.recordStatusPoll(started: started)
        } else {
            timedPoll("clientsAndAddon") { refreshStatus(readWindow: false) }
            timedPoll("repair") { repairConfirmedSpanIfNeeded() }
            timedPoll("graphics") { checkGraphicsReset() }
            pollWindow()
        }
        statusPollPeak = max(statusPollPeak, ProcessInfo.processInfo.systemUptime - started)
    }

    @MainActor private func pollWindow() {
        guard !demoTitleBar else { return }
        guard trusted, let app = selectedWowApp(), placementID == nil, trial == nil, !hasInterruptedTrial else {
            passivePoll.invalidate()
            try? windowCoverage.withdraw()
            return
        }
        let session = holdID(app)
        passivePoll.start(read: { PassiveWindowSample.read(app) }) { [weak self] sample in
            guard let self, !self.projector.running, self.placementID == nil, self.trial == nil,
                  !self.hasInterruptedTrial, let current = self.selectedWowApp(),
                  self.holdID(current) == session, !app.isTerminated, self.trusted, Accessibility.isTrusted()
            else { return }
            self.timedPoll("coverageAndStatus") {
                self.showWindow(frame: sample?.frame, titled: sample?.titled == true)
                self.observeWindowCoverage(sample: sample)
            }
        }
    }

    func refreshStatus() { refreshStatus(readWindow: true) }

    private func refreshStatus(readWindow: Bool) {
        if readWindow { passivePoll.invalidate() }
        guard !demoTitleBar else { return } // the example state for --render-screens stays as it is
        trusted = Accessibility.isTrusted()
        separateSpaces = Screens.separateSpaces
        recoverInterruptedTrial()
        let clients = liveClients()
        let choices = clients.map { $0.choice }
        observeForeverClients(choices.map { $0.folder?.standardizedFileURL.path })
        if choices != runningClients { runningClients = choices }
        if !selectedClientID.isEmpty, !choices.contains(where: { $0.id == selectedClientID }) { selectedClientID = "" }
        if wowFolder == nil, choices.count == 1 { wowFolder = choices[0].folder }
        let installed = install?.status()
        if addon != installed {
            addon = installed
            updatePlan()
        }
        wowRunning = selectedWowApp() != nil
        if !wowRunning || !trusted {
            showWindow(frame: nil, titled: false)
        } else if readWindow {
            let window = selectedWowWindow()
            showWindow(frame: window?.frame, titled: window?.hasTitleBar == true)
        }
    }

    private func showWindow(frame: ScreenRect?, titled: Bool) {
        if let f = frame {
            wowWindow = "\(Geometry.format(f.width)) x \(Geometry.format(f.height)) points"
                + (titled ? ", windowed" : ", borderless")
        } else {
            if wowRunning, trusted, !CGPreflightScreenCaptureAccess() {
                wowWindow = "no window yet. " + Self.recordingGuidance
            } else {
                wowWindow = wowRunning ? (trusted ? "no window yet" : "allow Accessibility to see its window") : ""
            }
        }
    }

    /// The plan for the chosen displays, as the window would be asked to be
    func updatePlan() {
        guard !loading else { return }
        do {
            let p = try selectedPlan(titleBar: currentTitleBar())
            preview = p
            planProblem = addon?.installed == true ? addon?.problem(for: p) : nil
            var s = "WoW's window: \(Geometry.format(p.frame.width)) x \(Geometry.format(p.frame.height)) points. "
            s += "WoW draws \(p.physicalWidth) x \(p.physicalHeight) pixels at \(Geometry.format(p.scale))x"
            s += p.titleBar > 0 ? " (its title bar takes \(Geometry.format(p.titleBar)) points off the top)." : "."
            s += "\nGame: \(p.game.width) x \(p.game.height) pixels."
            if p.schema > 1 {
                for region in p.regions {
                    let primary = region.id == p.primaryWorkspace ? " (primary)" : ""
                    s += "\nWorkspace \(region.id)\(primary): \(region.rect.width) x \(region.rect.height) pixels on \(region.display.name)."
                }
            } else {
                s += " Workspace: \(p.workspaceRect.width) x \(p.workspaceRect.height) pixels."
            }
            if p.mixedScale {
                s += "\nThese displays use different scales. WoW uses \(Geometry.format(p.scale))x across the window."
            }
            planSummary = s
        } catch {
            preview = nil
            planSummary = ""
            planProblem = error.localizedDescription
        }
    }

    private func wowBundleURL() -> URL? {
        if let app = selectedWowApp()?.bundleURL { return app }
        guard let folder = wowFolder,
              let entries = try? FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return nil }
        return entries.first { url in
            guard url.pathExtension.lowercased() == "app" else { return false }
            let name = url.deletingPathExtension().lastPathComponent.lowercased()
            return name.contains("world of warcraft") || name == "wow" || name.contains("wow")
        }
    }

    func currentTitleBar() -> Double {
        if demoTitleBar { return WowWindow.standardTitleBar }
        if let w = selectedWowWindow() { return w.titleBarHeight }
        return TitleBarHeight.forBundle(wowBundleURL(), systemStandard: WowWindow.standardTitleBar, assumeCompatibilityWhenUnknown: true)
    }

    func renameSavedLayout(_ id: UUID, to name: String) throws -> LayoutPreset {
        guard !trialPending else { throw PlacementError.selectionChanged }
        guard let data = defaults.data(forKey: Self.savedLayoutsKey) else { throw LayoutPreset.Problem.missing }
        var library = try JSONDecoder().decode(LayoutPresets.self, from: data)
        let preset = try library.rename(id, to: name)
        defaults.set(try JSONEncoder().encode(library), forKey: Self.savedLayoutsKey)
        if layoutSettings.regionProfileID == id { layoutSettings.regionProfileName = preset.name }
        return preset
    }

    // MARK: - actions

    func chooseWowFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose the WoW client folder that contains Interface/AddOns/Offhand."
        panel.directoryURL = wowFolder ?? URL(fileURLWithPath: "/Applications", isDirectory: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        setClientFolder(url)
        selectedClientID = ""
        refreshStatus()
        if addon?.installed == true {
            note("WoW folder: \(url.path). Offhand \(addon?.version ?? "") found.")
        } else {
            note("Offhand isn't installed in \(url.path)/Interface/AddOns.")
        }
    }

    private func setClientFolder(_ url: URL) {
        wowFolder = url.resolvingSymlinksInPath().standardizedFileURL
        defaults.set(wowFolder?.path, forKey: Keys.wowFolder)
    }

    func chooseClient(_ id: String) {
        guard !trialPending else { return }
        guard let choice = liveClients().first(where: { $0.choice.id == id })?.choice,
              let folder = choice.folder else { return }
        selectedClientID = id
        setClientFolder(folder)
        refreshStatus()
        updatePlan()
    }

    func askAccessibility() {
        _ = Accessibility.isTrusted(prompt: true)
        Accessibility.openSettings()
    }

    func openSpacesSettings() {
        let candidates = ["x-apple.systempreferences:com.apple.Desktop-Settings.extension",
                          "x-apple.systempreferences:com.apple.preference.expose"]
        for c in candidates {
            if let url = URL(string: c), NSWorkspace.shared.open(url) { return }
        }
    }

    func span(move: Bool = true) {
        placeWindow(move ? .span : .writePlanned)
    }

    @Published var reviewingSpan = false
    private(set) var spanReviewSummary = ""

    func reviewSpan() {
        guard !trialPending else { return }
        trusted = Accessibility.isTrusted()
        guard trusted else {
            note("Allow Offhand Companion in System Settings > Privacy & Security > Accessibility, then try Test WoW Span again.")
            askAccessibility()
            return
        }
        updatePlan()
        guard let plan = preview, planProblem == nil else {
            note(planProblem ?? "Choose a display layout before testing the span.")
            return
        }
        var lines = [planSummary, plan.pixelSummary]
        let source = virtualSource.activeNativeDisplayID
        if plan.selectedDisplays.count == 1, plan.mainhand.id == source {
            lines.insert(previews(plan)
                ? "WoW will move to the virtual display. Check both live, view-only previews. Keep Span opens projection. Undo Span or waiting 20 seconds returns WoW. Type /reload only after Keep."
                : "WoW will move to the virtual display. Choose Keep Span within 20 seconds to continue.", at: 0)
            if let hint = plan.nativeMenuHint(workArea: Screens.visibleFrame(of: plan.mainhand.id), sourceID: source) {
                lines.insert(hint, at: 0)
            }
        }
        if let window = selectedWowWindow(), let frame = window.frame,
           let comparison = plan.windowComparison(frame: ScreenRect.fromTopLeft(frame, primaryHeight: Screens.primaryHeight),
                                                  displays: displays) {
            lines.append(comparison)
        }
        spanReviewSummary = lines.joined(separator: "\n")
        reviewingSpan = true
    }

    func testSpan() {
        placeWindow(.test)
    }

    func writeLayoutFromWindow() {
        placeWindow(.writeFromWindow)
    }

    private func selectionKey(_ plan: SpanPlan) -> String {
        // A fixed timestamp isolates the chosen layout, including any custom dimensions.
        let screens = displays.sorted { $0.id < $1.id }.map { "\($0.id):\($0.frame):\($0.scale)" }
        return ([plan.frame.description, TopologyWriter.lua(plan, generatedAt: "")] + screens).joined(separator: "\n")
    }

    private func confirmationKey(_ install: AddonInstall) -> String {
        "confirmedWindowLayout:" + install.topologyFile.standardizedFileURL.path
    }

    // Application launch identity survives a Companion restart and changes when WoW relaunches.
    private func holdID(_ app: NSRunningApplication) -> String {
        "\(app.processIdentifier)/\(app.launchDate?.timeIntervalSince1970 ?? 0)"
    }

    private func hasAutoHold(_ app: NSRunningApplication) -> Bool {
        (defaults.stringArray(forKey: "pausedWoWSessions") ?? []).contains(holdID(app))
    }

    private func bridgeAccess(_ install: AddonInstall, app: NSRunningApplication?) -> ManagedTopology.Access {
        let folder = install.wowFolder.resolvingSymlinksInPath().standardizedFileURL.path
        let sameInstall = liveClients().filter { client in
            guard let runningFolder = client.choice.folder else { return true }
            return runningFolder.resolvingSymlinksInPath().standardizedFileURL.path == folder
        }
        return ManagedTopology.Access(session: app.map(holdID), launchedAt: app?.launchDate,
                                      sessions: Set(sameInstall.map { $0.choice.id }))
    }

    @MainActor private func coverageWindow(_ sample: PassiveWindowSample?, projected: WorkspaceProjector.Coverage?)
        -> (app: NSRunningApplication, frame: ScreenRect, title: Double)? {
        if projector.running {
            guard let measured = projected, let app = selectedWowApp(), app.processIdentifier == measured.pid
            else { return nil }
            return (app, measured.frame, measured.title)
        }
        guard let sample, sample.standard, let titled = sample.titled, let app = selectedWowApp() else { return nil }
        let title = titled ? TitleBarHeight.forBundle(app.bundleURL, systemStandard: WowWindow.standardTitleBar,
                                                     assumeCompatibilityWhenUnknown: true) : 0
        return (app, sample.frame, title)
    }

    @MainActor private func observeWindowCoverage(sample: PassiveWindowSample? = nil,
                                                  projected: WorkspaceProjector.Coverage? = nil) {
        let console = CGSessionCopyCurrentDictionary() as? [String: Any]
        guard !demoTitleBar, !monitoringPaused, trusted, placementID == nil, trial == nil, !hasInterruptedTrial,
              console?[kCGSessionOnConsoleKey] as? Bool == true, console?[kCGSessionLoginDoneKey] as? Bool == true,
              ProcessInfo.processInfo.environment["SSH_CONNECTION"] == nil,
              let install = install, addon?.installed == true, let window = coverageWindow(sample, projected: projected),
              let folder = window.app.bundleURL.flatMap(AddonInstall.clientFolder(forBundle:)),
              folder.resolvingSymlinksInPath().standardizedFileURL.path ==
                  install.wowFolder.resolvingSymlinksInPath().standardizedFileURL.path,
              bridgeAccess(install, app: window.app).sessions == Set([holdID(window.app)]),
              let fields = WindowCoverage.fields(outer: ScreenRect.fromTopLeft(window.frame, primaryHeight: Screens.primaryHeight),
                                                 titleBar: window.title, displays: displays) else {
            try? windowCoverage.withdraw()
            return
        }
        try? windowCoverage.update(url: install.coreFolder.appendingPathComponent(WindowCoverage.filename), fields: fields)
    }

    private func setAutoHold(_ held: Bool, for app: NSRunningApplication) {
        let live = NSWorkspace.shared.runningApplications.filter(WowWindow.isWoW).map(holdID)
        var sessions = Set(defaults.stringArray(forKey: "pausedWoWSessions") ?? []).intersection(live)
        if held { sessions.insert(holdID(app)) } else { sessions.remove(holdID(app)) }
        defaults.set(Array(sessions), forKey: "pausedWoWSessions")
    }

    private enum PlacementAction { case span, test, writePlanned, writeFromWindow }

    private func selectedWorkAreas(for desired: SpanPlan) -> [UInt32: ScreenRect] {
        var workAreas: [UInt32: ScreenRect] = [:]
        for display in desired.selectedDisplays { workAreas[display.id] = Screens.visibleFrame(of: display.id) }
        return workAreas
    }

    private func readLayout(_ desired: SpanPlan, fromDesktopFrame frame: ScreenRect) throws -> SpanPlan {
        try desired.readingWindow(frame, on: displays, workAreas: selectedWorkAreas(for: desired),
                                  nativeSourceID: virtualSource.activeNativeDisplayID)
    }

    private func placeWindow(_ action: PlacementAction, automatic: Bool = false) {
        guard !virtualSource.busy else {
            if !automatic { note("Wait for the virtual display operation to finish.") }
            return
        }
        guard !automatic || !monitoringPaused else { return }
        guard placementID == nil else {
            if !automatic { note("Checking WoW’s window after the move. Wait a moment before trying again.") }
            return
        }
        guard trial == nil else { note("Keep or undo the current window test first."); return }
        if action != .writeFromWindow { endProjection?() }
        if !automatic {
            stopGraphicsRecovery()
            displayTimer?.invalidate()
            launchTimer?.invalidate()
        }
        refreshDisplays()
        refreshStatus()
        guard !hasInterruptedTrial else {
            note("Resolve the interrupted window test before applying another layout.")
            return
        }
        guard let install = install, let installed = addon, installed.installed else {
            note("Choose a WoW folder with a compatible Offhand addon.")
            return
        }
        do {
            let window = selectedWowWindow()
            let titleBar = window?.titleBarHeight ?? currentTitleBar()
            let desired = try selectedPlan(titleBar: titleBar)
            if let reason = installed.problem(for: desired) { note(reason); return }
            let selection = selectionKey(desired)
            let bridge = ManagedTopology(file: install.topologyFile, defaults: defaults)
            let beforeFile = try bridge.snapshot()
            let access = bridgeAccess(install, app: selectedWowApp())
            if action == .writePlanned {
                guard access.hasTarget else { note("Select the running WoW client before writing its addon layout."); return }
                try bridge.write(TopologyWriter.lua(desired, generatedAt: TopologyWriter.timestamp()),
                                 replacing: beforeFile, as: access, using: install.write)
                note("Planned layout written. Place WoW on the selected displays before reloading.")
                return
            }
            if separateSpaces && desired.selectedDisplays.count > 1 {
                note("Turn off Displays have separate Spaces and log back in before spanning.")
                return
            }
            guard trusted else {
                note("Allow Accessibility to read WoW’s window.")
                if !automatic { askAccessibility() }
                return
            }
            if action == .writeFromWindow {
                guard let window = window, window.isVisibleStandardWindow, let observed = window.frame,
                      access.session != nil, access.hasTarget else {
                    note("Select a running WoW client in Windowed mode and make its game window visible.")
                    return
                }
                let desktop = ScreenRect.fromTopLeft(observed, primaryHeight: Screens.primaryHeight)
                let layout = try readLayout(desired, fromDesktopFrame: desktop)
                if let reason = install.status().problem(for: layout) { note(reason); return }
                guard window.isSame(as: selectedWowWindow()), window.frame == observed,
                      window.hasTitleBar == (titleBar > 0), Screens.read() == displays,
                      self.install?.topologyFile.standardizedFileURL == install.topologyFile.standardizedFileURL
                else { throw PlacementError.selectionChanged }
                let currentAccess = bridgeAccess(install, app: window.app)
                guard currentAccess.hasTarget, currentAccess.session == access.session else { throw PlacementError.selectionChanged }
                let writtenText = TopologyWriter.lua(layout, generatedAt: TopologyWriter.timestamp())
                try bridge.write(writtenText,
                                 replacing: beforeFile, as: currentAccess, using: install.write)
                let writtenData = Data(writtenText.utf8)
                if let existing = confirmedSpan, Self.sameProjectionGeometry(existing.placement.layout, layout) {
                    confirmedSpan = (existing.placement, writtenData)
                    MainActor.assumeIsolated {
                        projector.updateLayout(contents: writtenData)
                    }
                } else {
                    endProjection?()
                }
                note("Layout written from WoW's window at \(layout.physicalWidth) x \(layout.physicalHeight) pixels. In WoW, type /reload.")
                return
            }
            guard let window = window, window.canMove, let before = window.frame else {
                note("Open the selected WoW client in Windowed mode and make its game window visible.")
                return
            }
            if automatic {
                guard autoSpan, !hasAutoHold(window.app) else { return }
                guard try bridge.canWriteAutomatically(beforeFile, as: access) else {
                    note("The addon layout changed or belongs to another WoW session. Review it before spanning manually.")
                    return
                }
                guard Self.matchesSelection(defaults.string(forKey: confirmationKey(install)), selection, profileID: desired.profileID) else {
                    note("The display layout needs confirmation. Use Span WoW Now or test and keep the layout.")
                    return
                }
            }
            if !automatic {
                let desktop = ScreenRect.fromTopLeft(before, primaryHeight: Screens.primaryHeight)
                if let comparison = desired.windowComparison(frame: desktop, displays: displays) {
                    note(desired.pixelSummary + " " + comparison)
                }
            }
            let primaryHeight = Screens.primaryHeight
            let target = desired.frame.topLeft(primaryHeight: primaryHeight)
            // Fail before moving WoW off the desktop if its assigned pair is unavailable.
            if previews(desired) {
                try MainActor.assumeIsolated {
                    if projector.outputSides != nil {
                        _ = try projector.chooseScreens(from: projector.nonSourceScreens(excluding: desired.mainhand.id))
                    }
                }
            }
            if action == .test {
                if previews(desired) {
                    guard !monitoringPaused else { note("Resume monitoring to preview the virtual display."); return }
                    guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
                        note(Self.recordingGuidance)
                        return
                    }
                }
                // Write intent before the first AX call. If macOS adjusts the requested
                // bounds, replace the intent with the actual readback before offering Keep.
                let path = install.wowFolder.resolvingSymlinksInPath().standardizedFileURL.path
                guard window.app.launchDate != nil, let id = window.serverID, id != 0,
                      window.app.bundleURL.flatMap(AddonInstall.clientFolder(forBundle:))?
                        .resolvingSymlinksInPath().standardizedFileURL.path == path else {
                    note("Bring the selected game window to the front so Companion can identify it for test recovery.")
                    return
                }
                try windowCoverage.withdraw()
                let journal = try TrialJournal(directory: trialDirectory)
                try journal.begin(InterruptedWindowTrial(session: holdID(window.app), installPath: path, windowID: id,
                    displays: displays, before: before, target: target))
                activeTrialJournal = journal
                setAutoHold(true, for: window.app)
                if Self.matchesSelection(defaults.string(forKey: confirmationKey(install)), selection, profileID: desired.profileID) {
                    defaults.removeObject(forKey: confirmationKey(install))
                }
            }
            let source = virtualSource.activeNativeDisplayID
            rememberOriginal(window, frame: before, nativeSource: desired.isNativeSplit(sourceID: source) ? source : nil)
            moveAndVerify(window, before: before, desired: desired, action: action, automatic: automatic,
                          install: install, bridgeBefore: beforeFile, selection: selection, primaryHeight: primaryHeight)
        } catch {
            note("Could not apply the layout. \(error.localizedDescription)")
        }
    }

    private func stopObservingPlacement() {
        guard placementID != nil else { return }
        placementID = nil
        // A timed test interrupted by sleep or quit can resume from its journal.
        activeTrialJournal = nil
    }

    private func moveAndVerify(_ window: WowWindow, before: ScreenRect, desired: SpanPlan,
                               action: PlacementAction, automatic: Bool, install: AddonInstall,
                               bridgeBefore: ManagedTopology.Snapshot, selection: String, primaryHeight: Double) {
        let target = desired.frame.topLeft(primaryHeight: primaryHeight)
        let capturedAt = TopologyWriter.timestamp()
        let workAreas = selectedWorkAreas(for: desired)
        let sourceID = virtualSource.activeNativeDisplayID
        let matched = desired.alreadyPlaced(.fromTopLeft(before, primaryHeight: primaryHeight), on: displays,
                                            workAreas: workAreas, nativeSourceID: sourceID)
        lastAspectPreparation = nil
        let preparation = automatic || matched ? nil : desired.nativeAspectPreparation(
            beforeAX: before, primaryHeight: primaryHeight, displays: displays,
            workArea: workAreas[desired.mainhand.id], sourceID: sourceID, skipped: { reason in
                self.lastAspectPreparation = "Native aspect preparation skipped (AX points): \(before). \(reason)"
            })
        let attemptID = UUID()
        placementID = attemptID
        let attemptScreens = displays
        let generation = monitoringGeneration

        func sampleLater(_ delay: TimeInterval, _ sample: @escaping () -> Void) {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                if self.placementID == attemptID { sample() }
            }
        }

        func endPlacement() {
            placementID = nil
            if action == .test && trial == nil { activeTrialJournal = nil }
        }

        func selectionIsCurrent() -> Bool {
            let currentPlan = try? selectedPlan(titleBar: window.titleBarHeight)
            return window.isSame(as: selectedWowWindow()) && Screens.read() == attemptScreens
                && self.install?.topologyFile.standardizedFileURL == install.topologyFile.standardizedFileURL
                && selectedWorkAreas(for: desired) == workAreas
                && virtualSource.activeNativeDisplayID == sourceID
                && currentPlan.map(selectionKey) == selection
                && !(desired.selectedDisplays.count > 1 && Screens.separateSpaces)
        }

        func finish(_ readings: PlacementReadback, _ write: FrameWriteResult, _ failure: String?) {
            let stillSelected = selectionIsCurrent()
            func reject(_ reason: String) {
                let report = WindowPlacementReport(capturedAt: capturedAt,
                    action: automatic ? "Automatic span" : (action == .test ? "Test WoW Span" : "Span WoW Now"),
                    pid: window.app.processIdentifier, clientFolder: install.wowFolder.lastPathComponent,
                    plan: desired, primaryHeight: primaryHeight, workAreas: workAreas,
                    before: before, write: write, readings: readings)
                var rollback = WindowTrial.UndoResult.changed
                if stillSelected {
                    if case .sent = write {
                        rollback = readings.rollback(before: before) { trial in
                            undo(trial, window: window, previousScreens: attemptScreens, announceResult: false)
                        }
                    } else {
                        rollback = readings.restorationResult(before: before)
                    }
                }
                func reportRollback(_ result: WindowTrial.UndoResult, observed: ScreenRect?) {
                    lastFailedPlacement = report.failureLines(reason: reason, rollback: result,
                        afterRollback: observed)
                    // This rejection is complete. An explicit Restore remains available.
                    // Recovery on relaunch is reserved for an interrupted operation.
                    if action == .test { clearActiveTrialRecord() }
                    endPlacement()
                    let recovery = result == .restored ? " WoW is back in its previous position."
                        : " Use Restore Window to return WoW to its previous position."
                    note("Could not apply the layout. " + reason + recovery + " See Copy Display Diagnostics in Advanced.")
                }
                guard rollback != .changed && stillSelected else {
                    reportRollback(rollback, observed: window.frame)
                    return
                }
                // Restoration can settle late too. Verify without sending a second move.
                PlacementReadback.observe(immediate: window.frame, read: { window.frame }, after: sampleLater) { restored in
                    let sameWindow = window.isSame(as: self.selectedWowWindow()) && Screens.read() == attemptScreens
                    reportRollback(sameWindow ? restored.restorationResult(before: before) : .changed,
                                   observed: restored.final)
                }
            }
            if let failure { reject(failure); return }
            guard stillSelected else { reject(PlacementError.selectionChanged.localizedDescription); return }
            guard !automatic || (autoSpan && !monitoringPaused && monitoringGeneration == generation && !hasAutoHold(window.app))
            else { reject("Automatic spanning stopped during the move."); return }
            guard write.succeeded else { reject("Accessibility declined part of the window move."); return }
            guard let actual = readings.settled else {
                reject("WoW’s window bounds did not settle. Check its position or use Restore Window.")
                return
            }
            guard matched || !actual.matches(before) else {
                reject("WoW's window remained at its starting bounds.")
                return
            }
            let frames = WindowTrial(before: before, applied: actual, started: Date())
            do {
                let desktop = ScreenRect.fromTopLeft(actual, primaryHeight: primaryHeight)
                let layout = try desired.readingWindow(desktop, on: attemptScreens, workAreas: workAreas,
                                                       nativeSourceID: virtualSource.activeNativeDisplayID)
                if automatic {
                    let saved = defaults.array(forKey: confirmationKey(install) + ":bounds") as? [Double]
                    guard let s = saved, s.count == 4,
                          actual.matches(ScreenRect(x: s[0], y: s[1], width: s[2], height: s[3])) else {
                        reject("The window no longer matches the confirmed layout. Review it using Span WoW Now.")
                        return
                    }
                }
                let placement = PendingTrial(window: window, frames: frames, screens: attemptScreens, install: install,
                                             bridgeBefore: bridgeBefore, selection: selection, layout: layout)
                if action == .test {
                    guard windowIsCurrent(placement) else { throw PlacementError.selectionChanged }
                    try activeTrialJournal?.recordApplied(actual)
                    trial = placement
                    trialPending = true
                    let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.checkTrial() }
                    trialTimer = timer
                    RunLoop.main.add(timer, forMode: .common)
                    if #available(macOS 14, *), previews(layout) {
                        MainActor.assumeIsolated { startPreview(placement) }
                    } else {
                        note(nativeTrialPending
                            ? "WoW is on the virtual display. Choose Keep Span within 20 seconds to continue."
                            : "Check WoW on the selected layout. Keep within 20 seconds or the window will return.")
                    }
                } else {
                    try publish(placement, manual: !automatic)
                }
                endPlacement()
            } catch PlanError.windowCoverage {
                let hint = desired.nativeMenuHint(workArea: workAreas[desired.mainhand.id], sourceID: sourceID)
                let measured = ScreenRect.fromTopLeft(actual, primaryHeight: primaryHeight)
                reject(hint ?? desired.nativeSizeHint(measured, sourceID: sourceID) ?? PlanError.windowCoverage.localizedDescription)
            } catch {
                reject(error.localizedDescription)
            }
        }
        NativeAspectMove.run(before: before, prepared: preparation, target: target, matched: matched,
                             journal: action == .test ? activeTrialJournal : nil,
                             read: { window.frame }, write: window.setFrameReporting,
                             current: { selectionIsCurrent() && window.canMove && !self.virtualSource.busy },
                             after: sampleLater, diagnostic: { self.lastAspectPreparation = $0 }, finish: finish)
    }

    private func rememberOriginal(_ window: WowWindow, frame: ScreenRect, nativeSource: UInt32?) {
        let pid = window.app.processIdentifier
        if let saved = originalWindows[pid], window.isSame(as: saved.window) { return }
        let cocoa = ScreenRect.fromTopLeft(frame, primaryHeight: Screens.primaryHeight)
        if let screen = displays.first(where: { $0.frame.intersection(cocoa)?.matches(cocoa) == true }) {
            originalWindows[pid] = (window, cocoa, screen)
        } else if let nativeSource, let screen = cocoa.nativeStartDisplay(in: displays), screen.id != nativeSource {
            originalWindows[pid] = (window, cocoa, screen)
        }
    }

    private func publish(_ pending: PendingTrial, manual: Bool) throws {
        let install = pending.install
        guard windowIsCurrent(pending) else { throw PlacementError.selectionChanged }
        let bridge = ManagedTopology(file: install.topologyFile, defaults: defaults)
        let text = TopologyWriter.lua(pending.layout, generatedAt: TopologyWriter.timestamp())
        let prepare: ((Data, Data?) throws -> Void)? = activeTrialJournal.map { journal in
            { next, previous in
                try journal.markKeeping(Data(text.utf8), replacing: pending.bridgeBefore.contents,
                                        ownership: next, replacingOwnership: previous, selection: pending.selection,
                                        bridgeFile: install.topologyFile)
            }
        }
        try bridge.write(text,
                         replacing: pending.bridgeBefore, as: bridgeAccess(install, app: pending.window.app),
                         automatic: !manual, beforePublication: prepare, using: install.write)
        confirmedSpan = (pending, Data(text.utf8))
        if lastVerifiedRestore?.isSame(as: pending.window) == true { lastVerifiedRestore = nil }
        repairError = nil
        if manual {
            defaults.set(pending.selection, forKey: confirmationKey(install))
            let r = pending.frames.applied
            defaults.set([r.x, r.y, r.width, r.height], forKey: confirmationKey(install) + ":bounds")
            setAutoHold(false, for: pending.window.app)
        }
        monitorConfirmedGraphicsSpan()
        let next = previewPending ? " Opening projection." : pending.layout.selectedDisplays.count == 1 && pending.layout.mainhand.id == virtualSource.activeNativeDisplayID
            ? " WoW is on the virtual display. Use Advanced > Open Projection to see it." : ""
        note("Window verified. Layout written at \(pending.layout.physicalWidth) x \(pending.layout.physicalHeight) pixels. In WoW, type /reload." + next)
    }

    /// An addon update can replace the bridge while WoW is still using the confirmed span.
    private func repairConfirmedSpanIfNeeded() {
        guard !monitoringPaused, placementID == nil, trial == nil, let span = confirmedSpan, !hasInterruptedTrial else { return }
        let uptime = ProcessInfo.processInfo.systemUptime
        guard uptime >= nextRepairCheck else { return }
        nextRepairCheck = uptime + 10
        let placement = span.placement
        guard trusted, install?.topologyFile == placement.install.topologyFile,
              !hasAutoHold(placement.window.app) else { return }
        let bridge = ManagedTopology(file: placement.install.topologyFile, defaults: defaults)
        do {
            let repaired = try bridge.repairConfirmed(span.contents, access: {
                self.bridgeAccess(placement.install, app: placement.window.app)
            }, matchesWindow: {
                placement.window.frame == placement.frames.applied && self.windowIsCurrent(placement)
            })
            if repaired { note("The addon update replaced the layout. Restored the confirmed layout. In WoW, type /reload.") }
            repairError = nil
        } catch {
            if repairError != error.localizedDescription {
                repairError = error.localizedDescription
                note("Could not check the confirmed layout. " + error.localizedDescription)
            }
        }
    }

    private enum PlacementError: Error, LocalizedError {
        case selectionChanged
        var errorDescription: String? { "The selected window, folder, or display layout changed. Try again." }
    }

    @MainActor func checkSourceChange() throws {
        guard !projector.running else { throw SourceDisplayError("Stop projection before changing the source display.") }
        guard placementID == nil, !trialPending, !hasInterruptedTrial else {
            throw SourceDisplayError("Finish the current window placement or resolve its trial before changing the source.")
        }
    }

    @available(macOS 14.0, *)
    @MainActor func openProjection() {
        projector.withdrawCoverage = { [weak self] in try? self?.windowCoverage.withdraw() }
        if projector.onLog == nil {
            projector.onLog = { [weak self] line in self?.note("Projection: " + line) }
        }
        guard !virtualSource.busy else { projector.stop("Wait for the virtual display operation to finish."); return }
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
            projector.stop(Self.recordingGuidance)
            return
        }
        endProjection = { [weak projector] in
            if let projector, projector.running { projector.stop("Projection stopped because the session or display layout changed.") }
        }
        guard !monitoringPaused, placementID == nil, trial == nil, !hasInterruptedTrial,
              let span = confirmedSpan, windowIsCurrent(span.placement) else {
            projector.stop("Resume monitoring and keep a windowed WoW layout on one extended source display first.")
            return
        }
        let p = span.placement
        let plan = p.layout
        guard plan.selectedDisplays.count == 1, plan.regions.count <= 1 else {
            projector.stop("Choose one source display for both Mainhand and one Workspace, then keep that layout.")
            return
        }
        guard let windowID = p.window.serverID else {
            projector.stop("Cannot identify the confirmed WoW window. Show one visible, windowed WoW client.")
            return
        }
        func rect(_ r: PixelRect) -> CGRect { CGRect(x: r.x, y: r.y, width: r.width, height: r.height) }
        do {
            let game = try ProjectedGame(contents: span.contents, layoutURL: p.install.topologyFile,
                pid: p.window.app.processIdentifier, windowID: windowID, displayID: plan.mainhand.id,
                width: plan.physicalWidth, height: plan.physicalHeight,
                game: rect(plan.game), work: rect(plan.workspaceRect), isGame: { MacWoWProcesses.isGameExecutable($0) })
            let client = selectedClientID, folder = wowFolder, settings = layoutSettings
            let main = mainhandID, workspace = workspaceID
            let expectedLayout = plan
            passivePoll.invalidate()
            statusPollPeak = 0
            projector.start(game: game, source: plan.mainhand.id) { [weak self] in
                guard let self else { return false }
                guard !self.monitoringPaused, self.placementID == nil, self.trial == nil,
                      self.selectedClientID == client, self.wowFolder == folder, self.layoutSettings == settings,
                      self.mainhandID == main, self.workspaceID == workspace,
                      let currentPlan = self.confirmedSpan?.placement.layout else { return false }
                return Self.sameProjectionGeometry(currentPlan, expectedLayout)
            }
        } catch { projector.stop(error.localizedDescription) }
    }

    private static func sameProjectionGeometry(_ lhs: SpanPlan, _ rhs: SpanPlan) -> Bool {
        lhs.physicalWidth == rhs.physicalWidth &&
        lhs.physicalHeight == rhs.physicalHeight &&
        lhs.game == rhs.game &&
        lhs.workspaceRect == rhs.workspaceRect &&
        lhs.mainhand.id == rhs.mainhand.id
    }

    private func windowIsCurrent(_ pending: PendingTrial) -> Bool {
        pending.window.frame?.matches(pending.frames.applied) == true && configurationIsCurrent(pending)
    }

    private func configurationIsCurrent(_ pending: PendingTrial) -> Bool {
        guard install?.topologyFile.standardizedFileURL == pending.install.topologyFile.standardizedFileURL,
              pending.install.status().supports(pending.layout),
              pending.window.isSame(as: selectedWowWindow()),
              Screens.read() == displays,
              let plan = try? selectedPlan(titleBar: pending.window.titleBarHeight)
        else { return false }
        return Self.matchesSelection(pending.selection, selectionKey(plan), profileID: plan.profileID)
    }

    private func stopGraphicsRecovery() {
        graphicsRecovery = nil
        if graphicsRecoveryAvailable { graphicsRecoveryAvailable = false }
    }

    private func monitorConfirmedGraphicsSpan() {
        stopGraphicsRecovery()
        guard !monitoringPaused, graphicsRecoveryEnabled, let p = confirmedSpan?.placement,
              GraphicsResetRecovery.supports(clientFolder: p.install.wowFolder.lastPathComponent),
              let original = originalWindows[p.window.app.processIdentifier],
              p.window.isSame(as: original.window), p.screens.contains(original.display) else { return }
        let prior = original.frame.topLeft(primaryHeight: Screens.primaryHeight)
        graphicsRecovery = GraphicsResetRecovery(original: prior, target: p.frames.applied)
    }

    private func graphicsWindowFrame() -> ScreenRect? {
        guard let span = confirmedSpan, graphicsRecoveryEnabled, placementID == nil, trial == nil, !hasInterruptedTrial else { return nil }
        let p = span.placement
        // The on-console flag excludes switched-away and virtual login sessions. Screen Sharing can
        // control a console session, which still requires the same explicit click as local recovery.
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        guard session?[kCGSessionOnConsoleKey] as? Bool == true, session?[kCGSessionLoginDoneKey] as? Bool == true,
              ProcessInfo.processInfo.environment["SSH_CONNECTION"] == nil,
              trusted, !hasAutoHold(p.window.app), p.window.canMove,
              p.window.observedTitleBar == (p.layout.titleBar > 0), displays == p.screens,
              !(Screens.separateSpaces && p.layout.selectedDisplays.count > 1), configurationIsCurrent(p) else { return nil }
        let access = bridgeAccess(p.install, app: p.window.app)
        let bridge = ManagedTopology(file: p.install.topologyFile, defaults: defaults)
        guard (try? bridge.ownsCurrent(span.contents, as: access)) == true else { return nil }
        return p.window.frame
    }

    private func checkGraphicsReset() {
        guard let recovery = graphicsRecovery else { return }
        recovery.observe(graphicsWindowFrame(), now: ProcessInfo.processInfo.systemUptime)
        switch recovery.state {
        case .offered:
            if !graphicsRecoveryAvailable {
                graphicsRecoveryAvailable = true
                note("WoW returned to its pre-span size. Reapply the confirmed span from the dashboard or menu bar if needed.")
            }
        case .stopped:
            if let reason = recovery.stopReason { note("Graphics recovery paused. " + reason) }
            stopGraphicsRecovery()
        default:
            if graphicsRecoveryAvailable { graphicsRecoveryAvailable = false }
        }
    }

    func recoverGraphicsReset() {
        guard let recovery = graphicsRecovery, let p = confirmedSpan?.placement, graphicsRecoveryAvailable else { return }
        let applied = recovery.reapply(now: ProcessInfo.processInfo.systemUptime, read: graphicsWindowFrame,
                                       set: { _ = p.window.setFrame($0) })
        graphicsRecoveryAvailable = false
        if applied { note("Reapplied the confirmed WoW window and verified its bounds.") }
        else {
            if let reason = recovery.stopReason { note("Graphics recovery paused. " + reason) }
            stopGraphicsRecovery()
        }
    }

    @available(macOS 14, *)
    @MainActor private func startPreview(_ pending: PendingTrial) {
        guard !monitoringPaused, let id = pending.window.serverID else { undoTrial(); return }
        let preview = SpanPreview(frames: pending.frames)
        spanPreview = preview
        startingPreview = true
        note("Opening view-only projection preview. The 20-second timer starts when both views appear.")
        preview.start(plan: pending.layout, pid: pending.window.app.processIdentifier,
                      windowID: id, projector: projector, onReady: { [weak self] frames in
            guard let self else { return }
            guard self.windowIsCurrent(pending) else { self.undoTrial(); return }
            self.trial?.frames = frames
            self.startingPreview = false
            self.note("Projection preview ready. Keep Span opens projection. Undo Span returns WoW.")
        }, onDecision: { [weak self] decision in
            guard let self else { return }
            switch decision {
            case .keep: self.keepTrial()
            case .undo, .expired: self.undoTrial()
            case .failed(let reason):
                self.undoTrial()
                self.note("Projection preview failed. " + reason)
            }
        })
    }

    private func checkTrial() {
        guard let pending = trial else { return }
        if trialSecondsLeft == 0 || !windowIsCurrent(pending) ||
            (previewPending && (monitoringPaused || !previews(pending.layout))) { undoTrial() }
    }

    func keepTrial() {
        guard let pending = trial, !startingPreview else { return }
        let project = previewPending
        if project && (monitoringPaused || !previews(pending.layout)) { undoTrial(); return }
        guard pending.frames.canKeep(current: pending.window.frame, now: Date()) else { undoTrial(); return }
        do {
            try publish(pending, manual: true)
            clearActiveTrialRecord()
            endTrial()
            if #available(macOS 14, *), project {
                MainActor.assumeIsolated { openProjection() }
            }
        } catch {
            note(error.localizedDescription)
            undoTrial()
        }
    }

    func undoTrial() {
        guard let pending = trial else { return }
        let result = undo(pending.frames, window: pending.window, previousScreens: pending.screens)
        if result != .unverified { clearActiveTrialRecord() }
        endTrial()
    }

    private func endTrial() {
        MainActor.assumeIsolated { spanPreview?.stop() }
        spanPreview = nil
        startingPreview = false
        trialTimer?.invalidate()
        trialTimer = nil
        trial = nil
        trialPending = false
        activeTrialJournal = nil
    }

    private func clearActiveTrialRecord() {
        guard defaults.synchronize() else {
            note("Could not save the final test preferences. Companion will check the recovery record again.")
            return
        }
        do { try activeTrialJournal?.clear() }
        catch { note("Could not clear the test recovery record. " + error.localizedDescription) }
    }

    private var hasInterruptedTrial: Bool {
        FileManager.default.fileExists(atPath: trialDirectory.appendingPathComponent(TrialJournal.filename).path)
    }

    private func trialNotice(_ message: String) {
        guard lastTrialNotice != message else { return }
        lastTrialNotice = message
        note(message)
    }

    private func recoverInterruptedTrial() {
        guard activeTrialJournal == nil else { return }
        guard hasInterruptedTrial else { lastTrialNotice = nil; return }
        do {
            let journal = try TrialJournal(directory: trialDirectory)
            let record: InterruptedWindowTrial
            do {
                guard let saved = try journal.pending() else { return }
                record = saved
            } catch TrialJournal.Problem.invalid {
                try journal.archiveUnreadable()
                trialNotice("The interrupted test record was unreadable. Review WoW and use Restore Window if needed.")
                return
            }
            let pid = record.session.split(separator: "/").first.flatMap { pid_t($0) }
            guard let pid = pid, let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated,
                  WowWindow.isWoW(app), holdID(app) == record.session else {
                var finishedKeep = false
                if record.keepRequested {
                    let root = URL(fileURLWithPath: record.installPath, isDirectory: true)
                    let file = AddonInstall(wowFolder: root).topologyFile
                    finishedKeep = try ManagedTopology(file: file, defaults: defaults).finishInterruptedKeepAfterExit(record)
                    if finishedKeep && !defaults.synchronize() {
                        trialNotice("WoW has closed. Companion will retry saving the kept layout’s backup.")
                        return
                    }
                }
                try journal.clear()
                trialNotice(finishedKeep ? "WoW has closed. Recovered the kept layout’s backup for Restore Window."
                    : "The WoW session from the interrupted test has ended.")
                return
            }
            guard let folder = app.bundleURL.flatMap(AddonInstall.clientFolder(forBundle:))?
                .resolvingSymlinksInPath().standardizedFileURL, folder.path == record.installPath else {
                try journal.clear()
                trialNotice("The game installation changed after the test. Its window was preserved.")
                return
            }
            if record.keepRequested {
                let installation = AddonInstall(wowFolder: folder)
                let bridge = ManagedTopology(file: installation.topologyFile, defaults: defaults)
                switch record.keepState(contents: try bridge.current()) {
                case .published:
                    let access = bridgeAccess(installation, app: app)
                    let ownsKeep = try bridge.finishInterruptedKeep(record, as: access)
                    if ownsKeep, let key = record.confirmedSelection, let window = WowWindow.find(app: app),
                       trusted, window.serverID == record.windowID, window.frame?.matches(record.target) == true,
                       Screens.read() == record.displays, access.sessions == [record.session],
                       self.install?.topologyFile == installation.topologyFile,
                       let current = try? selectedPlan(titleBar: window.titleBarHeight),
                       Self.matchesSelection(key, selectionKey(current), profileID: current.profileID) {
                        defaults.set(key, forKey: confirmationKey(installation))
                        let r = record.target
                        defaults.set([r.x, r.y, r.width, r.height], forKey: confirmationKey(installation) + ":bounds")
                        setAutoHold(false, for: app)
                    } else if !hasAutoHold(app) {
                        setAutoHold(true, for: app)
                    }
                    guard defaults.synchronize() else {
                        trialNotice("The kept layout is on disk. Companion will retry saving its recovery preferences.")
                        return
                    }
                    try journal.clear()
                    trialNotice(ownsKeep ? "Recovered the layout you kept before Companion closed."
                        : "The kept layout is on disk. Its existing ownership was preserved.")
                    return
                case .changed:
                    try journal.clear()
                    trialNotice("The addon layout changed after Keep. Its contents and the current window were preserved.")
                    return
                case .original:
                    guard try bridge.stillPrecedesInterruptedKeep(record) else {
                        try journal.clear()
                        trialNotice("Another session took over the addon layout after Keep. Its window was preserved.")
                        return
                    }
                case .notRequested: break
                }
            }
            if !hasAutoHold(app) { setAutoHold(true, for: app) }
            let console = CGSessionCopyCurrentDictionary() as? [String: Any]
            guard trusted, console?[kCGSessionOnConsoleKey] as? Bool == true,
                  console?[kCGSessionLoginDoneKey] as? Bool == true else {
                trialNotice("An interrupted test is waiting. Allow Accessibility and bring the WoW window to the front.")
                return
            }
            let window: WowWindow
            switch WowWindow.recoverableWindow(app: app, id: record.windowID) {
            case .found(let recorded): window = recorded
            case .waiting:
                trialNotice("The tested WoW window is unavailable. Show it to finish recovering the test.")
                return
            case .gone:
                try journal.clear()
                trialNotice("The tested WoW window has closed. The other windows were preserved.")
                return
            }
            let screens = Screens.read()
            var attemptedMove = false
            let result = record.resolve(session: holdID(app), installPath: folder.path, windowID: record.windowID,
                                        displays: screens, read: { window.frame }) { original in
                guard case .found(let current) = WowWindow.recoverableWindow(app: app, id: record.windowID),
                      window.isSame(as: current),
                      Screens.read() == screens, record.matchesRecoveryFrame(window.frame) else { return false }
                attemptedMove = true
                return window.setFrame(original)
            }
            switch result {
            case .restored:
                try journal.clear()
                trialNotice("Recovered the interrupted window test. WoW’s previous bounds were verified.")
            case .changed:
                try journal.clear()
                trialNotice("The window or displays changed after the interrupted test. The current position was preserved.")
            case .unverified:
                if attemptedMove {
                    try journal.clear()
                    trialNotice("The interrupted test could not verify the restored bounds. Use Restore Window.")
                } else {
                    trialNotice("The interrupted test is waiting for a stable game window.")
                }
            }
        } catch {
            trialNotice("Could not recover the interrupted test. " + error.localizedDescription)
        }
    }

    @discardableResult
    private func undo(_ frames: WindowTrial, window: WowWindow, previousScreens: [Display]? = nil,
                      announceResult: Bool = true) -> WindowTrial.UndoResult {
        let connected = Screens.read()
        let original = ScreenRect.fromTopLeft(frames.before, primaryHeight: Screens.primaryHeight)
        if let previous = previousScreens, previous != connected {
            let oldPrimary = previous.first(where: { $0.isPrimary })
            let newPrimary = connected.first(where: { $0.isPrimary })
            guard oldPrimary?.id == newPrimary?.id, oldPrimary?.frame == newPrimary?.frame,
                  let source = previous.first(where: { $0.frame.intersection(original)?.matches(original) == true }),
                  connected.contains(source) else {
                note("The original display changed during the test. Use Restore Window on a connected display.")
                return .changed
            }
        }
        guard window.isSame(as: WowWindow.find(app: window.app)), window.canMove,
              connected.contains(where: { $0.frame.intersection(original) != nil }) else {
            note("The original window or display is unavailable. Review WoW's position.")
            return .unverified
        }
        let result = frames.undo(read: { window.frame }, set: window.setFrame)
        guard announceResult else { return result }
        switch result {
        case .restored: note("WoW's previous window bounds were verified.")
        case .changed: note("WoW's window moved again. Its current position was preserved.")
        case .unverified: note("WoW's original bounds could not be verified. Use Restore Window.")
        }
        return result
    }

    private struct RestoreTarget {
        let frame: ScreenRect
        let displayFrame: ScreenRect
        let exact: Bool
    }

    private func restoreTarget(for window: WowWindow, surviving: [Display]? = nil) -> RestoreTarget? {
        if let saved = originalWindows[window.app.processIdentifier], window.isSame(as: saved.window),
           let current = (surviving ?? displays).first(where: {
               if let uuid = saved.display.persistentID { return $0.persistentID == uuid }
               return surviving == nil && $0.id == saved.display.id && $0.name == saved.display.name
           }) {
            let translated = ScreenRect(x: saved.frame.x + current.frame.x - saved.display.frame.x,
                                        y: saved.frame.y + current.frame.y - saved.display.frame.y,
                                        width: saved.frame.width, height: saved.frame.height)
            // Recheck the entire live desktop. A newly connected display may
            // now occupy the strip that was empty at the time of the span.
            if current.frame.intersection(translated)?.matches(translated) == true ||
                (saved.frame.width == saved.display.frame.width && translated.nativeStartDisplay(in: displays) == current) {
                return RestoreTarget(frame: translated, displayFrame: current.frame, exact: true)
            }
        }
        let gameDisplay: UInt32?
        if let surviving = surviving { gameDisplay = surviving.first?.id }
        else if layoutSettings.mode == .regions, let uuid = layoutSettings.regions?.game.displayID {
            gameDisplay = displays.first(where: { $0.persistentID == uuid })?.id
        } else { gameDisplay = mainhandID }
        guard let targetDisplay = gameDisplay.flatMap(self.display) ?? (surviving == nil ? displays.first : nil)
        else { return nil }
        let visible = Screens.visibleFrame(of: targetDisplay.id) ?? targetDisplay.frame
        let box = ScreenRect(x: visible.x + visible.width * 0.1, y: visible.y + visible.height * 0.1,
                             width: visible.width * 0.8, height: visible.height * 0.8)
        return RestoreTarget(frame: box, displayFrame: targetDisplay.frame, exact: false)
    }

    func restore() {
        guard !virtualSource.busy else { note("Wait for the virtual display operation to finish."); return }
        restore(afterDisconnect: nil)
    }

    private func restore(afterDisconnect span: (placement: PendingTrial, contents: Data)?) {
        endProjection?()
        if placementID != nil {
            placementID = nil
            activeTrialJournal = nil
        }
        stopGraphicsRecovery()
        displayTimer?.invalidate()
        undoTrial()
        refreshDisplays()
        refreshStatus()
        guard let install = install, addon?.installed == true else {
            note("Choose a WoW folder with Offhand installed.")
            return
        }
        let selected = selectedWowApp()
        var interrupted: TrialJournal?
        if hasInterruptedTrial {
            do {
                let journal = try TrialJournal(directory: trialDirectory)
                if let saved = try journal.pending() {
                    guard span == nil, let app = selected, saved.session == holdID(app),
                          saved.installPath == install.wowFolder.resolvingSymlinksInPath().standardizedFileURL.path else {
                        note("Resolve the interrupted test on its original game session first.")
                        return
                    }
                    interrupted = journal
                }
            } catch {
                note("Could not take over the interrupted test. " + error.localizedDescription)
                return
            }
        }
        if let span = span, selected != span.placement.window.app {
            note("The selected WoW client changed. Review its placement before restoring.")
            return
        }
        if !bridgeAccess(install, app: selected).hasTarget {
            note("Select the running WoW client and its addon folder before restoring.")
            return
        }
        func restoreTopology() {
            do {
                let bridge = ManagedTopology(file: install.topologyFile, defaults: defaults)
                let access = bridgeAccess(install, app: selected)
                if let span = span {
                    guard span.placement.window.isSame(as: selectedWowWindow()),
                          try bridge.ownsCurrent(span.contents, as: access) else {
                        note("The addon layout or selected client changed during recovery. Its layout was preserved.")
                        return
                    }
                }
                switch try bridge.restore(as: access) {
                case .restored: note("Restored the previous addon layout. In WoW, type /reload.")
                case .externalChange: note("The addon layout was changed elsewhere. Its current contents were preserved.")
                case .unmanaged: note("The addon layout has no saved Companion change to restore.")
                case .otherClient: note("The other WoW session's addon layout was preserved.")
                }
            } catch {
                note("Could not restore the addon layout. \(error.localizedDescription)")
            }
        }
        guard let app = selected else {
            restoreTopology()
            return
        }
        setAutoHold(true, for: app)
        if launchApp == app { launchTimer?.invalidate() }
        let bridge = ManagedTopology(file: install.topologyFile, defaults: defaults)
        var surviving: [Display]?
        if let span = span {
            let p = span.placement
            guard install.topologyFile == p.install.topologyFile, p.window.isSame(as: selectedWowWindow()),
                  disconnectDecision(for: p) == .restore,
                  (try? bridge.ownsCurrent(span.contents, as: bridgeAccess(install, app: app))) == true else {
                note("The confirmed window or addon layout changed. Review WoW and use Restore Window if needed.")
                return
            }
            surviving = p.layout.selectedDisplays.compactMap { old in displays.first { $0.persistentID == old.persistentID } }
        }
        let primaryHeight = Screens.primaryHeight
        guard trusted, let window = selectedWowWindow(), window.app == app, window.canMove,
              let before = window.frame, let targetPlan = restoreTarget(for: window, surviving: surviving) else {
            note("Allow Accessibility and make the selected WoW window visible before restoring.")
            return
        }
        let target = targetPlan.frame.topLeft(primaryHeight: primaryHeight)
        if let span = span {
            guard span.placement.window.isSame(as: window), before == span.placement.frames.applied,
                  displays == Screens.read() else {
                note("The window or displays changed during recovery. Review WoW before restoring.")
                return
            }
        }
        func completeRestore(afterSettle settled: ScreenRect?) {
            guard WindowRestore.verified(settled: settled, targetAX: target,
                                         targetDisplayCocoa: targetPlan.displayFrame,
                                         primaryHeight: primaryHeight, exact: targetPlan.exact) else {
                let mode = targetPlan.exact ? "saved bounds" : "fallback display"
                let observedText = settled.map { "\($0) pt" } ?? "unsettled or unavailable"
                lastFailedPlacement = [
                    "Last failed Restore Window (\(TopologyWriter.timestamp()), \(mode)):",
                    "Initial window \(before) pt, requested \(target) pt, target display \(targetPlan.displayFrame) pt, settled \(observedText).",
                ]
                note("macOS could not verify Restore Window. The addon layout was preserved.")
                return
            }
            lastVerifiedRestore = window
            originalWindows.removeValue(forKey: app.processIdentifier)
            do { try interrupted?.clear() }
            catch { note("Could not clear the interrupted test after Restore. " + error.localizedDescription) }
            if confirmedSpan?.placement.window.app == app { confirmedSpan = nil }
            note("Restored the single-display window. Auto-span is paused for this game until Span WoW Now or a new launch.")
            restoreTopology()
        }
        if WindowRestore.verified(settled: before, targetAX: target,
                                  targetDisplayCocoa: targetPlan.displayFrame,
                                  primaryHeight: primaryHeight, exact: targetPlan.exact) {
            completeRestore(afterSettle: before)
            return
        }
        _ = window.setFrame(target)
        let attemptID = UUID()
        placementID = attemptID
        let immediate = window.frame
        func sampleLater(_ delay: TimeInterval, _ sample: @escaping () -> Void) {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                if self.placementID == attemptID { sample() }
            }
        }
        PlacementReadback.observe(immediate: immediate, read: { window.frame }, after: sampleLater) { readings in
            guard self.placementID == attemptID else { return }
            self.placementID = nil
            completeRestore(afterSettle: readings.settled)
        }
    }

    // MARK: - automatic

    /// WoW started: wait for its window (and a moment for it to settle), then span.
    private func watchLaunch(_ app: NSRunningApplication) {
        guard !monitoringPaused, autoSpan, selectedWowApp() == app, !hasAutoHold(app) else { return }
        note("Waiting for the selected WoW window before automatic spanning.")
        displayTimer?.invalidate()
        launchTimer?.invalidate()
        launchApp = app
        launchTries = 0
        launchSeen = 0
        windowSince = nil
        launchTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard let self = self else { timer.invalidate(); return }
            self.launchTick(timer)
        }
    }

    private func launchTick(_ timer: Timer) {
        launchTries += 1
        guard !monitoringPaused, autoSpan, let app = launchApp, !app.isTerminated, selectedWowApp() == app,
              !hasAutoHold(app) else { timer.invalidate(); return }
        if let w = selectedWowWindow(), w.app == app, let f = w.frame, f.width > 200 {
            launchSeen += 1
            if windowSince == nil { windowSince = Date() }
            // at least two seconds with a window (WoW sizes itself as it starts), then the chosen delay
            let waited = Date().timeIntervalSince(windowSince ?? Date())
            if launchSeen >= 3, waited >= Double(autoSpanDelay) {
                timer.invalidate()
                placeWindow(.span, automatic: true)
            }
        } else if launchTries > 120 + autoSpanDelay {
            timer.invalidate()
            note("WoW's window didn't appear within two minutes; span it from here once it's up.")
        }
    }

    private func displaysChanged() {
        passivePoll.invalidate()
        endProjection?()
        displayTimer?.invalidate()
        refreshDisplays()
        updatePlan()
        if trial != nil { checkTrial(); return }
        guard !monitoringPaused else { return }
        let observed = displays
        let app = selectedWowApp()
        if let p = confirmedSpan?.placement, launchApp == p.window.app, disconnectDecision(for: p) != .unaffected {
            launchTimer?.invalidate()
        }
        displayTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: false) { [weak self] _ in
            guard let self = self, !self.monitoringPaused, self.trial == nil else { return }
            guard Screens.read() == observed else { self.displaysChanged(); return }
            if self.recoverDisconnectedDisplay() { return }
            guard self.autoSpan, let app = app, self.selectedWowApp() == app, !self.hasAutoHold(app),
                  !(self.launchApp == app && self.launchTimer?.isValid == true) else { return }
            self.placeWindow(.span, automatic: true)
        }
    }

    private func disconnectDecision(for p: PendingTrial) -> DisplayDisconnect.Decision {
        DisplayDisconnect.decision(selected: p.layout.selectedDisplays, previous: p.screens, current: displays,
                                   confirmedAX: p.frames.applied, observedAX: p.window.frame)
    }

    private func recoverDisconnectedDisplay() -> Bool {
        guard let span = confirmedSpan, !hasInterruptedTrial else { return false }
        let p = span.placement
        let decision = disconnectDecision(for: p)
        guard decision != .unaffected else { return false }
        confirmedSpan = nil
        if launchApp == p.window.app { launchTimer?.invalidate() }
        guard !p.window.app.isTerminated, !hasAutoHold(p.window.app) else { return true }
        setAutoHold(true, for: p.window.app)
        if decision == .restore, p.window.isSame(as: selectedWowWindow()), install?.topologyFile == p.install.topologyFile {
            note("A selected display disconnected. Restoring WoW on a remaining display.")
            restore(afterDisconnect: span)
        } else {
            note("A selected display is unavailable and the confirmed placement could not be verified. Auto-span is paused for this session. Review WoW and use Restore Window if needed.")
        }
        return true
    }

    // MARK: - Forever layout recovery

    /// A queued write cannot outlive Pause or a disabled installation. Only the
    /// final bridge replacement holds this lock; source checks run on the worker.
    private final class SnapshotWritePermission {
        private let lock = NSLock()
        private var cancelled = false

        func cancel() {
            lock.lock()
            cancelled = true
            lock.unlock()
        }

        func publish(_ write: () throws -> Void) throws {
            lock.lock()
            defer { lock.unlock() }
            guard !cancelled else { throw CancellationError() }
            try write()
        }
    }

    var selectedForeverFolder: String? {
        guard let folder = wowFolder, folder.lastPathComponent.lowercased() == "_forever_" else { return nil }
        return folder.resolvingSymlinksInPath().standardizedFileURL.path
    }

    var foreverRecoveryEnabled: Bool { selectedForeverFolder.map(foreverFolders.contains) ?? false }
    var foreverSnapshotBusy: Bool { selectedForeverFolder.map(snapshotJobs.contains) ?? false }

    func setForeverRecovery(_ enabled: Bool) {
        guard let path = selectedForeverFolder else { return }
        if enabled {
            foreverFolders.insert(path)
        } else {
            foreverFolders.remove(path)
            automaticSnapshotWrites[path]?.cancel()
            foreverExitWatch.forget(path)
            repeatSnapshotAfterExit.remove(path)
        }
        defaults.set(foreverFolders.sorted(), forKey: "foreverRecoveryFolders")
        refreshStatus()
    }

    private func observeForeverLaunch(_ app: NSRunningApplication) {
        let path = app.bundleURL.flatMap(AddonInstall.clientFolder(forBundle:))?.standardizedFileURL.path
        observeForeverClients([path])
    }

    func observeForeverClients(_ runningFolders: [String?]) {
        guard !monitoringPaused else { return }
        let ready = foreverExitWatch.observe(running: runningFolders, enabled: foreverFolders)
        for path in ready { startForeverSnapshot(at: path, automatic: true) }
    }

    func snapshotForeverNow() {
        guard let path = selectedForeverFolder else { return }
        startForeverSnapshot(at: path, automatic: false)
    }

    private func startForeverSnapshot(at path: String, automatic: Bool) {
        guard !automatic || !monitoringPaused else { return }
        if snapshotJobs.contains(path) {
            if automatic { repeatSnapshotAfterExit.insert(path) }
            return
        }
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        guard AddonInstall(wowFolder: folder).status().installed else {
            note("Install Offhand in the selected Forever client before saving its layout.")
            return
        }
        snapshotJobs.insert(path)
        let generation = monitoringGeneration
        let permission = automatic ? SnapshotWritePermission() : nil
        if let permission { automaticSnapshotWrites[path] = permission }
        func watcherIsCurrent(_ model: AppModel) -> Bool {
            !model.monitoringPaused && model.monitoringGeneration == generation && model.foreverFolders.contains(path)
        }
        snapshotQueue.async { [weak self] in
            let message: String
            var gameWasRunning = false
            do {
                message = try ForeverRecovery.snapshot(in: folder, publishIfAllowed: { publish in
                    if let permission { try permission.publish(publish) } else { try publish() }
                }, allClientsClosed: {
                    let appsClosed = try DispatchQueue.main.sync {
                        guard let model = self, !automatic || watcherIsCurrent(model) else { throw CancellationError() }
                        return !NSWorkspace.shared.runningApplications.contains(where: WowWindow.isWoW)
                    }
                    let closed = try appsClosed && MacWoWProcesses.runningPIDs().isEmpty
                    gameWasRunning = !closed
                    return closed
                })
            } catch { message = "Forever snapshot: " + error.localizedDescription }
            let waitForExit = automatic && gameWasRunning
            DispatchQueue.main.async { [weak self] in
                guard let model = self else { return }
                model.snapshotJobs.remove(path)
                model.automaticSnapshotWrites.removeValue(forKey: path)
                let current = !automatic || watcherIsCurrent(model)
                if current && waitForExit {
                    model.repeatSnapshotAfterExit.remove(path)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
                        guard let model = self, watcherIsCurrent(model) else { return }
                        model.foreverExitWatch.retryAfterExit(path)
                    }
                    return
                }
                if current { model.note(message) }
                if model.repeatSnapshotAfterExit.remove(path) != nil, !model.monitoringPaused, model.foreverFolders.contains(path) {
                    model.startForeverSnapshot(at: path, automatic: true)
                }
            }
        }
    }

    // MARK: - log

    func note(_ line: String) {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        log.insert("\(f.string(from: Date()))  \(line)", at: 0)
        if log.count > 100 { log.removeLast(log.count - 100) }
    }

    func showAbout() {
        let credits = NSAttributedString(string: "Offhand and Offhand Companion are designed and made by N4UX.")
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Offhand Companion",
            .applicationVersion: AppModel.version,
            .credits: credits,
        ])
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - as the Windows Companion presents it

    static let version = "0.1.0"
    static let revision = Bundle.main.object(forInfoDictionaryKey: "OffhandSourceRevision") as? String ?? "local"

    /// "v2.1.7 | Addon: waiting for WoW | Crafted by: N4UX", as the Windows Companion's header reads
    var headerVersion: String {
        let addonText: String
        if let a = addon, a.installed { addonText = a.version.map { "v" + $0 } ?? "found" } else { addonText = "not found" }
        return "v\(AppModel.version) for macOS (\(Self.revision)) | Addon: \(addonText) | Crafted by: N4UX"
    }

    enum Level { case good, idle, attention }
    struct StatusLine: Identifiable {
        let id: String
        let level: Level
        let text: String
        var button: String?
        var action: (() -> Void)?
    }

    /// System Status rows: WoW, the addon and the display layout (as on Windows), plus the two macOS settings
    var statusLines: [StatusLine] {
        var rows: [StatusLine] = []
        rows.append(StatusLine(id: "monitoring", level: monitoringPaused ? .attention : .good,
                               text: monitoringPaused ? "Background monitoring paused" : "Background monitoring active",
                               button: monitoringPaused ? "Resume" : "Pause", action: { [weak self] in self?.toggleMonitoring() }))
        rows.append(StatusLine(id: "wow", level: wowRunning ? .good : (runningClients.isEmpty ? .idle : .attention),
                               text: wowRunning ? "WoW: Running" + (wowWindow.isEmpty ? "" : " (\(wowWindow))") :
                                    (runningClients.isEmpty ? "WoW: Not running" : "Select the running WoW client and its addon folder.")))
        if let a = addon, a.installed {
            let issue = preview.flatMap { a.problem(for: $0) }
            rows.append(StatusLine(id: "addon", level: issue == nil ? .good : .attention,
                                   text: issue ?? "Offhand addon: \(a.version.map { "v" + $0 } ?? "found") installed",
                                   button: "WoW Folder…", action: { [weak self] in self?.chooseWowFolder() }))
        } else {
            rows.append(StatusLine(id: "addon", level: .attention,
                                   text: wowFolder == nil ? "Offhand addon: choose your WoW client folder" : "Offhand addon: not found in this WoW folder",
                                   button: "WoW Folder…", action: { [weak self] in self?.chooseWowFolder() }))
        }
        rows.append(StatusLine(id: "layout", level: planProblem == nil ? .good : .attention,
                               text: planProblem.map { "Display layout: " + $0 } ?? "Display layout planned"))
        rows.append(StatusLine(id: "ax", level: trusted ? .good : .attention,
                               text: trusted ? "Window control: allowed" : "Window control: allow in Accessibility",
                               button: trusted ? nil : "Allow…", action: { [weak self] in self?.askAccessibility() }))
        if (preview?.selectedDisplays.count ?? (layoutSettings.mode == .dual ? 2 : 0)) > 1 { rows.append(StatusLine(id: "spaces", level: separateSpaces ? .attention : .good,
                               text: separateSpaces ? "Displays have separate Spaces: turn it off" : "Separate Spaces off",
                               button: separateSpaces ? "Open Settings" : nil, action: { [weak self] in self?.openSpacesSettings() })) }
        return rows
    }

    /// the collapsed System Status line
    var statusSummary: StatusLine {
        if let first = statusLines.first(where: { $0.level == .attention }) {
            let text: String
            switch first.id {
            case "monitoring": text = "Monitoring paused"
            case "wow": text = "Choose WoW client"
            case "addon": text = "Check add-on"
            case "layout": text = "Check displays"
            case "ax": text = "Allow window control"
            default: text = "Turn off separate Spaces"
            }
            return StatusLine(id: "summary", level: .attention, text: text)
        }
        return StatusLine(id: "summary", level: wowRunning ? .good : .idle, text: wowRunning ? "WoW running" : "WoW not running")
    }

    /// the displays ticked under Span displays: the Mainhand and the workspace
    var spanIDs: [UInt32] { [mainhandID, workspaceID].filter { $0 != 0 && display($0) != nil } }

    func isSpanned(_ id: UInt32) -> Bool { spanIDs.contains(id) }

    /// ticks or unticks a display; two at a time, as Offhand spans exactly two
    func toggleSpan(_ id: UInt32) {
        var selected = spanIDs
        if let i = selected.firstIndex(of: id) {
            selected.remove(at: i)
        } else {
            selected.append(id)
            if selected.count > 2, let drop = selected.first(where: { $0 != mainhandID && $0 != id }) {
                selected.removeAll { $0 == drop }
            }
        }
        let main = selected.contains(mainhandID) ? mainhandID : (selected.first ?? 0)
        let work = selected.first(where: { $0 != main }) ?? 0
        chooseDisplays(main: main, workspace: work)
        if work == 0 { planProblem = "Select two displays." }
    }

    /// picks the Mainhand among the ticked displays; the other becomes the workspace
    func chooseMainhand(_ id: UInt32) {
        guard id != mainhandID, isSpanned(id) else { return }
        chooseDisplays(main: id, workspace: mainhandID)
    }

    func label(for d: Display, long: Bool) -> String {
        let size = "\(d.pixelWidth)×\(d.pixelHeight)"
        let name = d.name.isEmpty ? "Display \(d.number)" : "\(d.number). \(d.name)"
        return long ? "\(name)  \(size)" + (d.isPrimary ? " (Main)" : "") : name
    }

    /// "Identify Displays": every screen shows its number and role for four seconds, as on Windows
    func identifyDisplays() {
        closeIdentify()
        for d in displays {
            guard let screen = NSScreen.screens.first(where: {
                ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == d.id
            }) else { continue }
            let role: String
            if layoutSettings.mode == .regions, let config = layoutSettings.regions, let uuid = d.persistentID {
                var roles = config.game.displayID == uuid ? ["Mainhand (game)"] : []
                roles += config.workspaces.filter { $0.area.displayID == uuid }.map {
                    "Workspace " + $0.id + ($0.id == config.primaryWorkspace ? " (primary)" : "")
                }
                role = roles.isEmpty ? "Not selected" : roles.joined(separator: " · ")
            }
            else if layoutSettings.layout?.isSingleDisplay == true { role = d.id == mainhandID ? "Game and workspace" : "Not selected" }
            else { role = d.id == mainhandID ? "Mainhand (game)" : (d.id == workspaceID ? "Offhand workspace" : "Not selected") }
            let details = "\(d.pixelWidth) x \(d.pixelHeight)" + (d.isPrimary ? "  •  macOS main display" : "")
            let window = NSWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.level = .floating
            window.backgroundColor = NSColor(red: 12 / 255, green: 12 / 255, blue: 14 / 255, alpha: 1)
            window.alphaValue = 0.92
            window.collectionBehavior = [.canJoinAllSpaces, .stationary]
            window.contentView = NSHostingView(rootView: IdentifyView(number: d.number, role: role, details: details) { [weak self] in
                self?.closeIdentify()
            })
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
            identifyWindows.append(window)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in self?.closeIdentify() }
    }

    func closeIdentify() {
        for w in identifyWindows { w.orderOut(nil) }
        identifyWindows.removeAll()
    }

    /// N4UX's community links, the same as the Windows Companion's header buttons
    enum Link {
        static let website = "https://www.offhandwow.com/"
        static let discord = "https://discord.gg/J2P3SM6pAY"
        static let curseForge = "https://www.curseforge.com/wow/addons/offhand"
        static let macBuilds = "https://github.com/Abysmal-Kabal/offhand-mac-companion/actions/workflows/mac-app.yml"
    }

    func open(_ link: String) {
        if let url = URL(string: link) { NSWorkspace.shared.open(url) }
    }

    private var monitorDiagnostics = MonitorDiagnostics()

    /// what "Copy Display Diagnostics" puts on the clipboard
    @MainActor var diagnostics: String {
        let client = demoTitleBar ? nil : selectedWowApp()
        let allowed = demoTitleBar ? trusted : Accessibility.isTrusted()
        let window = allowed ? client.flatMap { WowWindow.find(app: $0) } : nil
        let outer = (window?.frame).map { ScreenRect.fromTopLeft($0, primaryHeight: Screens.primaryHeight) }
        let bar = window?.titleBarHeight ?? currentTitleBar()
        var lines = [
            "Offhand Companion \(AppModel.version) for macOS (\(Self.revision))",
            "macOS \(ProcessInfo.processInfo.operatingSystemVersionString), captured \(TopologyWriter.timestamp())",
            "WoW folder \(wowFolder?.lastPathComponent ?? "unselected"), \(runningClients.count) running, selected PID \(client.map { String($0.processIdentifier) } ?? "none")",
            "Background monitoring \(monitoringPaused ? "paused" : "active")",
            "Accessibility \(allowed ? "allowed" : "unavailable"), separate Spaces \(separateSpaces ? "on" : "off"), span test \(trialPending ? "pending" : "inactive")",
            "Status poll peak since projection start or launch: \(Int((statusPollPeak * 1000).rounded())) ms",
            pollSummary,
            "Screen Recording: \(CGPreflightScreenCaptureAccess() ? "allowed" : "not granted")",
            "WoW title bar estimate: \(Geometry.format(bar)) pt (AppKit standard \(Geometry.format(WowWindow.standardTitleBar)) pt)",
        ]
        if lastVerifiedRestore?.isSame(as: window) == true {
            lines.append("Companion previously restored this window and verified its bounds.")
        }
        let colors = demoTitleBar ? [:] : Screens.colorDiagnostics()
        for d in displays {
            lines.append("\(d.summary), desktop frame \(d.frame) pt")
            lines.append("  " + (colors[d.id] ?? "AppKit display color readings unavailable"))
        }
        lines.append("Desktop frames use points from the primary display’s bottom-left.")
        if !demoTitleBar {
            let roles = projector.diagnosticRoles(nativeSource: virtualSource.activeNativeDisplayID)
            lines += monitorDiagnostics.capture(displays: displays, roles: roles)
        }
        lines.append("Observed WoW window \(outer.map { "\($0) pt" } ?? "unavailable")")
        do {
            let desired = try selectedPlan(titleBar: bar)
            if let outer = outer, let comparison = desired.windowComparison(frame: outer, displays: displays) {
                lines.append(comparison)
            }
            if let p = confirmedSpan?.placement, p.window.isSame(as: window),
               let observed = window?.frame, !p.frames.applied.matches(observed) {
                lines.append("Observed window bounds differ from the last confirmed span for this window.")
            }
            lines += desired.diagnosticLines(observedFrame: outer) { try readLayout(desired, fromDesktopFrame: $0) }
            if let addon = addon, addon.installed, let issue = addon.problem(for: desired) { lines.append(issue) }
        } catch { lines.append("Layout unavailable. \(error.localizedDescription)") }
        if let addon = addon, addon.installed {
            let schemas = addon.schemas.map(String.init).joined(separator: ",")
            lines.append("Addon \(addon.version ?? "unknown"), protocol \(addon.companionProtocol ?? "unspecified"), schemas \(schemas.isEmpty ? "unspecified" : schemas), maximum workspaces \(addon.maxWorkspaces)")
            if let install = install, !demoTitleBar {
                let state = try? ManagedTopology(file: install.topologyFile, defaults: defaults).fileState()
                lines.append("Addon layout file on disk: \(state?.rawValue ?? "unreadable")")
            }
        } else { lines.append("Addon missing from the selected installation.") }
        let sourceStatus = virtualSource.status.isEmpty ? "idle" : virtualSource.status
        var sourceLine = "Virtual source: name=\(virtualSource.name ?? "none"), busy=\(virtualSource.busy ? "yes" : "no"), status=\(sourceStatus)"
        if !virtualSource.lastDiagnostic.isEmpty { sourceLine += " [\(virtualSource.lastDiagnostic)]" }
        lines.append(sourceLine)
        if !virtualSource.removalDiagnostic.isEmpty { lines.append(virtualSource.removalDiagnostic) }
        lines.append(projector.diagnosticDetail)
        if let lastAspectPreparation { lines.append(lastAspectPreparation) }
        if !lastFailedPlacement.isEmpty { lines += [""] + lastFailedPlacement }
        return lines.joined(separator: "\n")
    }

    @MainActor func copyDiagnostics() {
        let report = diagnostics
        let clipboard = NSPasteboard.general
        clipboard.clearContents()
        let copied = clipboard.setString(report, forType: .string)
        note(copied ? "Display diagnostics copied." : "Could not copy display diagnostics. Try copying again.")
    }
}
