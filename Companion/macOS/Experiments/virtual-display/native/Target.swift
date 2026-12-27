import AppKit
import ApplicationServices
import CryptoKit

private func fields(_ pattern: String, in text: String) throws -> [String] {
    let re = try NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])
    let matches = re.matches(in: text, range: NSRange(text.startIndex..., in: text))
    guard matches.count == 1, let m = matches.first else { throw ProbeError("Unsupported Companion layout.") }
    return (1..<m.numberOfRanges).compactMap { Range(m.range(at: $0), in: text).map { String(text[$0]) } }
}

// Format the existing SHA-256 wire value without a Foundation formatter
// per byte. Always re-read and hash the layout, even during a recovery.
func layoutDigest(_ bytes: Data) -> String {
    let hex = Array("0123456789abcdef".utf8)
    var result = [UInt8]()
    result.reserveCapacity(64)
    for byte in SHA256.hash(data: bytes) {
        result.append(hex[Int(byte >> 4)])
        result.append(hex[Int(byte & 15)])
    }
    return String(decoding: result, as: UTF8.self)
}

private func layoutData(_ url: URL, digest: String, stage: (CaptureCheck.Phase) -> Void = { _ in }) throws -> Data {
    stage(.layout)
    let file = try FileHandle(forReadingFrom: url)
    defer {
        stage(.layoutClose)
        try? file.close()
    }
    stage(.layoutRead)
    let bytes = try file.read(upToCount: 131073) ?? Data()
    stage(.layoutDigest)
    guard bytes.count <= 131072, layoutDigest(bytes) == digest
    else { throw ProbeError("Reload the layout file written by this WoW installation.") }
    return bytes
}

struct GameWindow: Sendable {
    let pid: pid_t, id: CGWindowID, launched: Date, frame: CGRect, bundle: URL

    static func find(isGame: (String) -> Bool, pid: pid_t? = nil, windowID: CGWindowID? = nil) throws -> GameWindow {
        let app: NSRunningApplication
        if let pid {
            guard let matched = NSWorkspace.shared.runningApplications.first(where: {
                !$0.isTerminated && $0.processIdentifier == pid &&
                ($0.executableURL?.path).map(isGame) == true
            }) else { throw ProbeError("Show one windowed WoW client on the virtual screen.") }
            app = matched
        } else {
            let games = NSWorkspace.shared.runningApplications.filter {
                guard !$0.isTerminated, let path = $0.executableURL?.path else { return false }
                return isGame(path)
            }
            guard games.count == 1, let single = games.first else {
                throw ProbeError("Show one windowed WoW client on the virtual screen.")
            }
            app = single
        }
        return try readWindow(of: app, windowID: windowID, requireOnScreen: true)
    }

    static func readWindow(of app: NSRunningApplication, windowID: CGWindowID? = nil,
                           requireOnScreen: Bool = true, byID: Bool = false,
                           stage: (CaptureCheck.Phase) -> Void = { _ in }) throws -> GameWindow {
        let options: CGWindowListOption = windowID == nil ? [.optionOnScreenOnly, .excludeDesktopElements] : .optionIncludingWindow
        stage(.application)
        guard let launch = app.launchDate, let bundle = app.bundleURL,
              !app.isTerminated, (!requireOnScreen || !app.isHidden)
        else { throw ProbeError("Show one windowed WoW client on the virtual screen.") }
        stage(.windowInfo)
        let info: CFArray?
        #if DEBUG
        if byID, let windowID, windowID != kCGNullWindowID {
            // Quartz consumes unboxed window IDs, not NSNumber objects.
            // No callbacks may retain or dereference the integer as an object.
            var value: UnsafeRawPointer? = UnsafeRawPointer(bitPattern: UInt(windowID))
            guard let ids = CFArrayCreate(nil, &value, 1, nil) else {
                throw ProbeError("Cannot create the window ID list.")
            }
            info = CGWindowListCreateDescriptionFromArray(ids)
        } else {
            info = CGWindowListCopyWindowInfo(options, windowID ?? kCGNullWindowID)
        }
        #else
        info = CGWindowListCopyWindowInfo(options, windowID ?? kCGNullWindowID)
        #endif
        stage(.windowMatch)
        guard let info else { throw ProbeError("Show one windowed WoW client on the virtual screen.") }
        if let windowID {
            // The known-window path needs just these fields. Avoid bridging
            // every WindowServer dictionary and its values to Swift on each read.
            let pid = app.processIdentifier
            for case let entry as NSDictionary in (info as NSArray) {
                guard (entry[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid,
                      (entry[kCGWindowNumber as String] as? NSNumber)?.uint32Value == windowID,
                      (entry[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                      !requireOnScreen || (entry[kCGWindowIsOnscreen as String] as? NSNumber)?.boolValue != false,
                      let bounds = entry[kCGWindowBounds as String] as? NSDictionary,
                      let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary)
                else { continue }
                return GameWindow(pid: pid, id: windowID, launched: launch, frame: rect, bundle: bundle)
            }
            throw ProbeError("Cannot identify the confirmed visible game window (PID \(pid), windowID \(windowID)).")
        }
        guard let entries = info as? [[String:Any]]
        else { throw ProbeError("Show one windowed WoW client on the virtual screen.") }
        let matches = entries.filter {
            guard ($0[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == app.processIdentifier,
                  ($0[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  ($0[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1 > 0,
                  let bounds = $0[kCGWindowBounds as String] as? [String:Any],
                  let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary),
                  rect.width >= 64, rect.height >= 64 else { return false }
            return true
        }
        guard matches.count == 1, let entry = matches.first,
              let number = entry[kCGWindowNumber as String] as? NSNumber,
              let bounds = entry[kCGWindowBounds as String] as? [String:Any],
              let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary)
        else { throw ProbeError("Cannot identify a unique visible game window (PID \(app.processIdentifier), matches=\(matches.count)).") }
        return GameWindow(pid: app.processIdentifier, id: number.uint32Value, launched: launch, frame: rect, bundle: bundle)
    }

    func sameIdentity(_ other: GameWindow) -> Bool {
        pid == other.pid && id == other.id && launched == other.launched && bundle == other.bundle
    }
}

/// Immutable inputs only. The worker has no access to gesture state, the
/// projector, or the live digest. Input still uses synchronous validation.
public struct CaptureCheck: Sendable {
    let window: GameWindow
    let display: CGDirectDisplayID
    let bounds: CGRect
    let url: URL
    let digest: String
    let isGame: @Sendable (String) -> Bool

    public struct Durations: Sendable {
        public let process, window, display, layout: TimeInterval
    }

    public enum Phase: String, Sendable {
        case process, application, windowInfo, windowMatch, display, layout, layoutRead, layoutDigest, layoutClose
    }

    public func read(byID: Bool = false, stage: (Phase) -> Void = { _ in }) throws -> Durations {
        stage(.process)
        let clock = ProcessInfo.processInfo
        let start = clock.systemUptime
        guard let app = NSRunningApplication(processIdentifier: window.pid),
              !app.isTerminated, let path = app.executableURL?.path, isGame(path)
        else { throw ProbeError("Show the selected WoW client on the virtual screen.") }
        return try read(app: app, start: start, byID: byID, stage: stage)
    }

    #if DEBUG
    // The paired runner control uses the original workspace enumeration.
    @MainActor public func readSynchronously() throws -> Durations {
        let start = ProcessInfo.processInfo.systemUptime
        guard let app = NSWorkspace.shared.runningApplications.first(where: {
            !$0.isTerminated && $0.processIdentifier == window.pid &&
            ($0.executableURL?.path).map(isGame) == true
        }) else { throw ProbeError("Show the selected WoW client on the virtual screen.") }
        return try read(app: app, start: start)
    }
    #endif

    private func read(app: NSRunningApplication, start: TimeInterval, byID: Bool = false,
                      stage: (Phase) -> Void = { _ in }) throws -> Durations {
        let clock = ProcessInfo.processInfo
        let found = clock.systemUptime
        let now = try GameWindow.readWindow(of: app, windowID: window.id, requireOnScreen: true, byID: byID, stage: stage)
        guard window.sameIdentity(now), window.frame == now.frame else {
            throw ProbeError("The confirmed game window changed. Check it before projecting again.")
        }
        let measured = clock.systemUptime
        stage(.display)
        guard CGDisplayIsActive(display) != 0, CGDisplayIsInMirrorSet(display) == 0,
              CGDisplayBounds(display) == bounds
        else { throw ProbeError("The source display changed. Check the layout before projecting again.") }
        let checked = clock.systemUptime
        _ = try layoutData(url, digest: digest, stage: stage)
        return Durations(process: found - start, window: measured - found,
                         display: checked - measured, layout: clock.systemUptime - checked)
    }
}

final class GameTarget {
    static let syntheticEventTag: Int64 = 0x4F464648
    let window: GameWindow, geometry: SourceGeometry
    let display: CGDirectDisplayID, displayFrame: CGRect, layoutURL: URL
    private(set) var digest: String

    func updateDigest(_ newDigest: String) {
        digest = newDigest
    }

    private let isGame: @Sendable (String) -> Bool

    init(digest: String, isGame: @escaping @Sendable (String) -> Bool, requestInput: Bool = true,
         pid: pid_t? = nil, windowID: CGWindowID? = nil) throws {
        self.isGame = isGame
        guard !requestInput || CGPreflightPostEventAccess() || CGRequestPostEventAccess() else {
            throw ProbeError("Allow the input helper in macOS Accessibility settings, then reconnect.")
        }
        let game = try GameWindow.find(isGame: isGame, pid: pid, windowID: windowID)
        window = game
        var folder = game.bundle.deletingLastPathComponent()
        var url = folder.appendingPathComponent("Interface/AddOns/Offhand/Core/CompanionTopology.lua")
        for _ in 0..<3 {
            if FileManager.default.fileExists(atPath: folder.appendingPathComponent("Interface/AddOns").path) ||
               folder.lastPathComponent.hasPrefix("_") { break }
            folder.deleteLastPathComponent()
            url = folder.appendingPathComponent("Interface/AddOns/Offhand/Core/CompanionTopology.lua")
        }
        layoutURL = url
        self.digest = digest
        let text = String(decoding: try layoutData(url, digest: digest), as: UTF8.self).replacingOccurrences(of: "\r\n", with: "\n")
        let sizes = try fields(#"^  physicalWidth = (\d+), physicalHeight = (\d+),$"#, in: text).compactMap(Int.init)
        let rect = try fields(#"^  workspace = \{ x = (\d+), y = (\d+), width = (\d+), height = (\d+) \},$"#, in: text).compactMap(Int.init)
        let devices = try fields(#"^  selectedDevices = \{ "MacDisplay(\d+)" \},$"#, in: text)
        guard let d = devices.first.flatMap(UInt32.init), d != 0, CGDisplayIsActive(d) != 0, CGDisplayIsInMirrorSet(d) == 0,
              sizes.count == 2, sizes.allSatisfy({ (1...16384).contains($0) }),
              rect.count == 4, rect.allSatisfy({ (0...16384).contains($0) }),
              rect[2] > 0, rect[3] > 0, rect[0]+rect[2] <= sizes[0], rect[1]+rect[3] <= sizes[1]
        else { throw ProbeError("Use one active extended source display and a valid workspace.") }
        display = d
        displayFrame = CGDisplayBounds(d)
        guard displayFrame.contains(game.frame), let scale = Self.scale(of: d) else {
            throw ProbeError("Place the whole game window on the selected source display.")
        }
        let bar = game.frame.height * scale - Double(sizes[1])
        let normal = NSWindow.frameRect(forContentRect: CGRect(x: 0, y: 0, width: 100, height: 100), styleMask: .titled).height - 100
        let compat = min(normal, 28.0)
        guard abs(game.frame.width * scale - Double(sizes[0])) < 1, bar >= 0,
              bar < 1 || abs(bar - normal * scale) < 1 || abs(bar - compat * scale) < 1 else {
            throw ProbeError("The game frame, backing scale or title bar disagrees with the kept layout.")
        }
        geometry = SourceGeometry(width: sizes[0], height: sizes[1],
            workspace: WorkspacePixels(x: rect[0], y: rect[1], width: rect[2], height: rect[3]),
            left: game.frame.minX, top: game.frame.minY, scale: scale, titlePixels: bar)
    }

    static func scale(of id: CGDirectDisplayID) -> Double? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        guard let screen = NSScreen.screens.first(where: {
            ($0.deviceDescription[key] as? NSNumber)?.uint32Value == id
        }) else { return nil }
        return Double(screen.backingScaleFactor)
    }

    func validate() throws {
        guard CGPreflightPostEventAccess() else { throw ProbeError("Accessibility permission changed.") }
        try validateCapture()
    }

    var captureCheck: CaptureCheck {
        CaptureCheck(window: window, display: display, bounds: displayFrame, url: layoutURL,
                     digest: digest, isGame: isGame)
    }

    func validateCapture() throws {
        let now = try GameWindow.find(isGame: isGame, pid: window.pid, windowID: window.id)
        guard window.sameIdentity(now), window.frame == now.frame, CGDisplayIsActive(display) != 0,
              CGDisplayIsInMirrorSet(display) == 0, CGDisplayBounds(display) == displayFrame,
              Self.scale(of: display) == geometry.scale
        else { throw ProbeError("The game window, source display or input permission changed.") }
        _ = try layoutData(layoutURL, digest: digest)
    }

    func post(_ phase: ButtonPhase, _ point: CGPoint, _ last: CGPoint?, _ number: Int64) throws {
        let kind: CGEventType
        switch phase { case .down: kind = .leftMouseDown; case .drag: kind = .leftMouseDragged; case .up: kind = .leftMouseUp }
        guard let event = CGEvent(mouseEventSource: nil, mouseType: kind, mouseCursorPosition: point, mouseButton: .left)
        else { throw ProbeError("macOS could not create the mouse event.") }
        event.flags = []
        event.setIntegerValueField(.mouseEventWindowUnderMousePointer, value: Int64(window.id))
        event.setIntegerValueField(.mouseEventWindowUnderMousePointerThatCanHandleThisEvent, value: Int64(window.id))
        event.setIntegerValueField(.mouseEventNumber, value: number)
        event.setIntegerValueField(.mouseEventClickState, value: 1)
        if let last {
            event.setIntegerValueField(.mouseEventDeltaX, value: Int64((point.x-last.x).rounded()))
            event.setIntegerValueField(.mouseEventDeltaY, value: Int64((point.y-last.y).rounded()))
        }
        event.postToPid(window.pid)
    }

    func release(_ point: CGPoint, _ number: Int64) {
        // Balance a held press only while the same game window still exists.
        guard let app = NSRunningApplication(processIdentifier: window.pid),
              let now = try? GameWindow.readWindow(of: app, windowID: window.id, requireOnScreen: false),
              window.sameIdentity(now),
              CGPreflightPostEventAccess() else { return }
        let x = min(max(0.5, point.x - window.frame.minX), max(0.5, now.frame.width - 0.5))
        let y = min(max(0.5, point.y - window.frame.minY), max(0.5, now.frame.height - 0.5))
        try? post(.up, CGPoint(x: now.frame.minX + x, y: now.frame.minY + y), nil, number)
    }

    private func activateGameIfNeeded() {
        guard let app = NSRunningApplication(processIdentifier: window.pid), !app.isActive else { return }
        if #available(macOS 14.0, *) { NSApp?.yieldActivation(to: app) }
        app.activate(options: [])
    }

    private func projectionSource() -> CGEventSource? {
        let source = CGEventSource(stateID: .hidSystemState)
        source?.localEventsSuppressionInterval = 0
        return source
    }

    func postProjectionMouse(button: MouseButton, phase: ButtonPhase, point: CGPoint, last: CGPoint?,
                             number: Int64, modifiers: CGEventFlags, forbiddenFrames: [CGRect],
                             returnCursor: CGPoint? = nil) throws {
        guard !forbiddenFrames.contains(where: { $0.contains(point) }) else {
            throw ProbeError("Move the projection window off the WoW source display before enabling input.")
        }
        activateGameIfNeeded()
        let savedCursor = returnCursor ?? CGEvent(source: nil)?.location
        let source = projectionSource()
        if phase == .down,
           let moveEvent = CGEvent(mouseEventSource: source, mouseType: .mouseMoved,
                                   mouseCursorPosition: point, mouseButton: .left) {
            moveEvent.flags = modifiers
            moveEvent.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            moveEvent.post(tap: .cghidEventTap)
        }
        let event = try Self.projectionMouseEvent(source: source, button: button, phase: phase, point: point,
                                                  last: last, number: number, modifiers: modifiers)
        event.post(tap: .cghidEventTap)
        if let savedCursor, !displayFrame.contains(savedCursor) { _ = CGWarpMouseCursorPosition(savedCursor) }
    }

    static func projectionMouseEvent(source: CGEventSource?, button: MouseButton, phase: ButtonPhase,
                                     point: CGPoint, last: CGPoint?, number: Int64, modifiers: CGEventFlags) throws -> CGEvent {
        let kind: CGEventType
        let cgButton: CGMouseButton
        switch (button, phase) {
        case (.left, .down): kind = .leftMouseDown; cgButton = .left
        case (.left, .drag): kind = .leftMouseDragged; cgButton = .left
        case (.left, .up): kind = .leftMouseUp; cgButton = .left
        case (.right, .down): kind = .rightMouseDown; cgButton = .right
        case (.right, .drag): kind = .rightMouseDragged; cgButton = .right
        case (.right, .up): kind = .rightMouseUp; cgButton = .right
        }
        guard let event = CGEvent(mouseEventSource: source, mouseType: kind,
                                  mouseCursorPosition: point, mouseButton: cgButton)
        else { throw ProbeError("macOS could not create the mouse event.") }
        event.flags = modifiers
        event.setIntegerValueField(.mouseEventNumber, value: number)
        event.setIntegerValueField(.mouseEventClickState, value: 1)
        event.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
        if let last {
            event.setIntegerValueField(.mouseEventDeltaX, value: Int64((point.x - last.x).rounded()))
            event.setIntegerValueField(.mouseEventDeltaY, value: Int64((point.y - last.y).rounded()))
        }
        return event
    }

    func postProjectionScroll(point: CGPoint, deltaY: Int32, deltaX: Int32,
                              modifiers: CGEventFlags, forbiddenFrames: [CGRect],
                              returnCursor: CGPoint? = nil) throws {
        guard !forbiddenFrames.contains(where: { $0.contains(point) }) else {
            throw ProbeError("Move the projection window off the WoW source display before enabling input.")
        }
        activateGameIfNeeded()
        let savedCursor = returnCursor ?? CGEvent(source: nil)?.location
        let source = projectionSource()
        if let moveEvent = CGEvent(mouseEventSource: source, mouseType: .mouseMoved,
                                   mouseCursorPosition: point, mouseButton: .left) {
            moveEvent.flags = modifiers
            moveEvent.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            moveEvent.post(tap: .cghidEventTap)
        }
        let scroll = try Self.projectionScrollEvent(source: source, point: point, deltaY: deltaY, deltaX: deltaX,
                                                    modifiers: modifiers)
        scroll.post(tap: .cghidEventTap)
        if let savedCursor, !displayFrame.contains(savedCursor) { _ = CGWarpMouseCursorPosition(savedCursor) }
    }

    static func projectionScrollEvent(source: CGEventSource?, point: CGPoint, deltaY: Int32, deltaX: Int32,
                                      modifiers: CGEventFlags) throws -> CGEvent {
        guard let scroll = CGEvent(scrollWheelEvent2Source: source, units: .line, wheelCount: 2,
                                   wheel1: deltaY, wheel2: deltaX, wheel3: 0)
        else { throw ProbeError("macOS could not create the scroll event.") }
        scroll.location = point
        scroll.flags = modifiers
        scroll.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
        return scroll
    }

    func releaseProjection(button: MouseButton, point: CGPoint, number: Int64, forbiddenFrames: [CGRect]) {
        guard let app = NSRunningApplication(processIdentifier: window.pid),
              let now = try? GameWindow.readWindow(of: app, windowID: window.id, requireOnScreen: false),
              window.sameIdentity(now),
              CGPreflightPostEventAccess() else { return }
        let x = min(max(0.5, point.x - window.frame.minX), max(0.5, now.frame.width - 0.5))
        let y = min(max(0.5, point.y - window.frame.minY), max(0.5, now.frame.height - 0.5))
        try? postProjectionMouse(button: button, phase: .up, point: CGPoint(x: now.frame.minX + x, y: now.frame.minY + y),
                                 last: nil, number: number, modifiers: [], forbiddenFrames: forbiddenFrames)
    }
}
