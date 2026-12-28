import AppKit
import Combine
import Darwin
import OffhandCore

final class VirtualSourceController: ObservableObject {
    enum ProviderKind: String, CaseIterable, Identifiable {
        case native
        case betterDisplay
        var id: String { rawValue }
        var label: String {
            switch self {
            case .native: return "macOS Native"
            case .betterDisplay: return "BetterDisplay"
            }
        }
    }

    private static let providerDefaultsKey = "virtualSourceProvider"

    @Published var provider: ProviderKind {
        didSet {
            UserDefaults.standard.set(provider.rawValue, forKey: Self.providerDefaultsKey)
            if provider == .native && activeNativeDisplayID == nil {
                name = nil
            } else if provider == .betterDisplay {
                name = (try? VirtualDisplayIdentity.read(from: record)).map { "Offhand-" + $0.uuidString }
            }
        }
    }
    @Published private(set) var busy = false
    @Published private(set) var name: String?
    @Published private(set) var status = ""
    @Published private(set) var lastDiagnostic = ""
    private(set) var removalDiagnostic = ""
    @Published private(set) var activeNativeDisplayID: CGDirectDisplayID?
    @Published private(set) var betterDisplayConnected = false

    var isSourceConnected: Bool {
        activeNativeDisplayID != nil || betterDisplayConnected
    }

    var canDisconnectSource: Bool {
        activeNativeDisplayID != nil || (provider == .betterDisplay && name != nil)
    }

    private static let positionKey = "nativeSourcePositionV1"
    private let positionDefaults: UserDefaults
    @Published private(set) var hasPosition: Bool

    @MainActor func rememberPosition() {
        guard !busy, let id = activeNativeDisplayID,
              let snapshot = NativeSourcePosition.snapshot(id),
              let saved = NativeSourcePosition(source: snapshot.source, others: snapshot.others),
              let data = try? JSONEncoder().encode(saved) else {
            status = "Cannot identify this arrangement. Check Displays > Arrange and try again."
            return
        }
        positionDefaults.set(data, forKey: Self.positionKey)
        hasPosition = true
        status = "Saved this virtual display position for future connections."
    }

    @MainActor func forgetPosition() {
        guard !busy else { return }
        positionDefaults.removeObject(forKey: Self.positionKey)
        hasPosition = false
        status = "Forgot the saved position. The current display stays where it is."
    }

    private let nativeDisplay = NativeVirtualDisplay()
    private let runningGamePIDs: () throws -> Set<Int32>
    private let directory: URL
    private var record: URL { directory.appendingPathComponent("source-id") }

    init(positionDefaults: UserDefaults = .standard,
         runningGamePIDs: @escaping () throws -> Set<Int32> = MacWoWProcesses.runningPIDs) {
        self.positionDefaults = positionDefaults
        self.hasPosition = positionDefaults.data(forKey: Self.positionKey) != nil
        self.runningGamePIDs = runningGamePIDs
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Offhand Companion/Virtual Display", isDirectory: true)
        self.directory = dir
        let savedProvider = UserDefaults.standard.string(forKey: Self.providerDefaultsKey).flatMap(ProviderKind.init(rawValue:))
        let initialProvider = savedProvider ?? (NativeVirtualDisplay.isAvailable ? .native : .betterDisplay)
        self.provider = initialProvider
        if initialProvider == .betterDisplay,
           let id = try? VirtualDisplayIdentity.read(from: dir.appendingPathComponent("source-id")) {
            self.name = "Offhand-" + id.uuidString
        }
    }

    @MainActor func connect(width: String, height: String, allowed: @escaping @MainActor () throws -> Void) {
        guard let w = Int(width), let h = Int(height) else {
            status = "Enter the source width and height in whole pixels."
            return
        }
        do { run(try SourceDisplayMode(width: w, height: h), allowed: allowed) }
        catch { status = error.localizedDescription }
    }

    @MainActor func disconnect(allowed: @escaping @MainActor () throws -> Void) { run(nil, allowed: allowed) }

    @MainActor private func run(_ mode: SourceDisplayMode?, allowed: @escaping @MainActor () throws -> Void) {
        guard !busy else { return }
        do { try allowed() } catch { status = error.localizedDescription; return }
        busy = true
        removalDiagnostic = ""
        let activeProvider: ProviderKind = mode == nil && activeNativeDisplayID != nil ? .native : provider
        status = mode == nil ? "Checking the source before disconnecting..." : "Connecting the virtual source..."
        if activeProvider == .native {
            performNative(mode, allowed: allowed)
            return
        }
        Task { @MainActor in
            do {
                let executable = try await Self.providerExecutable()
                try allowed()
                performBetterDisplay(mode, provider: executable, allowed: allowed)
            } catch {
                lastDiagnostic = "launch error=\(error.localizedDescription)"
                status = error.localizedDescription
                busy = false
            }
        }
    }

    @MainActor private func performNative(_ mode: SourceDisplayMode?,
                                          allowed: @escaping @MainActor () throws -> Void) {
        let directory = self.directory
        let native = self.nativeDisplay
        let savedPosition = positionDefaults.data(forKey: Self.positionKey)
            .flatMap { try? JSONDecoder().decode(NativeSourcePosition.self, from: $0) }
        let actionLabel = mode.map { "connect \($0.resolution)" } ?? "disconnect"
        DispatchQueue.global(qos: .userInitiated).async {
            let message: String
            var diagnostic = "macOS Native CGVirtualDisplay, action=\(actionLabel)"
            var newActiveID: CGDirectDisplayID? = native.currentDisplayID
            var newName: String? = native.currentDisplayID != nil ? native.displayName : nil
            do {
                message = try Self.withLock(in: directory) {
                    if let mode {
                        let display = try native.connect(mode, ready: { id, expected in
                            DispatchQueue.main.sync { Self.matches(id, expected) }
                        }, configureDisplay: { id, expected in
                            DispatchQueue.main.sync { Self.applyLoDPIMode(id, expected) }
                        }, inspect: { id in
                            DispatchQueue.main.sync { Self.inspectDisplay(id) }
                        }, pause: {
                            Thread.sleep(forTimeInterval: 0.5)
                        })
                        var placement = ""
                        if newActiveID == nil, let savedPosition {
                            placement = DispatchQueue.main.sync {
                                do { try allowed() }
                                catch { return " Position unchanged. " + error.localizedDescription }
                                return " " + savedPosition.restore(display)
                            }
                            diagnostic += ", position=\(placement)"
                        }
                        let label = DispatchQueue.main.sync {
                            Screens.read().first(where: { $0.id == display })?.summary ?? "display ID \(display)"
                        }
                        newActiveID = display
                        newName = native.displayName
                        diagnostic += ", result=connected displayID \(display)"
                        return "Connected at \(mode.resolution) (1x). In Setup select \(label) for Mainhand and one Workspace.\(placement)"
                    }
                    try native.disconnect(checkRemoval: { id in
                        let gamePIDs = try self.runningGamePIDs()
                        try DispatchQueue.main.sync {
                            try allowed()
                            try self.checkRemoval(id, gamePIDs: gamePIDs)
                        }
                    }, online: { id in
                        DispatchQueue.main.sync { Self.stillListed(id) }
                    }, pause: {
                        Thread.sleep(forTimeInterval: 0.5)
                    })
                    newActiveID = nil
                    newName = nil
                    diagnostic += ", result=disconnected"
                    return "macOS Native virtual display disconnected."
                }
            } catch {
                diagnostic += ", error=\(error.localizedDescription)"
                message = error.localizedDescription
                newActiveID = native.currentDisplayID
                newName = native.currentDisplayID != nil ? native.displayName : nil
            }
            DispatchQueue.main.async {
                self.activeNativeDisplayID = newActiveID
                self.name = newName
                self.status = message
                self.lastDiagnostic = diagnostic
                self.busy = false
            }
        }
    }

    private static func bundleVersion(at bundleURL: URL?) -> String {
        guard let info = bundleURL.flatMap({ Bundle(url: $0)?.infoDictionary }) else { return "unknown" }
        let short = info["CFBundleShortVersionString"] as? String
        let build = info["CFBundleVersion"] as? String
        switch (short, build) {
        case let (s?, b?) where s != b: return "\(s) (\(b))"
        case let (s?, _): return s
        case let (_, b?): return b
        default: return "unknown"
        }
    }

    @MainActor private static func providerExecutable() async throws -> (executable: URL, justLaunched: Bool, version: String) {
        let bundleID = "pro.betterdisplay.BetterDisplay"
        if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .first(where: { !$0.isTerminated }), let executable = running.executableURL {
            return (executable, false, bundleVersion(at: running.bundleURL))
        }
        let workspace = NSWorkspace.shared
        guard let url = workspace.urlForApplication(withBundleIdentifier: bundleID) else {
            throw SourceDisplayError("Install BetterDisplay and enable CLI access in its Integration settings to manage a source here.")
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        let app = try await workspace.openApplication(at: url, configuration: config)
        guard app.bundleIdentifier == bundleID, let executable = app.executableURL else {
            throw SourceDisplayError("Cannot locate the BetterDisplay command-line executable.")
        }
        return (executable, true, bundleVersion(at: app.bundleURL ?? url))
    }

    @MainActor private func performBetterDisplay(_ mode: SourceDisplayMode?,
                                               provider: (executable: URL, justLaunched: Bool, version: String),
                                               allowed: @escaping @MainActor () throws -> Void) {
        let directory = self.directory, record = self.record
        let actionLabel = mode.map { "connect \($0.resolution)" } ?? "disconnect"
        DispatchQueue.global(qos: .userInitiated).async {
            let message: String
            var diagnostic = "BetterDisplay \(provider.version), action=\(actionLabel)"
            var connectedAfter = self.betterDisplayConnected
            do {
                message = try Self.withLock(in: directory) {
                    let attempts = provider.justLaunched ? 6 : 1
                    var probed: DisplayInventory?
                    for attempt in 0..<attempts {
                        do {
                            probed = try ManagedVirtualDisplay.probeInventory {
                                try VirtualDisplayCommand.run(executable: provider.executable, arguments: $0)
                            }
                            break
                        } catch let error as SourceDisplayError where attempt + 1 < attempts &&
                                    (error.errorDescription ?? "").contains("BetterDisplay timed out") {
                            Thread.sleep(forTimeInterval: 1.0)
                        }
                    }
                    guard let inventory = probed else {
                        throw SourceDisplayError("BetterDisplay timed out. Check the running provider and retry.")
                    }
                    diagnostic += ", inventory=\(inventory.structured ? "v5" : "v4") (\(inventory.names.count) entries)"
                    let id: UUID
                    if mode != nil { id = try VirtualDisplayIdentity.acquire(at: record) }
                    else if let saved = try VirtualDisplayIdentity.read(from: record) { id = saved }
                    else {
                        diagnostic += ", result=no managed source"
                        connectedAfter = false
                        return "Companion has no managed virtual source."
                    }
                    let source = ManagedVirtualDisplay(id: id, command: {
                        try VirtualDisplayCommand.run(executable: provider.executable, arguments: $0)
                    }, ready: { display, mode in
                        DispatchQueue.main.sync { Self.matches(display, mode) }
                    }, checkRemoval: { display in
                        let gamePIDs = try self.runningGamePIDs()
                        try DispatchQueue.main.sync {
                            try allowed()
                            try self.checkRemoval(display, gamePIDs: gamePIDs)
                        }
                    }, online: { CGDisplayIsOnline($0) != 0 }, configureDisplay: { display, mode in
                        DispatchQueue.main.sync { Self.applyLoDPIMode(display, mode) }
                    })
                    if let mode {
                        let display = try source.connect(mode)
                        let label = DispatchQueue.main.sync {
                            Screens.read().first(where: { $0.id == display })?.summary ?? "display ID \(display)"
                        }
                        connectedAfter = true
                        diagnostic += ", result=connected displayID \(display)"
                        return "Connected at \(mode.resolution) (1×). In Setup select \(label) for Mainhand and one Workspace."
                    }
                    try source.disconnect()
                    connectedAfter = false
                    diagnostic += ", result=disconnected"
                    return "Source disconnected. Create / Connect reuses the saved definition."
                }
            } catch {
                diagnostic += ", error=\(error.localizedDescription)"
                message = error.localizedDescription
            }
            let saved = try? VirtualDisplayIdentity.read(from: record)
            DispatchQueue.main.async {
                self.betterDisplayConnected = connectedAfter
                if self.provider == .betterDisplay {
                    self.name = saved.map { "Offhand-" + $0.uuidString }
                }
                self.status = message
                self.lastDiagnostic = diagnostic
                self.busy = false
            }
        }
    }

    // Like the window trial journal, an advisory lock covers all reads, writes and provider operations.
    // A force-quit releases the lock while leaving the stable source identity available to the next launch.
    private static func withLock<T>(in directory: URL, _ body: () throws -> T) throws -> T {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fd = Darwin.open(directory.path, O_RDONLY)
        guard fd >= 0 else { throw SourceDisplayError("Cannot open the virtual display record.") }
        defer { Darwin.close(fd) }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { throw SourceDisplayError("Another Companion is managing this source.") }
        return try body()
    }

    static func onlineIDs() -> Set<CGDirectDisplayID>? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 128)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count) == .success,
              Int(count) < ids.count else { return nil }
        return Set(ids.prefix(Int(count)))
    }

    /// A released display ID can keep answering per-ID queries after WindowServer removes it.
    /// Wait for it to disappear from both lists. A failed inventory read cannot confirm removal.
    @MainActor static func stillListed(_ id: CGDirectDisplayID) -> Bool {
        guard let ids = onlineIDs() else { return true }
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return ids.contains(id) || NSScreen.screens.contains {
            ($0.deviceDescription[key] as? NSNumber)?.uint32Value == id
        }
    }

    @MainActor static func matches(_ id: UInt32, _ mode: SourceDisplayMode) -> Bool {
        guard CGDisplayIsActive(id) != 0, CGDisplayIsInMirrorSet(id) == 0 else { return false }
        return Screens.read().contains {
            $0.id == id && $0.scale == 1 && $0.pixelWidth == mode.width && $0.pixelHeight == mode.height
        }
    }

    @MainActor static func applyLoDPIMode(_ id: UInt32, _ mode: SourceDisplayMode) {
        if CGDisplayIsInMirrorSet(id) != 0 {
            var config: CGDisplayConfigRef?
            if CGBeginDisplayConfiguration(&config) == .success, let config {
                CGConfigureDisplayMirrorOfDisplay(config, id, kCGNullDirectDisplay)
                CGCompleteDisplayConfiguration(config, .forSession)
            }
        }
        let options = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary
        guard let rawModes = CGDisplayCopyAllDisplayModes(id, options) as? [CGDisplayMode] else { return }
        let matches = rawModes.filter {
            $0.width == mode.width && $0.height == mode.height &&
            $0.pixelWidth == mode.width && $0.pixelHeight == mode.height
        }
        guard let chosen = matches.first(where: { $0.refreshRate >= 59 }) ?? matches.first else { return }
        _ = CGDisplaySetDisplayMode(id, chosen, nil)
    }

    @MainActor static func inspectDisplay(_ id: UInt32) -> String {
        let online = CGDisplayIsOnline(id) != 0 ? 1 : 0
        let active = CGDisplayIsActive(id) != 0 ? 1 : 0
        let mirror = CGDisplayIsInMirrorSet(id) != 0 ? 1 : 0
        let cgSize = "\(CGDisplayPixelsWide(id))x\(CGDisplayPixelsHigh(id))"
        let nsDesc = Screens.read().first(where: { $0.id == id })
            .map { "\($0.pixelWidth)x\($0.pixelHeight)@\(Int($0.scale.rounded()))x" } ?? "none"
        let options = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary
        let rawModes = (CGDisplayCopyAllDisplayModes(id, options) as? [CGDisplayMode]) ?? []
        let sample = rawModes.prefix(3).map { "\($0.width)x\($0.height)/\($0.pixelWidth)x\($0.pixelHeight)" }.joined(separator: ",")
        let modeSummary = rawModes.isEmpty ? "0" : "\(rawModes.count)(\(sample))"
        return "id=\(id) online=\(online) active=\(active) mirror=\(mirror) cg=\(cgSize) ns=\(nsDesc) modes=\(modeSummary)"
    }

    @MainActor private func checkRemoval(_ id: UInt32, gamePIDs: Set<Int32>) throws {
        guard CGDisplayIsOnline(id) != 0 else { throw SourceDisplayError("Waiting for macOS to identify the source. Retry Disconnect.") }
        let games = gamePIDs.union(NSWorkspace.shared.runningApplications.filter(WowWindow.isWoW).map(\.processIdentifier))
        let source = CGDisplayBounds(id)
        removalDiagnostic = "Disconnect check (Quartz top-left points): source \(id) \(source)"
        var frames: [[CGRect?]] = []
        if !games.isEmpty {
            guard let windows = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]] else {
                throw SourceDisplayError("Cannot verify WoW's position. Restore or exit WoW before disconnecting.")
            }
            for game in games.sorted() {
                let entries = windows.filter {
                    ($0[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == game &&
                    ($0[kCGWindowLayer as String] as? NSNumber)?.intValue == 0
                }
                var visible: [CGRect?] = []
                var hidden: [CGRect?] = []
                removalDiagnostic += "\nWoW PID \(game), \(entries.count) normal-layer windows."
                for entry in entries {
                    let bounds = entry[kCGWindowBounds as String] as? [String: Any]
                    let frame = bounds.flatMap { CGRect(dictionaryRepresentation: $0 as CFDictionary) }
                    let onScreen = (entry[kCGWindowIsOnscreen as String] as? NSNumber)?.boolValue == true
                    if onScreen { visible.append(frame) } else { hidden.append(frame) }
                    let number = (entry[kCGWindowNumber as String] as? NSNumber)?.stringValue ?? "?"
                    let geometry = frame.map { String(describing: $0) } ?? "unreadable"
                    removalDiagnostic += "\nWindow \(number) \(onScreen ? "onscreen" : "offscreen") \(geometry)"
                }
                var ax: [CGRect]?
                if !hidden.isEmpty, Accessibility.isTrusted(), let app = NSRunningApplication(processIdentifier: game) {
                    ax = WowWindow.visibleWindowFrames(app: app)
                }
                let checked = SourceDisplayRemoval.framesToCheck(visible: visible, hidden: hidden, accessibility: ax)
                let inventory = ax.map { String(describing: $0) } ?? (hidden.isEmpty ? "not needed" : "unavailable")
                removalDiagnostic += "\nChecked \(checked.count) frames. AX inventory \(inventory)."
                frames.append(checked)
            }
        }
        try SourceDisplayRemoval.check(bounds: source, isMain: CGMainDisplayID() == id,
                                       screenCount: NSScreen.screens.count, windowsByGame: frames)
    }
}
