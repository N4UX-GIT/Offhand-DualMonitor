import AppKit
import OffhandCore
import XCTest
@testable import OffhandCompanion
@testable import WorkspaceProjection

/// Deliver the production Quartz events synchronously to the fixture view. The
/// runner never posts them to the system or requests Accessibility permission.
final class FixtureDestination: ProjectionDestination {
    let window: GameWindow
    let geometry: SourceGeometry
    let displayFrame: CGRect
    private let receive: (CGEvent) throws -> Void

    @MainActor init(window: NSWindow, plan: SpanPlan, receive: @escaping (CGEvent) throws -> Void) {
        let f = window.frame
        let frame = CGRect(x: f.minX, y: Screens.primaryHeight - f.maxY, width: f.width, height: f.height)
        self.window = GameWindow(pid: ProcessInfo.processInfo.processIdentifier, id: CGWindowID(window.windowNumber),
                                 launched: Date(), frame: frame, bundle: Bundle.main.bundleURL)
        displayFrame = CGDisplayBounds(plan.mainhand.id)
        let rect = plan.workspaceRect
        geometry = SourceGeometry(width: plan.physicalWidth, height: plan.physicalHeight,
                                  workspace: WorkspacePixels(x: rect.x, y: rect.y, width: rect.width, height: rect.height),
                                  left: frame.minX, top: frame.minY, scale: plan.scale, titlePixels: plan.titleBar)
        self.receive = receive
    }

    func updateDigest(_ digest: String) { XCTFail("Unexpected fixture layout replacement") }
    func authorizeInput() throws { try validate() }
    func validateCapture() throws { try validate() }
    func validate() throws {
        guard window.pid == ProcessInfo.processInfo.processIdentifier, displayFrame.contains(window.frame) else {
            throw ProjectionError("The fixture must remain on the source display.")
        }
    }

    func postProjectionMouse(button: MouseButton, phase: ButtonPhase, point: CGPoint, last: CGPoint?,
                             number: Int64, modifiers: CGEventFlags, forbiddenFrames: [CGRect],
                             returnCursor: CGPoint?) throws {
        XCTAssertFalse(forbiddenFrames.contains { $0.contains(point) })
        try receive(GameTarget.projectionMouseEvent(source: nil, button: button, phase: phase, point: point,
                                                    last: last, number: number, modifiers: modifiers))
    }

    func postProjectionScroll(point: CGPoint, deltaY: Int32, deltaX: Int32, modifiers: CGEventFlags,
                              forbiddenFrames: [CGRect], returnCursor: CGPoint?) throws {
        XCTAssertFalse(forbiddenFrames.contains { $0.contains(point) })
        try receive(GameTarget.projectionScrollEvent(source: nil, point: point, deltaY: deltaY, deltaX: deltaX,
                                                     modifiers: modifiers))
    }

    func releaseProjection(button: MouseButton, point: CGPoint, number: Int64, forbiddenFrames: [CGRect]) {
        XCTAssertNoThrow(try postProjectionMouse(button: button, phase: .up, point: point, last: nil, number: number,
                                                 modifiers: [], forbiddenFrames: forbiddenFrames, returnCursor: nil))
    }
}

extension NativeGameFixture {
    func verifyProjectionInput(projector: WorkspaceProjector, pattern: GamePattern, width: Int) throws {
        XCTAssertTrue(projector.ready, projector.diagnosticDetail)
        let source = window.frame
        for role in ["Mainhand", "Workspace"] {
            let panel = try XCTUnwrap(NSApp.windows.first { $0.isVisible && $0.title == "Offhand Â· " + role })
            let view = try XCTUnwrap(panel.contentView)
            view.layoutSubtreeIfNeeded()
            let bridge = try XCTUnwrap(projector.projectionTargets().first { $0.role == role })
            let origin = role == "Mainhand" ? width / 2 : 0
            let regionWidth = role == "Mainhand" ? width - origin : width / 2
            let image = bridge.imageRect
            XCTAssertEqual(bridge.sourceRect, CGRect(x: source.minX + CGFloat(origin),
                y: Screens.primaryHeight - source.maxY + 28, width: CGFloat(regionWidth), height: 1080))
            // Pixel centers exercise both sides of the seam and the outermost canvas columns.
            func sample(_ x: Int, _ y: Int) throws -> (local: CGPoint, expected: CGPoint) {
                let screen = CGPoint(x: image.minX + (CGFloat(x) + 0.5) * image.width / CGFloat(regionWidth),
                                     y: image.maxY - (CGFloat(y) + 0.5) * image.height / 1080)
                let expected = CGPoint(x: source.minX + CGFloat(origin + x) + 0.5,
                                       y: Screens.primaryHeight - source.minY - CGFloat(y) - 0.5)
                let mapped = try XCTUnwrap(bridge.mapping(at: screen))
                XCTAssertEqual(mapped.source.x, expected.x, accuracy: 0.001)
                XCTAssertEqual(mapped.source.y, expected.y, accuracy: 0.001)
                let local = panel.convertPoint(fromScreen: CGPoint(x: screen.x, y: Screens.primaryHeight - screen.y))
                return (local, expected)
            }
            func mouse(_ type: NSEvent.EventType, _ point: CGPoint) throws {
                let event = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [.shift],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                    context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
                switch type {
                case .leftMouseDown: view.mouseDown(with: event)
                case .leftMouseDragged: view.mouseDragged(with: event)
                case .leftMouseUp: view.mouseUp(with: event)
                case .rightMouseDown: view.rightMouseDown(with: event)
                case .rightMouseUp: view.rightMouseUp(with: event)
                default: XCTFail("Unexpected fixture mouse event")
                }
            }
            func scroll(_ point: CGPoint, _ dy: Int32, _ dx: Int32) throws {
                let wheel = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2,
                                                  wheel1: dy, wheel2: dx, wheel3: 0))
                // Unposted wheel events have no window. Supply the desired local point
                // in their global, top-left coordinate system.
                wheel.location = CGPoint(x: point.x, y: Screens.primaryHeight - point.y)
                let event = try XCTUnwrap(NSEvent(cgEvent: wheel))
                XCTAssertEqual(event.locationInWindow.x, point.x, accuracy: 0.01)
                XCTAssertEqual(event.locationInWindow.y, point.y, accuracy: 0.01)
                view.scrollWheel(with: event)
            }

            let first = try sample(0, 37)
            let last = try sample(regionWidth - 1, 1042)
            let middle = try sample(regionWidth / 2, 504)
            let start = pattern.events.count
            try mouse(.leftMouseDown, first.local)
            XCTAssertEqual(pattern.events.count, start, "Input starts disabled")
            projector.toggleInput()
            XCTAssertTrue(projector.inputEnabled, projector.diagnosticDetail)
            try mouse(.leftMouseDown, first.local)
            try mouse(.leftMouseUp, first.local)
            try mouse(.rightMouseDown, last.local)
            try mouse(.rightMouseUp, last.local)
            try mouse(.leftMouseDown, first.local)
            try mouse(.leftMouseDragged, middle.local)
            try scroll(middle.local, 1, 0)
            try mouse(.leftMouseDragged, last.local)
            try mouse(.leftMouseUp, last.local)
            try scroll(middle.local, 2, -1)
            try scroll(first.local, -3, 1)
            try mouse(.leftMouseDown, middle.local)
            try mouse(.leftMouseDragged, first.local)
            projector.disarm()
            try mouse(.leftMouseUp, first.local)
            try scroll(first.local, 1, 0)

            let events = Array(pattern.events.dropFirst(start))
            let types: [CGEventType] = [.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
                .leftMouseDown, .leftMouseDragged, .leftMouseDragged, .leftMouseUp, .scrollWheel, .scrollWheel,
                .leftMouseDown, .leftMouseDragged, .leftMouseUp]
            XCTAssertEqual(events.map(\.type), types, projector.diagnosticDetail)
            guard events.count == types.count else { continue }
            let expected = [first, first, last, last, first, middle, last, last, middle, first, middle, first, first]
            for (event, point) in zip(events, expected) {
                XCTAssertEqual(event.location.x, point.expected.x, accuracy: 0.01, "\(role) \(event.type)")
                XCTAssertEqual(event.location.y, point.expected.y, accuracy: 0.01, "\(role) \(event.type)")
            }
            XCTAssertTrue(events[0].flags.contains(.maskShift))
            XCTAssertEqual(events[5].getIntegerValueField(.mouseEventDeltaX), Int64(regionWidth / 2))
            XCTAssertEqual(events[5].getIntegerValueField(.mouseEventDeltaY), -467)
            XCTAssertEqual(events[4].getIntegerValueField(.mouseEventNumber), events[7].getIntegerValueField(.mouseEventNumber))
            XCTAssertEqual(events[10].getIntegerValueField(.mouseEventNumber), events[12].getIntegerValueField(.mouseEventNumber))
            XCTAssertEqual(events[8].getIntegerValueField(.scrollWheelEventDeltaAxis1), 2)
            XCTAssertEqual(events[8].getIntegerValueField(.scrollWheelEventDeltaAxis2), -1)
            XCTAssertEqual(events[9].getIntegerValueField(.scrollWheelEventDeltaAxis1), -3)
            XCTAssertEqual(events[9].getIntegerValueField(.scrollWheelEventDeltaAxis2), 1)
            print("INPUT-PROBE \(role) width=\(width) x=\(origin)...\(origin + regionWidth - 1) received=\(events.count) clicks, drag, scroll, cancel")
        }
    }
}
