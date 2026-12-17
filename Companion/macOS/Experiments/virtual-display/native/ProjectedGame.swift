import AppKit
import CryptoKit

/// The destination owns permission checks and final delivery. Pixel mapping,
/// button sequencing and event construction are shared by all projections.
protocol ProjectionDestination: AnyObject {
    var window: GameWindow { get }
    var geometry: SourceGeometry { get }
    var displayFrame: CGRect { get }
    func updateDigest(_ digest: String)
    func validateCapture() throws
    func authorizeInput() throws
    func validate() throws
    func postProjectionMouse(button: MouseButton, phase: ButtonPhase, point: CGPoint, last: CGPoint?,
                             number: Int64, modifiers: CGEventFlags, forbiddenFrames: [CGRect],
                             returnCursor: CGPoint?) throws
    func postProjectionScroll(point: CGPoint, deltaY: Int32, deltaX: Int32, modifiers: CGEventFlags,
                              forbiddenFrames: [CGRect], returnCursor: CGPoint?) throws
    func releaseProjection(button: MouseButton, point: CGPoint, number: Int64, forbiddenFrames: [CGRect])
}

extension GameTarget: ProjectionDestination {
    func authorizeInput() throws {
        guard CGPreflightPostEventAccess() || CGRequestPostEventAccess() else {
            throw ProbeError("Allow Offhand Companion in Accessibility settings, then enable Projection input again.")
        }
        try validate()
    }
}

/// One live window and one published Companion layout throughout capture and input.
public final class ProjectedGame {
    public static var syntheticEventTag: Int64 { GameTarget.syntheticEventTag }

    private let target: ProjectionDestination
    private var gesture = InputGesture()
    private var activeButton: MouseButton?
    public let mainhand: ProjectionSurface
    public let workspace: ProjectionSurface
    public var windowID: CGWindowID { target.window.id }
    public var pid: pid_t { target.window.pid }
    public var frame: CGRect { target.window.frame }
    public var displayFrame: CGRect { target.displayFrame }
    public var contentQuartzFrame: CGRect {
        let g = target.geometry
        return CGRect(x: g.left,
                      y: g.top + g.titlePixels / g.scale,
                      width: Double(g.width) / g.scale,
                      height: Double(g.height) / g.scale)
    }
    public var scale: Double { target.geometry.scale }
    public var bitmapWidth: Int { target.geometry.width }
    public var bitmapHeight: Int { target.geometry.height + Int(target.geometry.titlePixels.rounded()) }
    public var isDragging: Bool { gesture.last != nil }

    public func updateLayout(contents: Data) {
        let digest = SHA256.hash(data: contents).map { String(format: "%02x", $0) }.joined()
        target.updateDigest(digest)
    }

    public convenience init(contents: Data, layoutURL: URL, pid: pid_t, windowID: CGWindowID, displayID: CGDirectDisplayID,
                width: Int, height: Int, game: CGRect, work: CGRect, isGame: @escaping @Sendable (String) -> Bool) throws {
        let digest = SHA256.hash(data: contents).map { String(format: "%02x", $0) }.joined()
        let t = try GameTarget(digest: digest, isGame: isGame, requestInput: false, pid: pid, windowID: windowID)
        let g = t.geometry
        let r = g.workspace
        let bar = Int(g.titlePixels.rounded())
        guard pid == t.window.pid, windowID == t.window.id, displayID == t.display,
              layoutURL.standardizedFileURL == t.layoutURL.standardizedFileURL,
              width == g.width, height == g.height,
              work == CGRect(x: r.x, y: r.y, width: r.width, height: r.height),
              work.intersection(game).isEmpty, work.width * work.height + game.width * game.height == CGFloat(width * height),
              let main = ProjectionSurface(pixels: game, width: width, height: height, titlePixels: bar),
              let space = ProjectionSurface(pixels: work, width: width, height: height, titlePixels: bar)
        else { throw ProbeError("Keep a single-display layout with one Workspace for the selected WoW window.") }
        self.init(target: t, mainhand: main, workspace: space)
    }

    init(target: ProjectionDestination, mainhand: ProjectionSurface, workspace: ProjectionSurface) {
        self.target = target
        self.mainhand = mainhand
        self.workspace = workspace
    }

    @MainActor public func captureCheck() throws -> CaptureCheck {
        guard let game = target as? GameTarget else { throw ProbeError("No live projection target.") }
        return game.captureCheck
    }

    @MainActor public func validateScreenScale() throws {
        guard let game = target as? GameTarget, GameTarget.scale(of: game.display) == game.geometry.scale
        else { throw ProbeError("The source display scale changed.") }
    }

    public func validateCapture() throws { try target.validateCapture() }

    public func authorizeInput() throws {
        try target.authorizeInput()
    }

    public func send(_ phase: ButtonPhase, button: MouseButton = .left, x: Int, y: Int,
                     modifiers: CGEventFlags = [], forbiddenFrames: [CGRect] = [],
                     returnCursor: CGPoint? = nil) throws {
        try target.validate()
        if phase == .down {
            if activeButton != nil || gesture.last != nil {
                release(forbiddenFrames: forbiddenFrames)
            }
            activeButton = button
        } else {
            guard activeButton == button else { return }
        }
        let point = try target.geometry.canvasPoint(x: x, y: y)
        do {
            try gesture.handle(phase, point: point) { p, pt, last, number in
                try target.postProjectionMouse(button: button, phase: p, point: pt, last: last,
                                                 number: number, modifiers: modifiers,
                                                 forbiddenFrames: forbiddenFrames, returnCursor: returnCursor)
            }
        } catch {
            if phase == .down { activeButton = nil }
            throw error
        }
        if phase == .up { activeButton = nil }
    }

    public func scroll(x: Int, y: Int, deltaY: Int32, deltaX: Int32,
                       modifiers: CGEventFlags = [], forbiddenFrames: [CGRect] = [],
                       returnCursor: CGPoint? = nil) throws {
        try target.validate()
        let point = try target.geometry.canvasPoint(x: x, y: y)
        try target.postProjectionScroll(point: point, deltaY: deltaY, deltaX: deltaX,
                                        modifiers: modifiers, forbiddenFrames: forbiddenFrames,
                                        returnCursor: returnCursor)
    }

    public func release(forbiddenFrames: [CGRect] = []) {
        let button = activeButton ?? .left
        activeButton = nil
        gesture.cancel { point, number in
            target.releaseProjection(button: button, point: point, number: number, forbiddenFrames: forbiddenFrames)
        }
    }
}
