import Foundation

/// Configuration can only select a mode once WindowServer lists this display online.
public struct NativeDisplayConfirmation {
    public private(set) var polls = 0
    public private(set) var sawOnline = false

    public init() {}

    public mutating func wait(ready: () -> Bool, online: () -> Bool, configure: () -> Void,
                              uptime: () -> TimeInterval, pause: () -> Void) -> Bool {
        polls = 0
        sawOnline = false
        let deadline = uptime() + 8
        while polls < 16 {
            polls += 1
            if ready() { return true }
            if online() {
                let firstOnline = !sawOnline
                sawOnline = true
                if firstOnline || polls == 4 || polls == 7 {
                    configure()
                    if ready() { return true }
                }
            }
            if polls == 16 || uptime() >= deadline { break }
            pause()
        }
        return false
    }
}
