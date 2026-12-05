import Foundation

/// A bare WoW executable may be running before it registers with AppKit or owns a visible window.
public enum MacWoWProcesses {
    private enum InventoryError: LocalizedError {
        case unreadable
        var errorDescription: String? { "The running WoW processes could not be checked. Try again after exiting the game." }
    }

    private static let games: Set<String> = [
        "wow", "wowb", "wowt", "wowf", "wowforever", "wowclassic", "wowclassicera", "wowclassict", "wowclassicb",
        "world of warcraft", "world of warcraft beta", "world of warcraft test", "world of warcraft public test",
        "world of warcraft ptr", "world of warcraft classic", "world of warcraft classic era",
        "world of warcraft classic beta", "world of warcraft classic ptr", "world of warcraft forever",
        "world of warcraft anniversary"
    ]

    public static func isGameExecutable(_ path: String) -> Bool {
        var name = (path as NSString).lastPathComponent.lowercased()
        if name.hasSuffix(".exe") { name.removeLast(4) }
        if name.hasSuffix("-64") { name.removeLast(3) }
        return games.contains(name)
    }

    /// Read executable names only. Other applications' arguments are unnecessary for this check.
    public static func runningPIDs() throws -> Set<Int32> {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/ps")
        task.arguments = ["-axww", "-o", "pid=", "-o", "comm="]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do { try task.run() } catch { throw InventoryError.unreadable }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard task.terminationStatus == 0, let contents = String(data: data, encoding: .utf8) else {
            throw InventoryError.unreadable
        }
        let lines = contents.split(whereSeparator: \.isNewline)
        guard !lines.isEmpty else { throw InventoryError.unreadable }
        var matches = Set<Int32>()
        for line in lines {
            let fields = line.trimmingCharacters(in: .whitespaces)
                .split(maxSplits: 1, whereSeparator: \.isWhitespace)
            guard fields.count == 2, let pid = Int32(fields[0]) else { throw InventoryError.unreadable }
            let command = fields[1].trimmingCharacters(in: .whitespaces)
            guard !command.isEmpty else { throw InventoryError.unreadable }
            if isGameExecutable(command) { matches.insert(pid) }
        }
        return matches
    }
}
