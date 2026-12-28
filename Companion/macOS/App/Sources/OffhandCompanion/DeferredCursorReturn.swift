import AppKit

/// A validation timeout tears down the tap even during a native drag. Wait
/// only for the original buttons to be released. Never post a button event.
@MainActor
struct DeferredCursorReturn {
    enum Outcome: String { case waiting, returned, cancelled, expired, failed }

    private let entry: CGPoint
    private let sourceID: CGDirectDisplayID
    private let sourceFrame: CGRect
    private let outputID: CGDirectDisplayID
    private let outputFrame: CGRect
    private let activity: [UInt32]
    private let deadline: DispatchTime
    private var releasedAt: CGPoint?

    // Drag motion belongs to the interrupted gesture. Free movement, scrolling
    // or another press (even an entire click between polls) supersedes it.
    private static func activityCounts() -> [UInt32] {
        [CGEventType.leftMouseDown, .rightMouseDown, .otherMouseDown, .mouseMoved, .scrollWheel].map {
            CGEventSource.counterForEventType(.combinedSessionState, eventType: $0)
        }
    }

    init?(entry: CGPoint, sourceID: CGDirectDisplayID, sourceFrame: CGRect) {
        activity = Self.activityCounts()
        deadline = .now() + 5
        guard !sourceFrame.contains(entry),
              let output = NSScreen.screens.compactMap({
                  ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
              }).first(where: { $0 != sourceID && CGDisplayBounds($0).contains(entry) }) else { return nil }
        self.entry = entry
        self.sourceID = sourceID
        self.sourceFrame = sourceFrame
        outputID = output
        outputFrame = CGDisplayBounds(output)
    }

    private func unchanged(_ id: CGDirectDisplayID, _ frame: CGRect) -> Bool {
        CGDisplayIsActive(id) != 0 && CGDisplayIsInMirrorSet(id) == 0 && CGDisplayBounds(id) == frame
    }

    mutating func poll() -> Outcome {
        guard DispatchTime.now() < deadline else { return .expired }
        guard NSEvent.pressedMouseButtons == 0 else { return releasedAt == nil ? .waiting : .cancelled }
        // A move queued behind button-up can reach WindowServer just after
        // the first zero mask. Require one quiet poll interval within the
        // original deadline before taking the pointer back.
        guard let releasedAt else {
            guard let point = CGEvent(source: nil)?.location, sourceFrame.contains(point),
                  Self.activityCounts() == activity else { return .cancelled }
            self.releasedAt = point
            return .waiting
        }
        // Display queries can stall. Recheck user activity, buttons and time
        // after them, immediately before the only possible warp.
        guard unchanged(sourceID, sourceFrame), unchanged(outputID, outputFrame),
              outputFrame.contains(entry),
              CGEvent(source: nil)?.location == releasedAt,
              Self.activityCounts() == activity, NSEvent.pressedMouseButtons == 0 else { return .cancelled }
        guard DispatchTime.now() < deadline else { return .expired }
        return CGWarpMouseCursorPosition(entry) == .success ? .returned : .failed
    }
}
