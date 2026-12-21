import CryptoKit
import Darwin
import Foundation

/// Geometry is recorded in AX points. A PID alone cannot identify a game launch,
/// and a game can replace its main window without exiting.
public struct InterruptedWindowTrial: Codable {
    private let version: Int
    public let session: String
    public let installPath: String
    public let windowID: UInt32
    public let displays: [Display]
    public let before: ScreenRect
    public private(set) var target: ScreenRect
    // Optional for compatibility with existing interrupted tests. The first
    // recorded result of the final move retires this intermediate intent.
    fileprivate var preparation: ScreenRect?
    fileprivate var keepingDigest: Data?
    fileprivate var beforeKeepDigest: Data?
    // Captures the exact backup ManagedTopology will publish, including the file
    // from before the first span. A force-quit can separate the two writes.
    var preparedOwnership: Data?
    fileprivate var priorOwnershipDigest: Data?
    public fileprivate(set) var confirmedSelection: String?
    fileprivate(set) var publishedBridgePath: String?

    public init(session: String, installPath: String, windowID: UInt32, displays: [Display],
                before: ScreenRect, target: ScreenRect) {
        version = 1
        self.session = session
        self.installPath = installPath
        self.windowID = windowID
        self.displays = displays
        self.before = before
        self.target = target
    }

    fileprivate var valid: Bool {
        version == 1 && !session.isEmpty && installPath.hasPrefix("/") && windowID != 0
            && before.isUsable && target.isUsable && !displays.isEmpty
            && (preparation.map(validPreparation) ?? true)
            && displays.allSatisfy { $0.frame.isUsable && $0.scale.isFinite && $0.scale > 0 }
            && (keepingDigest == nil || keepingDigest?.count == 32)
            && (beforeKeepDigest == nil || beforeKeepDigest?.count == 32)
            && (priorOwnershipDigest == nil || priorOwnershipDigest?.count == 32)
    }

    fileprivate func validPreparation(_ frame: ScreenRect) -> Bool {
        !keepRequested && frame.isUsable && frame.x == before.x && frame.y == before.y &&
            frame.width == before.width && frame.height >= before.height * 0.95 && before.height - frame.height > 2
    }

    fileprivate mutating func applied(_ frame: ScreenRect) {
        preparation = nil
        target = frame
    }

    public func matchesRecoveryFrame(_ frame: ScreenRect?) -> Bool {
        guard let frame else { return false }
        return frame.matches(target) || (!keepRequested && preparation == frame)
    }

    public var keepRequested: Bool { keepingDigest != nil }

    public enum KeepState { case notRequested, original, published, changed }

    public func keepState(contents: Data?) -> KeepState {
        guard let kept = keepingDigest else { return .notRequested }
        let actual = contents.map { Data(SHA256.hash(data: $0)) }
        if actual == kept { return .published }
        return actual == beforeKeepDigest ? .original : .changed
    }

    public func wasPublished(contents: Data?) -> Bool {
        keepState(contents: contents) == .published
    }

    func matchesPriorOwnership(_ contents: Data?) -> Bool {
        contents.map { Data(SHA256.hash(data: $0)) } == priorOwnershipDigest
    }

    public func resolve(session: String, installPath: String, windowID: UInt32, displays: [Display],
                        read: () -> ScreenRect?, set: (ScreenRect) -> Bool) -> WindowTrial.UndoResult {
        guard valid, session == self.session, installPath == self.installPath, windowID == self.windowID,
              displays == self.displays, let primary = displays.first(where: { $0.isPrimary }) else { return .changed }
        let cocoa = ScreenRect.fromTopLeft(before, primaryHeight: primary.frame.height)
        guard displays.contains(where: { $0.frame.intersection(cocoa) != nil }) else { return .changed }
        if !keepRequested, let preparation, read() == preparation {
            // Recheck the exact prepared bounds before undoing the first step.
            guard read() == preparation else { return .changed }
            _ = set(before)
            return read()?.matches(before) == true ? .restored : .unverified
        }
        return WindowTrial(before: before, applied: target, started: Date()).undo(read: read, set: set)
    }
}

/// Keep the directory lock while a trial is active. The kernel releases it when
/// Companion dies. Atomic replacements always leave a complete intent for the next opener.
public final class TrialJournal {
    public enum Problem: String, LocalizedError {
        case busy = "Another Companion is testing or recovering a layout."
        case pending = "A previous window test still needs recovery."
        case invalid = "The interrupted window test record could not be verified."
        public var errorDescription: String? { rawValue }
    }

    public static let filename = "interrupted-trial.json"
    private static let maximumBytes = 16 * 1024 * 1024
    private let directoryFD: Int32
    private let file: URL

    public init(directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        file = directory.appendingPathComponent(Self.filename)
        let fd = open(directory.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            close(fd)
            throw Problem.busy
        }
        directoryFD = fd
    }

    deinit { close(directoryFD) }

    public func pending() throws -> InterruptedWindowTrial? {
        let data: Data
        do {
            let info = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
            guard info.isRegularFile == true, info.isSymbolicLink != true, let size = info.fileSize,
                  size <= Self.maximumBytes else { throw Problem.invalid }
            data = try Data(contentsOf: file)
        } catch let error as NSError where error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoSuchFileError {
            return nil
        }
        guard let record = try? JSONDecoder().decode(InterruptedWindowTrial.self, from: data),
              record.valid else { throw Problem.invalid }
        return record
    }

    private func write(_ record: InterruptedWindowTrial) throws {
        guard record.valid else { throw Problem.invalid }
        let bytes = try JSONEncoder().encode(record)
        guard bytes.count <= Self.maximumBytes else { throw Problem.invalid }
        try bytes.write(to: file, options: .atomic)
    }

    public func begin(_ record: InterruptedWindowTrial) throws {
        guard try pending() == nil else { throw Problem.pending }
        try write(record)
    }

    public func recordPreparation(_ frame: ScreenRect) throws {
        guard var record = try pending(), record.validPreparation(frame) else { throw Problem.invalid }
        record.preparation = frame
        try write(record)
    }

    public func recordApplied(_ frame: ScreenRect) throws {
        guard var record = try pending() else { throw Problem.invalid }
        record.applied(frame)
        try write(record)
    }

    public func markKeeping(_ generated: Data, replacing previous: Data? = nil,
                            ownership: Data? = nil, replacingOwnership: Data? = nil,
                            selection: String? = nil, bridgeFile: URL? = nil) throws {
        guard var record = try pending() else { throw Problem.invalid }
        record.keepingDigest = Data(SHA256.hash(data: generated))
        record.beforeKeepDigest = previous.map { Data(SHA256.hash(data: $0)) }
        record.preparedOwnership = ownership
        record.priorOwnershipDigest = replacingOwnership.map { Data(SHA256.hash(data: $0)) }
        record.confirmedSelection = selection
        record.publishedBridgePath = bridgeFile?.resolvingSymlinksInPath().standardizedFileURL.path
        try write(record)
    }

    public func clear() throws {
        try FileManager.default.removeItem(at: file)
    }

    public func archiveUnreadable() throws {
        let copy = file.deletingLastPathComponent().appendingPathComponent("unreadable-" + UUID().uuidString + ".json")
        try FileManager.default.moveItem(at: file, to: copy)
    }
}
