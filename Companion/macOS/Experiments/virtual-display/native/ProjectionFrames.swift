import Foundation

/// An asynchronous screen grab may complete after Stop or after another projection starts.
public struct ProjectionFrames {
    public private(set) var session: UUID?
    private var started: TimeInterval = 0
    private var lastFrame: TimeInterval?

    public init() {}

    public mutating func begin(at now: TimeInterval) -> UUID {
        let id = UUID()
        session = id
        started = now
        lastFrame = nil
        return id
    }

    public mutating func stop() {
        session = nil
        lastFrame = nil
    }

    public mutating func presented(for id: UUID, at now: TimeInterval) -> Bool {
        guard session == id else { return false }
        lastFrame = now
        return true
    }

    public func allowsInput(at now: TimeInterval) -> Bool {
        guard let lastFrame else { return false }
        return now - lastFrame <= 1
    }

    public func timedOut(at now: TimeInterval) -> Bool {
        guard session != nil else { return false }
        if let lastFrame { return now - lastFrame > 2 }
        return now - started > 15
    }
}
