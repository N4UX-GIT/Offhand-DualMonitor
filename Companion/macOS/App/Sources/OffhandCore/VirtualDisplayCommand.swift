import Foundation
#if canImport(Darwin)
import Darwin
#endif

/// Run the provider's CLI executable with literal arguments. Call from a worker queue.
public enum VirtualDisplayCommand {
    public static func run(executable: URL, arguments: [String], timeout: TimeInterval = 8) throws -> String {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false,
                                               attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: folder) }
        let output = folder.appendingPathComponent("response")
        let errorOutput = folder.appendingPathComponent("error")
        try Data().write(to: output)
        try Data().write(to: errorOutput)
        let handle = try FileHandle(forUpdating: output)
        let errorHandle = try FileHandle(forUpdating: errorOutput)
        defer {
            try? handle.close()
            try? errorHandle.close()
        }
        let task = Process()
        task.executableURL = executable
        task.arguments = arguments
        task.standardOutput = handle
        task.standardError = errorHandle
        task.standardInput = FileHandle.nullDevice
        let done = DispatchSemaphore(value: 0)
        task.terminationHandler = { _ in done.signal() }
        try task.run()
        if done.wait(timeout: .now() + timeout) == .timedOut {
            if task.isRunning { task.terminate() }
            #if canImport(Darwin)
            if done.wait(timeout: .now() + 1) == .timedOut, task.isRunning {
                _ = Darwin.kill(task.processIdentifier, SIGKILL)
            }
            #endif
            throw SourceDisplayError("BetterDisplay timed out. Check the running provider and retry.")
        }
        guard task.terminationStatus == 0 else {
            func readSnippet(_ file: FileHandle) -> String {
                try? file.seek(toOffset: 0)
                guard let maybeData = try? file.read(upToCount: 4096),
                      let data = maybeData,
                      let text = String(data: data, encoding: .utf8) else { return "" }
                return text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            }
            let errText = readSnippet(errorHandle)
            let detail = errText.isEmpty ? readSnippet(handle) : errText
            let suffix = detail.isEmpty ? "" : " Details: \(String(detail.prefix(140)))"
            throw SourceDisplayError("BetterDisplay rejected the \(arguments.first ?? "display") command (exit \(task.terminationStatus)). Check its CLI access and virtual-screen support." + suffix)
        }
        try handle.seek(toOffset: 0)
        let data = try handle.read(upToCount: 1_048_577) ?? Data()
        guard data.count <= 1_048_576, let text = String(data: data, encoding: .utf8) else {
            throw SourceDisplayError("BetterDisplay returned an unreadable response.")
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
