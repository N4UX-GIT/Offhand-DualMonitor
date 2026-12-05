import Foundation

/// The two projected windows can move independently. Pack their crops side by side
/// on a 1x source at the smaller backing-pixel height to preserve both aspect ratios.
public struct ProjectionSourceSize {
    public let mode: SourceDisplayMode
    public let workspaceWidth: Int
    public let gameOnLeft: Bool

    public init(displays: [Display], mainhandID: UInt32, workspaceID: UInt32, titleBar: Double) throws {
        guard let mainhand = displays.first(where: { $0.id == mainhandID }) else { throw PlanError.noMainhand }
        guard let workspace = displays.first(where: { $0.id == workspaceID }) else { throw PlanError.noWorkspace }
        guard mainhand.id != workspace.id else { throw PlanError.sameDisplay }
        for display in [mainhand, workspace] {
            let frame = display.frame
            guard frame.x.isFinite, frame.y.isFinite, frame.right.isFinite, frame.top.isFinite,
                  display.scale.isFinite, display.scale > 0,
                  (1...32768).contains(frame.width * display.scale),
                  (1...32768).contains(frame.height * display.scale) else {
                throw SourceDisplayError("Cannot read the pixel sizes of the selected monitors.")
            }
        }
        guard mainhand.frame.intersection(workspace.frame) == nil else { throw PlanError.overlappingDisplays }
        guard (0...16384).contains(titleBar) else { throw SourceDisplayError("Cannot estimate the WoW title bar height.") }
        let height = min(mainhand.pixelHeight, workspace.pixelHeight)
        func width(atCommonHeight display: Display) -> Int {
            Geometry.roundInt(Double(display.pixelWidth) * Double(height) / Double(display.pixelHeight))
        }
        let gameWidth = width(atCommonHeight: mainhand)
        workspaceWidth = width(atCommonHeight: workspace)
        guard gameWidth >= 960, workspaceWidth >= 480, height >= 600 else { throw PlanError.invalidPartialWidth }
        guard workspaceWidth <= 3 * gameWidth else { throw MultiWorkspaceLayout.Problem.canvas }
        mode = try SourceDisplayMode(width: gameWidth + workspaceWidth, height: height + Geometry.roundInt(titleBar))
        // Stacked monitors also project from a horizontal source. Put the game first when aligned.
        gameOnLeft = mainhand.frame.x + mainhand.frame.width / 2 <= workspace.frame.x + workspace.frame.width / 2
    }

    public var setupInstructions: String {
        let side = gameOnLeft ? "Left" : "Right"
        if mode.width - workspaceWidth == workspaceWidth {
            return "In Setup, select Split a display on the virtual source and set Game to \(side)."
        }
        return "In Setup, select Part of a display on the virtual source. Set Window width to \(mode.width), Workspace to \(workspaceWidth), and Game to \(side)."
    }
}
