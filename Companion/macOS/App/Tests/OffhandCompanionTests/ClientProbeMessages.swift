import Foundation

// The test process owns the command file. Replies include only events received
// by the fixture window and the cursor position sampled in its own process.
struct ProbeInput: Codable, Equatable {
    let type: UInt32
    let point: CGPoint
    let vertical: Int32
    let horizontal: Int32
}

struct ProbeCommand: Codable {
    let sequence: Int
    var frame: CGRect?
    var control: Bool = false
    var replay: [ProbeInput] = []
}

struct ProbeReply: Codable {
    let sequence: Int
    let pid: Int32
    let windowID: UInt32
    let frame: CGRect
    let cursor: CGPoint
    let pressedButtons: Int
    let systemEvents: [ProbeInput]
    let systemReceiptTimes: [UInt64]
    let systemLocations: [CGPoint]
    let replayEvents: [ProbeInput]
    let renderer: String
    let submissions: [Double]
    let draws: Int
    let peakDrawGapMS: Int
    let longDrawGaps: Int
}
