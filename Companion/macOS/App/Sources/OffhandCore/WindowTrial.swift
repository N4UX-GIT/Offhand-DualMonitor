import Foundation

extension ScreenRect {
    public var isUsable: Bool {
        [x, y, width, height, right, top].allSatisfy { $0.isFinite } && width > 0 && height > 0
    }

    public func matches(_ other: ScreenRect, tolerance: Double = 2) -> Bool {
        isUsable && other.isUsable && abs(x - other.x) <= tolerance && abs(y - other.y) <= tolerance
            && abs(width - other.width) <= tolerance && abs(height - other.height) <= tolerance
    }

    public func coversRequestedWorkAreas(of requested: ScreenRect, workAreas: [ScreenRect]) -> Bool {
        guard isUsable, requested.isUsable, !workAreas.isEmpty else { return false }
        return workAreas.allSatisfy { work in
            guard let expected = requested.intersection(work), let covered = intersection(expected) else { return false }
            return covered.matches(expected)
        }
    }
}

/// Both frames are AX desktop points on the same WoW window.
public struct WindowTrial {
    public let before: ScreenRect
    public let applied: ScreenRect
    public let expires: Date
    private let uptimeDeadline: TimeInterval
    public init(before: ScreenRect, applied: ScreenRect, started: Date, uptime: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        self.before = before
        self.applied = applied
        self.expires = started.addingTimeInterval(20)
        self.uptimeDeadline = uptime + 20
    }

    public func remaining(now: Date, uptime: TimeInterval = ProcessInfo.processInfo.systemUptime) -> TimeInterval {
        max(0, min(uptimeDeadline - uptime, expires.timeIntervalSince(now)))
    }

    public func canKeep(current: ScreenRect?, now: Date) -> Bool {
        remaining(now: now) > 0 && current?.matches(applied) == true
    }

    public enum UndoResult { case restored, changed, unverified }
    public func undo(read: () -> ScreenRect?, set: (ScreenRect) -> Bool) -> UndoResult {
        guard let current = read(), current.isUsable else { return .unverified }
        if current.matches(before) { return .restored }
        guard current.matches(applied) else { return .changed }
        _ = set(before)
        return read()?.matches(before) == true ? .restored : .unverified
    }
}

/// Read-only samples after one Accessibility move. Consecutive delayed samples
/// allow a late resize to settle without claiming ownership of a later user move.
public struct PlacementReadback {
    public let immediate: ScreenRect?
    public let intermediate: ScreenRect?
    public let final: ScreenRect?

    public static func observe(immediate: ScreenRect?, read: @escaping () -> ScreenRect?,
                               after: @escaping (TimeInterval, @escaping () -> Void) -> Void,
                               completion: @escaping (PlacementReadback) -> Void) {
        after(0.15) {
            let second = read()
            after(0.20) {
                completion(PlacementReadback(immediate: immediate, intermediate: second, final: read()))
            }
        }
    }

    public var settled: ScreenRect? {
        guard let last = final, intermediate?.matches(last) == true else { return nil }
        return last
    }

    public func restorationResult(before: ScreenRect) -> WindowTrial.UndoResult {
        settled?.matches(before) == true ? .restored : .unverified
    }

    /// Only an uninterrupted observation of the initially applied frame can
    /// authorize undo. WindowTrial checks the live frame again before writing.
    public func rollback(before: ScreenRect, undo: (WindowTrial) -> WindowTrial.UndoResult) -> WindowTrial.UndoResult {
        guard let first = immediate, let middle = intermediate, let last = final else { return .unverified }
        if last.matches(before) {
            return undo(WindowTrial(before: before, applied: before, started: Date()))
        }
        guard first.matches(middle), first.matches(last) else { return .changed }
        return undo(WindowTrial(before: before, applied: first, started: Date()))
    }
}

/// Repeated spans retain the file that preceded the first write. An addon update
/// or another client can replace the file between Span and Restore.
public struct ManagedTopology {
    private struct Backup: Codable {
        let prior: Data?
        let generated: Data
        // Older backups have neither field.
        let owner: String?
        let writtenAt: Date?
    }

    public struct Access {
        public let session: String?
        public let launchedAt: Date?
        public let sessions: Set<String>

        public init(session: String?, launchedAt: Date?, sessions: Set<String>) {
            self.session = session
            self.launchedAt = launchedAt
            self.sessions = sessions
        }

        public var hasTarget: Bool { session.map(sessions.contains) ?? sessions.isEmpty }
    }

    public struct Snapshot {
        public let contents: Data?
        fileprivate let ownership: Data?
    }
    private let file: URL
    private let defaults: UserDefaults
    private var key: String { "managedTopology:" + file.standardizedFileURL.path }

    public init(file: URL, defaults: UserDefaults = .standard) {
        self.file = file
        self.defaults = defaults
    }

    public func current() throws -> Data? {
        do { return try Data(contentsOf: file) }
        catch let error as NSError where error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoSuchFileError {
            return nil
        }
    }

    public func snapshot() throws -> Snapshot {
        try Snapshot(contents: current(), ownership: defaults.data(forKey: key))
    }

    private func backup(_ data: Data?) throws -> Backup? {
        guard let data = data else { return nil }
        return try PropertyListDecoder().decode(Backup.self, from: data)
    }

    public enum FileState: String {
        case missing = "file missing"
        case placeholder = "packaged placeholder"
        case unmanaged = "existing file without a recorded Companion write"
        case published = "matches the last recorded Companion write"
        case changed = "changed since the last recorded Companion write"
    }

    /// Read-only evidence about the file on disk. Only the addon can report which layout it loaded.
    public func fileState() throws -> FileState {
        let state = try snapshot()
        guard let contents = state.contents else { return .missing }
        if let saved = try backup(state.ownership) {
            return contents == saved.generated ? .published : .changed
        }
        return isMissingOrPackaged(contents) ? .placeholder : .unmanaged
    }

    public enum Conflict: Error, LocalizedError {
        case changed, otherClient
        public var errorDescription: String? {
            switch self {
            case .changed: return "The addon layout changed. Review it and start a new span."
            case .otherClient: return "Another WoW session owns this layout. Select a client and use Span WoW Now to replace it."
            }
        }
    }

    public func canManage(_ snapshot: Snapshot, as access: Access) throws -> Bool {
        guard access.hasTarget else { return false }
        guard let saved = try backup(snapshot.ownership) else { return true }
        // Explicit folder recovery when no game uses this install.
        if access.sessions.isEmpty { return true }
        guard let owner = saved.owner else { return access.sessions.count == 1 }
        if owner == access.session { return true }
        // A new launch can inherit a stopped client's layout. A client that was
        // already running when another took over cannot inherit that later write.
        guard access.sessions.count == 1, !access.sessions.contains(owner),
              let launched = access.launchedAt, let written = saved.writtenAt else { return false }
        return launched > written
    }

    private static let packagedPlaceholders = [
        Data(TopologyWriter.inert.utf8),
        Data(TopologyWriter.inert.replacingOccurrences(of: "\r\n", with: "\n").utf8)
    ]

    private func isMissingOrPackaged(_ contents: Data?) -> Bool {
        contents.map { Self.packagedPlaceholders.contains($0) } ?? true
    }

    public func canWriteAutomatically(_ observed: Snapshot, as access: Access) throws -> Bool {
        guard try canManage(observed, as: access) else { return false }
        if isMissingOrPackaged(observed.contents) { return true }
        return try backup(observed.ownership)?.generated == observed.contents
    }

    /// Re-publish only bytes previously verified for this same window and WoW launch.
    /// Re-check ownership and contents after the live window check, which may take time.
    public func repairConfirmed(_ generated: Data, access: () -> Access, matchesWindow: () -> Bool) throws -> Bool {
        let observed = try snapshot()
        guard isMissingOrPackaged(observed.contents), let saved = try backup(observed.ownership),
              saved.generated == generated, let owner = saved.owner else { return false }
        let active = access()
        guard active.session == owner, active.sessions == [owner], matchesWindow() else { return false }
        let latest = try snapshot()
        guard latest.contents == observed.contents, latest.ownership == observed.ownership else { return false }
        try generated.write(to: file, options: .atomic)
        return true
    }

    public func write(_ text: String, replacing expected: Snapshot, as access: Access,
                      automatic: Bool = false,
                      beforePublication: ((Data, Data?) throws -> Void)? = nil,
                      using writeFile: (String) throws -> Void) throws {
        let now = try snapshot()
        guard now.contents == expected.contents && now.ownership == expected.ownership else { throw Conflict.changed }
        guard access.hasTarget else { throw Conflict.otherClient }
        let previous = try backup(now.ownership)
        if automatic {
            guard try canManage(now, as: access) else { throw Conflict.otherClient }
            guard isMissingOrPackaged(now.contents) || now.contents == previous?.generated else { throw Conflict.changed }
        }
        let prior: Data?
        if let previous = previous, now.contents == previous.generated || (automatic && isMissingOrPackaged(now.contents)) {
            prior = previous.prior
        } else { prior = now.contents }
        let encoded = try PropertyListEncoder().encode(Backup(prior: prior, generated: Data(text.utf8),
                                                              owner: access.session, writtenAt: Date()))
        if let prepare = beforePublication {
            try prepare(encoded, now.ownership)
            let latest = try snapshot()
            guard latest.contents == now.contents && latest.ownership == now.ownership else { throw Conflict.changed }
        }
        try writeFile(text)
        defaults.set(encoded, forKey: key)
    }

    /// Complete an explicit Keep interrupted after the bridge was written and
    /// before its backup reached preferences. Another owner's metadata wins.
    public func finishInterruptedKeep(_ record: InterruptedWindowTrial, as access: Access) throws -> Bool {
        guard access.hasTarget, access.session == record.session else { return false }
        return try finishKeepMetadata(record)
    }

    /// The source WoW launch has ended. Only complete bookkeeping for the
    /// previously published file at the recorded installation. Its recorded
    /// owner remains the old launch. No authority passes to a later game.
    public func finishInterruptedKeepAfterExit(_ record: InterruptedWindowTrial) throws -> Bool {
        let root = URL(fileURLWithPath: record.installPath, isDirectory: true)
        let expected = AddonInstall(wowFolder: root).topologyFile.standardizedFileURL
        guard expected == file.standardizedFileURL,
              expected.resolvingSymlinksInPath().standardizedFileURL.path == (record.publishedBridgePath ?? expected.path)
        else { return false }
        return try finishKeepMetadata(record)
    }

    private func finishKeepMetadata(_ record: InterruptedWindowTrial) throws -> Bool {
        let current = try snapshot()
        guard record.wasPublished(contents: current.contents), let intended = record.preparedOwnership,
              let next = try backup(intended), next.owner == record.session, next.generated == current.contents else { return false }
        if current.ownership != intended {
            guard record.matchesPriorOwnership(current.ownership) else { return false }
            defaults.set(intended, forKey: key)
        }
        return true
    }

    public func stillPrecedesInterruptedKeep(_ record: InterruptedWindowTrial) throws -> Bool {
        let state = try snapshot()
        return record.keepState(contents: state.contents) == .original
            && (record.preparedOwnership == nil || record.matchesPriorOwnership(state.ownership))
    }

    public enum Restoration { case restored, externalChange, unmanaged, otherClient }
    /// Disconnect recovery acts only on this live session's unchanged span in an unshared installation.
    public func ownsCurrent(_ generated: Data, as access: Access) throws -> Bool {
        guard let owner = access.session, access.sessions == [owner] else { return false }
        let state = try snapshot()
        guard state.contents == generated, let saved = try backup(state.ownership) else { return false }
        return saved.owner == owner && saved.generated == generated
    }

    public func restore(as access: Access) throws -> Restoration {
        let observed = try snapshot()
        guard let saved = try backup(observed.ownership) else { return .unmanaged }
        guard try canManage(observed, as: access) else { return .otherClient }
        guard observed.contents == saved.generated else {
            defaults.removeObject(forKey: key)
            return .externalChange
        }
        // A packaged placeholder is needed for addon loading even if it was initially missing.
        try (saved.prior ?? Data(TopologyWriter.inert.utf8)).write(to: file, options: .atomic)
        defaults.removeObject(forKey: key)
        return .restored
    }
}

public enum WindowRestore {
    /// A saved single-display window returns to its previous bounds.
    /// A fallback box only needs to settle completely within the target display.
    public static func verified(settled: ScreenRect?, targetAX: ScreenRect,
                                targetDisplayCocoa: ScreenRect, primaryHeight: Double,
                                exact: Bool) -> Bool {
        guard let settled, settled.isUsable else { return false }
        if settled.matches(targetAX) { return true }
        guard !exact else { return false }
        let cocoa = ScreenRect.fromTopLeft(settled, primaryHeight: primaryHeight)
        guard let inside = targetDisplayCocoa.intersection(cocoa) else { return false }
        return inside.matches(cocoa)
    }
}
