import AppKit
import Darwin

extension GameTarget: WorkspaceTarget {
    var pid: Int32 { window.pid }
    var windowID: UInt32 { window.id }
    var displayID: UInt32 { display }
}

func readBytes(_ count: Int) throws -> Data {
    var result = Data()
    while result.count < count {
        var fd = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
        guard poll(&fd, 1, 8000) > 0 else { throw ProbeError("Input connection timed out.") }
        var buffer = [UInt8](repeating: 0, count: count-result.count)
        let n = buffer.withUnsafeMutableBytes { Darwin.read(STDIN_FILENO, $0.baseAddress!, $0.count) }
        guard n > 0 else { throw ProbeError("Input connection closed.") }
        result.append(contentsOf: buffer.prefix(n))
    }
    return result
}

func reply(_ object: [String:Any]) throws {
    let data = try JSONSerialization.data(withJSONObject: object)
    var length = UInt32(data.count).littleEndian
    var packet = withUnsafeBytes(of: &length) { Data($0) }
    packet.append(data)
    try FileHandle.standardOutput.write(contentsOf: packet)
}

func serve() {
    guard CommandLine.arguments.dropFirst().first == "chrome-extension://agigllenddccmjaenhbbblhhmhaiabid/" else { return }
    NSApplication.shared.setActivationPolicy(.prohibited)
    signal(SIGPIPE, SIG_IGN)
    signal(SIGTERM) { _ in _ = Darwin.close(STDIN_FILENO) }
    let session = NativeSession()
    defer { session.end() }
    do {
        while true {
            let header = try readBytes(4)
            let count = header.enumerated().reduce(0) { $0 | Int($1.element) << (8 * $1.offset) }
            guard (1...8192).contains(count) else { throw ProbeError("Invalid message length.") }
            let command = try JSONDecoder().decode(Command.self, from: readBytes(count))
            // Running application properties are refreshed on turns of the main run loop.
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.001))
            let response = try autoreleasepool { try session.receive(command, bind: { try GameTarget(digest: $0, isGame: MacWoWProcesses.isGameExecutable) }) }
            try reply(response)
            if command.op == "end" { return }
        }
    } catch {
        session.end()
        try? reply(["type":"error", "message":error.localizedDescription])
    }
}
serve()
