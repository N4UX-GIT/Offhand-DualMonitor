import Foundation

/// Reads the literal table grammar WoW writes to SavedVariables. Only accepted tokens
/// are emitted, so comments and other Lua statements cannot enter the recovery bridge.
final class SavedVariableTable {
    enum Invalid: Error { case syntax, size }
    static let limit = 16 * 1024 * 1024
    private static let keywords: Set<String> = [
        "and", "break", "do", "else", "elseif", "end", "for", "function", "if", "in",
        "local", "not", "or", "repeat", "return", "then", "until", "while"
    ]

    private enum Token: Equatable { case name(String), literal, symbol(UInt8), end }
    private let bytes: [UInt8]
    private var offset = 0
    private var start = 0
    private var token = Token.end
    private var output = Data()

    init(_ data: Data) throws {
        guard data.count <= Self.limit else { throw Invalid.size }
        guard !data.contains(0), String(data: data, encoding: .utf8) != nil else { throw Invalid.syntax }
        bytes = Array(data)
        if bytes.starts(with: [0xef, 0xbb, 0xbf]) { offset = 3 }
    }

    func assignment(to name: String) throws -> Data {
        try scan()
        try take(.name(name))
        try take(.symbol(61)) // =
        guard token == .symbol(123) else { throw Invalid.syntax }
        try value(depth: 0)
        if token == .symbol(59) { try take() }
        guard token == .end else { throw Invalid.syntax }
        output.append(10)
        return output
    }

    private func value(depth: Int) throws {
        guard depth <= 100 else { throw Invalid.syntax }
        if token == .literal { try take(); return }
        try take(.symbol(123)) // {
        while token != .symbol(125) {
            switch token {
            case .symbol(91): // [literal] = value
                try take()
                guard token == .literal, !bytes[start..<offset].elementsEqual("nil".utf8) else { throw Invalid.syntax }
                try take()
                try take(.symbol(93))
                try take(.symbol(61))
            case .name(let key):
                guard !Self.keywords.contains(key) else { throw Invalid.syntax }
                try take()
                try take(.symbol(61))
            default: break // implicit array element
            }
            try value(depth: depth + 1)
            if token == .symbol(44) || token == .symbol(59) { try take() }
            else if token != .symbol(125) { throw Invalid.syntax }
        }
        try take()
    }

    private func take(_ expected: Token? = nil) throws {
        guard token != .end, expected == nil || token == expected else { throw Invalid.syntax }
        guard output.count + (offset - start) + 2 <= Self.limit else { throw Invalid.size }
        if !output.isEmpty { output.append(32) }
        output.append(contentsOf: bytes[start..<offset])
        try scan()
    }

    // Zero is an unambiguous end marker because inputs containing NUL are rejected.
    private func peek(_ ahead: Int = 0) -> UInt8 {
        offset + ahead < bytes.count ? bytes[offset + ahead] : 0
    }
    private func digit(_ b: UInt8) -> Bool { (48...57).contains(b) }
    private func letter(_ b: UInt8) -> Bool { (65...90).contains(b) || (97...122).contains(b) || b == 95 }
    private func hex(_ b: UInt8) -> Bool { digit(b) || (65...70).contains(b) || (97...102).contains(b) }

    private func scan() throws {
        while true {
            while (9...13).contains(peek()) || peek() == 32 { offset += 1 }
            guard peek() == 45, peek(1) == 45 else { break }
            offset += 2
            if peek() == 91 && (peek(1) == 91 || peek(1) == 61) { throw Invalid.syntax }
            while peek() != 0 && peek() != 10 && peek() != 13 { offset += 1 }
        }
        start = offset
        let b = peek()
        switch b {
        case 0: token = .end
        case 34, 39:
            try quoted(b)
            token = .literal
        case 45, 46, 48...57:
            try number()
            token = .literal
        case 65...90, 95, 97...122:
            repeat { offset += 1 } while letter(peek()) || digit(peek())
            let word = String(decoding: bytes[start..<offset], as: UTF8.self)
            token = (word == "true" || word == "false" || word == "nil") ? .literal : .name(word)
        case 44, 59, 61, 91, 93, 123, 125:
            offset += 1
            token = .symbol(b)
        default: throw Invalid.syntax
        }
    }

    private func quoted(_ quote: UInt8) throws {
        offset += 1
        while peek() != quote {
            let b = peek()
            guard b != 0, b != 10, b != 13 else { throw Invalid.syntax }
            offset += 1
            if b == 92 {
                guard peek() != 0 else { throw Invalid.syntax }
                if digit(peek()) {
                    var n = 0
                    for _ in 0..<3 where digit(peek()) { n = n * 10 + Int(peek() - 48); offset += 1 }
                    guard n <= 255 else { throw Invalid.syntax }
                } else {
                    guard [10, 13, 34, 39, 92, 97, 98, 102, 110, 114, 116, 118].contains(peek()) else {
                        throw Invalid.syntax
                    }
                    if peek() == 13 && peek(1) == 10 { offset += 1 }
                    offset += 1
                }
            }
        }
        offset += 1
    }

    private func number() throws {
        if peek() == 45 { offset += 1 }
        if peek() == 48 && (peek(1) == 120 || peek(1) == 88) {
            offset += 2
            guard hex(peek()) else { throw Invalid.syntax }
            while hex(peek()) { offset += 1 }
            return
        }
        let hasInteger = digit(peek())
        while digit(peek()) { offset += 1 }
        if peek() == 46 {
            offset += 1
            guard hasInteger || digit(peek()) else { throw Invalid.syntax }
            while digit(peek()) { offset += 1 }
        } else if !hasInteger { throw Invalid.syntax }
        if peek() == 69 || peek() == 101 {
            offset += 1
            if peek() == 43 || peek() == 45 { offset += 1 }
            guard digit(peek()) else { throw Invalid.syntax }
            while digit(peek()) { offset += 1 }
        }
    }
}
