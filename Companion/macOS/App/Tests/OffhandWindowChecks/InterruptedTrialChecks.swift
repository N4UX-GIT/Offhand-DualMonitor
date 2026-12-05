import AppKit
import Darwin
import OffhandCore

// The window belongs to the parent and survives SIGKILL of the writer, just as
// the game window survives termination of Companion. IPC only coordinates the
// two processes. All recovery state passes through the real on-disk journal.
private struct TrialFixture: Codable {
    let session: String
    let windowID: UInt32
    let installPath: String
    let display: Display
    let before: ScreenRect
    let target: ScreenRect
}

func runInterruptedTrialWriter(in folder: URL) throws {
    let fixture = try JSONDecoder().decode(TrialFixture.self, from: Data(contentsOf: folder.appendingPathComponent("fixture.json")))
    let journal = try TrialJournal(directory: folder.appendingPathComponent("journal"))
    try journal.begin(InterruptedWindowTrial(session: fixture.session, installPath: fixture.installPath,
                                             windowID: fixture.windowID, displays: [fixture.display],
                                             before: fixture.before, target: fixture.target))
    FileHandle.standardOutput.write(Data("ready\n".utf8))
    precondition(readLine() == "moved", "The host window must reach the target before the writer dies.")
    try journal.recordApplied(fixture.target)
    withExtendedLifetime(journal) { _ = raise(SIGKILL) }
    fatalError("SIGKILL returned to the trial writer.")
}

func verifyInterruptedTrial() throws {
    let application = NSApplication.shared
    application.setActivationPolicy(.accessory)
    application.finishLaunching()
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("OffhandForceQuit-\(UUID())")
    let install = folder.appendingPathComponent("_retail_")
    try FileManager.default.createDirectory(at: install, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }

    guard let primary = NSScreen.screens.first else { fatalError("Missing AppKit screen.") }
    func rect(_ frame: NSRect) -> ScreenRect {
        ScreenRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
    }
    let display = Display(number: 1, id: 1, name: "Hosted screen", frame: rect(primary.frame),
                          scale: primary.backingScaleFactor, isPrimary: true, persistentID: "fixture-screen")
    let window = NSWindow(contentRect: NSRect(x: 50, y: 50, width: 440, height: 260),
                          styleMask: [.titled, .resizable], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.orderFrontRegardless()
    defer { window.close() }
    let before = rect(window.frame).topLeft(primaryHeight: display.frame.height)
    let target = ScreenRect(x: before.x + 15, y: before.y - 18, width: before.width + 40, height: before.height + 16)
    func read() -> ScreenRect? { rect(window.frame).topLeft(primaryHeight: display.frame.height) }
    func set(_ requested: ScreenRect) -> Bool {
        let r = ScreenRect.fromTopLeft(requested, primaryHeight: display.frame.height)
        window.setFrame(NSRect(x: r.x, y: r.y, width: r.width, height: r.height), display: false)
        return read()?.matches(requested) == true
    }
    let client = NSRunningApplication.current
    let session = "\(client.processIdentifier)/\(client.launchDate?.timeIntervalSince1970 ?? 1)"
    // AppKit can return the new frame before WindowServer has ordered the window.
    func observedID(at frame: ScreenRect) -> UInt32 {
        let deadline = Date().addingTimeInterval(4)
        repeat {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            if let id = WindowIdentity.visibleID(ownerPID: client.processIdentifier, frame: frame) { return id }
        } while Date() < deadline
        let entries = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]] ?? []
        let own = entries.filter { ($0[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == client.processIdentifier }
        let frames = own.map { "bounds=\(String(describing: $0[kCGWindowBounds as String])), layer=\(String(describing: $0[kCGWindowLayer as String])), onScreen=\(String(describing: $0[kCGWindowIsOnscreen as String]))" }
        fatalError("WindowServer could not identify fixture frame \(frame). Owned windows: \(frames)")
    }
    let windowID = observedID(at: before)
    let fixture = TrialFixture(session: session, windowID: windowID, installPath: install.path,
                               display: display, before: before, target: target)
    try JSONEncoder().encode(fixture).write(to: folder.appendingPathComponent("fixture.json"), options: .atomic)
    let worker = Process()
    worker.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    worker.arguments = ["--interrupted-trial-writer", folder.path]
    let output = Pipe(), input = Pipe()
    worker.standardOutput = output
    worker.standardInput = input
    try worker.run()
    precondition(output.fileHandleForReading.availableData == Data("ready\n".utf8), "The writer did not prepare the journal.")
    precondition(set(target), "The stand-in window did not take the trial frame.")
    try input.fileHandleForWriting.write(contentsOf: Data("moved\n".utf8))
    worker.waitUntilExit()
    precondition(worker.terminationReason == .uncaughtSignal && worker.terminationStatus == SIGKILL)
    precondition(read()?.matches(target) == true)

    let reopened = try TrialJournal(directory: folder.appendingPathComponent("journal"))
    guard let record = try reopened.pending() else { fatalError("The trial did not survive SIGKILL.") }
    let currentID = observedID(at: target)
    let other = NSWindow(contentRect: NSRect(x: 80, y: 120, width: 240, height: 200),
                         styleMask: [.titled, .resizable], backing: .buffered, defer: false)
    other.isReleasedWhenClosed = false
    other.makeKeyAndOrderFront(nil)
    other.orderFrontRegardless()
    defer { other.close() }
    let otherBefore = other.frame
    func frame(_ w: NSWindow) -> ScreenRect? { rect(w.frame).topLeft(primaryHeight: display.frame.height) }
    _ = observedID(at: rect(other.frame).topLeft(primaryHeight: display.frame.height))
    guard let inventory = WindowIdentity(ownerPID: client.processIdentifier),
          inventory.contains(record.windowID),
          let selected = inventory.matchingWindow(record.windowID, in: [other, window], frame: frame),
          selected === window else {
        fatalError("WindowServer did not identify the recorded window after another window moved to the front.")
    }
    precondition(inventory.matchingWindow(record.windowID, in: [other], frame: frame) == nil,
                 "A temporarily absent AX candidate must not be replaced by another window.")
    precondition(!inventory.contains(kCGNullWindowID))
    let result = record.resolve(session: session, installPath: install.path, windowID: currentID, displays: [display],
                                read: read, set: set)
    precondition(result == .restored && read()?.matches(before) == true, "Failed to restore the surviving window.")
    precondition(other.frame == otherBefore)
    try reopened.clear()
    let remaining = try reopened.pending()
    precondition(remaining == nil)
    print("PASS: SIGKILL of trial writer, journal reopen and verified restoration of a surviving AppKit window.")
}
