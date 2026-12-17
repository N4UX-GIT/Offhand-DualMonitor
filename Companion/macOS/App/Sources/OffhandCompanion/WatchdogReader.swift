import Foundation

/// Main actor owns the lifecycle. A worker only sees an immutable read closure.
/// At most one read can be outstanding, even when a layout write invalidates it.
@MainActor
final class WatchdogReader {
    private let queue = DispatchQueue(label: "Offhand.ProjectionValidation", qos: .userInitiated)
    private var generation = 0
    private var ticket = 0
    private(set) var busy = false
    private(set) var skipped = 0

    func invalidate() { generation &+= 1 }

    @discardableResult
    func submit<T: Sendable>(timeout: TimeInterval = 1,
                             read: @escaping @Sendable () throws -> T,
                             completion: @escaping @MainActor @Sendable (Result<T, Error>) -> Void) -> Bool {
        guard !busy else { skipped += 1; return false }
        busy = true
        ticket &+= 1
        let number = ticket
        let version = generation
        let deadline = DispatchTime.now() + timeout
        let finish: @MainActor @Sendable (Result<T, Error>?) -> Void = { [weak self] result in
            guard let self, self.busy, self.ticket == number else { return }
            self.busy = false
            guard version == self.generation else { return }
            guard let result, DispatchTime.now() < deadline else {
                // Late work can never refresh coverage or keep input active.
                completion(.failure(ProjectionError("Checking the projection took too long. Check the WoW window and start projection again.")))
                return
            }
            completion(result)
        }
        queue.async {
            let result = Result { try read() }
            DispatchQueue.main.async { finish(result) }
        }
        DispatchQueue.main.asyncAfter(deadline: deadline) { finish(nil) }
        return true
    }
}
