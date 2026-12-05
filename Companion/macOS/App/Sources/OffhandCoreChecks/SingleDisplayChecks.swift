import OffhandCore

func checkSingleDisplayLayouts() {
    let odd = D(1, 30, "Ultrawide", 0, 0, 3441, 1440, 1)
    let retina = D(2, 44, "Retina", -2560, -180, 2560, 1080, 2)
    do {
        for gameOnLeft in [true, false] {
            let p = try Planner.plan(displays: [odd], mainhand: 1, workspace: 0, titleBar: 28,
                                     layout: .split(gameOnLeft: gameOnLeft))
            check(p.layout.topologyMode == "SPLIT_ULTRAWIDE" && p.workspace == p.mainhand,
                  "single monitor uses split topology")
            check(p.game == PixelRect(x: gameOnLeft ? 0 : 1720, y: 0, width: 1721, height: 1412),
                  "equal split gives odd pixel to Mainhand on either side")
            check(p.workspaceRect == PixelRect(x: gameOnLeft ? 1721 : 0, y: 0, width: 1720, height: 1412),
                  "equal split has no overlap or gap")
        }
        for occupiedRight in [true, false] {
            for gameOnLeft in [true, false] {
                let mode = SpanLayout.partial(occupiedWidth: 4081, workspaceWidth: 641,
                                              occupiedRight: occupiedRight, gameOnLeft: gameOnLeft)
                let p = try Planner.plan(displays: [odd, retina], mainhand: 2, workspace: 1, titleBar: 28, layout: mode)
                let x = occupiedRight ? -2040.5 : -2560.0
                check(p.frame == ScreenRect(x: x, y: -180, width: 2040.5, height: 1080),
                      "partial Retina width and anchor use desktop points")
                check(ScreenRect.fromTopLeft(p.frame.topLeft(primaryHeight: 1440), primaryHeight: 1440) == p.frame,
                      "AX conversion retains half-point Retina widths and origins")
                check(p.physicalWidth == 4081 && p.physicalHeight == 2104 && p.game.width == 3440,
                      "partial Retina geometry uses the drawable pixels below the title bar")
                check(p.workspaceRect == PixelRect(x: gameOnLeft ? 3440 : 0, y: 0, width: 641, height: 2104),
                      "partial workspace can be on either side at either monitor edge")
                check(p.desktopRect(p.game).intersection(p.desktopRect(p.workspaceRect)) == nil &&
                      ScreenRect.union([p.desktopRect(p.game), p.desktopRect(p.workspaceRect)]) == p.content,
                      "preview covers the drawable region and leaves unused desktop space")
            }
        }
        let plan = try Planner.plan(displays: [odd], mainhand: 1, workspace: 0,
                                    frame: ScreenRect(x: 0, y: 30, width: 3441, height: 1410),
                                    layout: .split(gameOnLeft: false))
        check(plan.physicalHeight == 1410, "split takes its drawable height from window readback")
    } catch { check(false, "single-display planning failed: \(error)") }

    let partial = SpanLayout.partial(occupiedWidth: 1440, workspaceWidth: 480, occupiedRight: false, gameOnLeft: true)
    let refusals: [(SpanLayout, ScreenRect?, PlanError)] = [
        (.partial(occupiedWidth: 4096, workspaceWidth: 1280, occupiedRight: false, gameOnLeft: true), nil, .invalidPartialWidth),
        (.partial(occupiedWidth: 1440, workspaceWidth: 479, occupiedRight: false, gameOnLeft: true), nil, .invalidPartialWidth),
        (.partial(occupiedWidth: 1440, workspaceWidth: 481, occupiedRight: false, gameOnLeft: true), nil, .invalidPartialWidth),
        (partial, ScreenRect(x: 0, y: 0, width: 1440, height: 599), .invalidPartialWidth),
        (partial, ScreenRect(x: 20, y: 0, width: 1440, height: 1440), .singleWidthChanged),
        (partial, ScreenRect(x: 0, y: 0, width: 1400, height: 1440), .singleWidthChanged),
        (.split(gameOnLeft: false), ScreenRect(x: 0, y: 0, width: 800, height: 800), .singleWidthChanged),
        (.split(gameOnLeft: true), ScreenRect(x: -10, y: 0, width: 900, height: 900), .invalidSingleDisplay),
    ]
    for (mode, frame, expected) in refusals {
        do {
            _ = try Planner.plan(displays: [odd], mainhand: 1, workspace: 0, frame: frame, layout: mode)
            check(false, "accepted invalid single-display layout: \(expected)")
        } catch let e as PlanError { check(e == expected, "single-display refusal: \(expected)") }
        catch { check(false, "unexpected single-display error: \(error)") }
    }
}
