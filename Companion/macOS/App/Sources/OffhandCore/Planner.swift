import Foundation

public enum SpanLayout: Codable, Equatable {
    case dual
    case split(gameOnLeft: Bool)
    /// Widths are physical pixels. The remaining width of the screen stays on the desktop.
    case partial(occupiedWidth: Int, workspaceWidth: Int, occupiedRight: Bool, gameOnLeft: Bool)
    case regions(MultiWorkspaceLayout)

    public var isSingleDisplay: Bool {
        switch self {
        case .split, .partial: return true
        case .dual, .regions: return false
        }
    }
    public var topologyMode: String {
        switch self {
        case .dual: return "DUAL_DISPLAY"
        case .split, .partial: return "SPLIT_ULTRAWIDE"
        case .regions: return "CUSTOM_REGIONS"
        }
    }
}

extension ScreenRect {
    /// The starting window may hang slightly into empty desktop space when
    /// its width equals the display width. Never treat another screen as empty.
    public func nativeStartDisplay(in displays: [Display]) -> Display? {
        guard isUsable else { return nil }
        let touched = displays.filter { $0.frame.intersection(self) != nil }
        guard touched.count == 1, let screen = touched.first, screen.scale == 1,
              y >= screen.frame.y, top <= screen.frame.top else { return nil }
        if x >= screen.frame.x && right <= screen.frame.right { return screen }
        guard width == screen.frame.width, abs(x - screen.frame.x) <= 16 else { return nil }
        return screen
    }
}

/// Where WoW's window goes and what the addon is told about its drawable area.
public struct SpanPlan {
    public var layout: SpanLayout
    public var mainhand: Display
    public var workspace: Display
    /// WoW's whole window, in points (Cocoa)
    public var frame: ScreenRect
    /// what WoW draws in: the window less its title bar, if it keeps one
    public var content: ScreenRect
    public var titleBar: Double
    /// the backing scale WoW draws at
    public var scale: Double
    public var physicalWidth: Int
    public var physicalHeight: Int
    public var game: PixelRect
    public var workspaceRect: PixelRect
    public var mixedScale: Bool
    public var schema: Int = 1
    public var regions: [PlannedWorkspace] = []
    public var primaryWorkspace: String?
    public var profileID: String?
    public var profileName: String?

    public var selectedDisplays: [Display] {
        var result = [mainhand]
        for d in regions.isEmpty ? [workspace] : regions.map(\.display) {
            if !result.contains(where: { $0.id == d.id }) { result.append(d) }
        }
        return result
    }

    /// Includes the whole display, which may extend beyond a custom window.
    public func displayRect(_ display: Display) -> PixelRect {
        Planner.pixelRect(display.frame, content: content, scale: scale)
    }

    /// Project a region from the addon's bottom-left pixels back onto the macOS desktop in points.
    public func desktopRect(_ rect: PixelRect) -> ScreenRect {
        ScreenRect(x: content.x + Double(rect.x) / scale, y: content.y + Double(rect.y) / scale,
                   width: Double(rect.width) / scale, height: Double(rect.height) / scale)
    }

    public func isNativeSplit(sourceID: UInt32?) -> Bool {
        if case .split = layout { return sourceID == mainhand.id && mainhand.scale == 1 && frame == mainhand.frame }
        return false
    }

    // Allow up to 0.5% at 1x, preserving the previous six-point allowance
    // on small displays and never accepting more than 16 missing columns.
    private var nativeWidthAllowance: Double { min(16, max(6, floor(frame.width / 200))) }

    /// Calculate a small height-only adjustment in Accessibility coordinates.
    /// A client preserving drawable aspect can otherwise stop short when the
    /// requested height is reached. Never use the prediction as final geometry.
    public func nativeAspectPreparation(beforeAX before: ScreenRect, primaryHeight: Double,
                                        displays: [Display], workArea: ScreenRect?, sourceID: UInt32?,
                                        skipped: ((String) -> Void)? = nil) -> ScreenRect? {
        guard isNativeSplit(sourceID: sourceID) else { return nil }
        func skip(_ reason: String) -> ScreenRect? {
            skipped?(reason)
            return nil
        }
        guard workArea == frame, displays.contains(mainhand) else {
            return skip("The native display lacks its full work area or is no longer selected.")
        }
        guard titleBar > 0, titleBar.rounded() == titleBar, before.isUsable,
              before.width.rounded() == before.width, before.height.rounded() == before.height,
              before.width < frame.width, before.height < frame.height else {
            return skip("The starting size or title bar is unsuitable for a height-only adjustment.")
        }
        let original = ScreenRect.fromTopLeft(before, primaryHeight: primaryHeight)
        guard let start = original.nativeStartDisplay(in: displays), start.id != mainhand.id else {
            return skip("Place WoW on a single 1x display away from the virtual source. Check the window edges.")
        }

        let startHeight = before.height - titleBar
        guard startHeight > 0 else { return skip("The starting drawable height is unavailable.") }
        let scaled = before.width * (frame.height - titleBar)
        // Round up so the predicted width cannot exceed the source. Keep
        // already fitting windows untouched, including tolerated shortfalls.
        let height = ceil(scaled / frame.width)
        guard floor(scaled / startHeight) < frame.width - nativeWidthAllowance else {
            return skip("The starting aspect ratio does not predict a width shortfall.")
        }
        guard height >= 600, height >= startHeight * 0.95, startHeight - height > 2,
              floor(scaled / height) >= frame.width - nativeWidthAllowance else {
            return skip("A small height reduction cannot safely correct the predicted width.")
        }
        return ScreenRect(x: before.x, y: before.y, width: before.width, height: height + titleBar)
    }

    public func nativeSizeHint(_ observed: ScreenRect, sourceID: UInt32?) -> String? {
        guard isNativeSplit(sourceID: sourceID) else { return nil }
        let size = "\(Geometry.format(observed.width)) x \(Geometry.format(observed.height))"
        let requested = "\(Geometry.format(frame.width)) x \(Geometry.format(frame.height))"
        return "WoW reached \(size) of \(requested) pt. Keep the window aligned at full height with at most \(Int(nativeWidthAllowance)) pt missing on the right."
    }

    public func nativeMenuHint(workArea: ScreenRect?, sourceID: UInt32?) -> String? {
        guard isNativeSplit(sourceID: sourceID), let workArea,
              workArea.top < frame.top, workArea.y == frame.y,
              workArea.x == frame.x, workArea.width == frame.width else { return nil }
        return "macOS reserves \(Geometry.format(frame.top - workArea.top)) pt at the top of the virtual display. If WoW shrinks, set System Settings > Menu Bar > Automatically hide and show the menu bar to Always, then retry."
    }

    /// Both span buttons can reuse a measured native split. Other layouts
    /// still require the requested bounds before skipping Accessibility writes.
    public func alreadyPlaced(_ observed: ScreenRect, on displays: [Display],
                              workAreas: [UInt32: ScreenRect], nativeSourceID: UInt32?) -> Bool {
        // Preserve the normal two-point tolerance in Accessibility coordinates.
        if frame.topLeft(primaryHeight: 0).matches(observed.topLeft(primaryHeight: 0)) { return true }
        guard isNativeSplit(sourceID: nativeSourceID), observed.height == frame.height,
              observed.x == frame.x, observed.y == frame.y else { return false }
        return (try? readingWindow(observed, on: displays, workAreas: workAreas, nativeSourceID: nativeSourceID)) != nil
    }

    /// Recalculate drawable regions from a measured Cocoa window frame. System UI can reduce
    /// its height, but it must cover the intended work areas and stay inside the requested bounds.
    public func readingWindow(_ observed: ScreenRect, on displays: [Display],
                              workAreas: [UInt32: ScreenRect], nativeSourceID: UInt32? = nil) throws -> SpanPlan {
        let selected = selectedDisplays
        let visible = selected.compactMap { workAreas[$0.id] }
        // A 1x native source can leave a narrow strip at the right edge. Only a full
        // equal split can be recomputed without changing a user-specified width.
        var coverageFrame = frame
        if isNativeSplit(sourceID: nativeSourceID),
           observed.x == frame.x, observed.y == frame.y, observed.height == frame.height,
           (1...nativeWidthAllowance).contains(frame.width - observed.width), observed.width.rounded() == observed.width {
            coverageFrame.width = observed.width
        }
        guard selected.allSatisfy(displays.contains), visible.count == selected.count,
              let inside = observed.intersection(frame), observed.matches(inside),
              observed.coversRequestedWorkAreas(of: coverageFrame, workAreas: visible)
        else { throw PlanError.windowCoverage }
        if coverageFrame != frame {
            return try Planner.singleDisplayPlan(mainhand, layout: layout, titleBar: titleBar,
                                                 scale: mainhand.scale, frame: observed, splitWidth: coverageFrame.width)
        }
        var result = try Planner.plan(displays: displays, mainhand: mainhand.number, workspace: workspace.number,
                                      titleBar: titleBar, frame: observed, layout: layout)
        result.profileID = profileID
        result.profileName = profileName
        return result
    }
}

public enum PlanError: Error, LocalizedError, Equatable {
    case noMainhand
    case noWorkspace
    case sameDisplay
    case overlappingDisplays
    case underTitleBar
    case offWindow
    case invalidSingleDisplay
    case invalidPartialWidth
    case singleWidthChanged
    case windowCoverage

    public var errorDescription: String? {
        switch self {
        case .noMainhand: return "Pick the display WoW plays on (Mainhand)."
        case .noWorkspace: return "Pick the display for the workspace (Offhand)."
        case .sameDisplay: return "Mainhand and the workspace must be two different displays."
        case .overlappingDisplays: return "Mainhand and workspace overlap on the desktop. Select separate extended displays or use a single-display split."
        case .underTitleBar: return "A display is entirely under the window's title bar."
        case .offWindow: return "WoW's window doesn't reach both displays."
        case .invalidSingleDisplay: return "Choose a usable display and keep the WoW window within its bounds."
        case .invalidPartialWidth: return "The occupied width must fit the display with at least 960 game pixels, 480 workspace pixels and 600 drawable pixels of height."
        case .singleWidthChanged: return "WoW did not keep the requested horizontal position and width. Review the layout."
        case .windowCoverage: return "WoW’s measured window does not fit the selected work areas and layout bounds."
        }
    }
}

/// The same rules as the JavaScript helper's tested core (Companion/macOS/offhand-mac.js).
public enum Planner {
    /// Estimate a single backing scale from the display holding the most drawable content.
    /// The supplied frame excludes the title bar. Equal areas retain display order.
    public static func windowScale(_ displays: [Display], frame: ScreenRect) -> Double {
        var best: Display?
        var bestArea = -1.0
        for d in displays {
            let a = d.frame.intersection(frame)?.area ?? 0
            if a > bestArea { best = d; bestArea = a }
        }
        return best?.scale ?? 1
    }

    /// A rectangle of the content in WoW's pixels from its bottom-left; edges rounded so neighbours meet.
    public static func pixelRect(_ r: ScreenRect, content: ScreenRect, scale: Double) -> PixelRect {
        let x0 = Geometry.roundInt((r.x - content.x) * scale), y0 = Geometry.roundInt((r.y - content.y) * scale)
        let x1 = Geometry.roundInt((r.right - content.x) * scale), y1 = Geometry.roundInt((r.top - content.y) * scale)
        return PixelRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    /// - Parameters:
    ///   - mainhand, workspace: display numbers (Display.number)
    ///   - titleBar: points the window's title bar takes off its top (0 if borderless)
    ///   - scale: WoW's drawing scale, if known; else the display holding most of the window
    ///   - frame: where WoW's window really is, if macOS put it somewhere else than asked; else both displays
    public static func plan(displays: [Display], mainhand: Int, workspace: Int, titleBar: Double = 0,
                            scale: Double? = nil, frame: ScreenRect? = nil, layout: SpanLayout = .dual) throws -> SpanPlan {
        if case let .regions(selection) = layout {
            return try selection.plan(displays: displays, titleBar: titleBar, scale: scale, frame: frame)
        }
        guard let main = displays.first(where: { $0.number == mainhand }) else { throw PlanError.noMainhand }
        if layout.isSingleDisplay {
            return try singleDisplayPlan(main, layout: layout, titleBar: titleBar, scale: scale ?? main.scale, frame: frame)
        }
        guard let work = displays.first(where: { $0.number == workspace }) else { throw PlanError.noWorkspace }
        if main.number == work.number { throw PlanError.sameDisplay }
        if main.frame.intersection(work.frame) != nil { throw PlanError.overlappingDisplays }
        let window = frame ?? ScreenRect.union([main.frame, work.frame])
        let bar = max(0, titleBar)
        let content = ScreenRect(x: window.x, y: window.y, width: window.width, height: window.height - bar)
        guard content.height > 0,
              let game = main.frame.intersection(content),
              let ws = work.frame.intersection(content)
        else { throw frame == nil ? PlanError.underTitleBar : PlanError.offWindow }
        let s = scale ?? windowScale(displays, frame: content)
        return SpanPlan(
            layout: .dual, mainhand: main, workspace: work, frame: window, content: content, titleBar: bar, scale: s,
            physicalWidth: Geometry.roundInt(content.width * s), physicalHeight: Geometry.roundInt(content.height * s),
            game: pixelRect(game, content: content, scale: s), workspaceRect: pixelRect(ws, content: content, scale: s),
            mixedScale: main.scale != work.scale)
    }

    fileprivate static func singleDisplayPlan(_ display: Display, layout: SpanLayout, titleBar: Double,
                                              scale: Double, frame: ScreenRect?, splitWidth: Double? = nil) throws -> SpanPlan {
        let screen = display.frame
        guard scale.isFinite, scale > 0, titleBar.isFinite, screen.x.isFinite, screen.y.isFinite,
              (1...32768).contains(screen.width * scale), (1...32768).contains(screen.height * scale)
        else { throw PlanError.invalidSingleDisplay }

        var target = screen
        let gameOnLeft: Bool
        let fixedWorkspaceWidth: Int?
        switch layout {
        case .dual, .regions: throw PlanError.sameDisplay
        case let .split(left):
            target.width = splitWidth ?? screen.width
            gameOnLeft = left
            fixedWorkspaceWidth = nil
        case let .partial(occupiedWidth, workspaceWidth, occupiedRight, left):
            guard occupiedWidth >= 1440, Double(occupiedWidth) <= screen.width * scale,
                  workspaceWidth >= 480, workspaceWidth <= occupiedWidth - 960
            else { throw PlanError.invalidPartialWidth }
            target.width = Double(occupiedWidth) / scale
            if occupiedRight { target.x = screen.right - target.width }
            gameOnLeft = left
            fixedWorkspaceWidth = workspaceWidth
        }

        let window = frame ?? target
        let bar = max(0, titleBar)
        guard window.x >= screen.x, window.y >= screen.y, window.right <= screen.right,
              window.top <= screen.top, window.width > 0, window.height > bar
        else { throw PlanError.invalidSingleDisplay }
        let content = ScreenRect(x: window.x, y: window.y, width: window.width, height: window.height - bar)
        let width = Geometry.roundInt(content.width * scale)
        let height = Geometry.roundInt(content.height * scale)
        guard width >= 2, height >= 1 else { throw PlanError.invalidSingleDisplay }
        guard Geometry.roundInt((window.x - screen.x) * scale) == Geometry.roundInt((target.x - screen.x) * scale),
              width == Geometry.roundInt(target.width * scale) else { throw PlanError.singleWidthChanged }
        if fixedWorkspaceWidth != nil, height < 600 { throw PlanError.invalidPartialWidth }
        let workspaceWidth = fixedWorkspaceWidth ?? width / 2
        let gameWidth = width - workspaceWidth
        return SpanPlan(
            layout: layout, mainhand: display, workspace: display, frame: window, content: content,
            titleBar: bar, scale: scale, physicalWidth: width, physicalHeight: height,
            game: PixelRect(x: gameOnLeft ? 0 : workspaceWidth, y: 0, width: gameWidth, height: height),
            workspaceRect: PixelRect(x: gameOnLeft ? gameWidth : 0, y: 0, width: workspaceWidth, height: height),
            mixedScale: false)
    }
}
