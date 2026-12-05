import Foundation

// Exercise the same crops, output rectangles and click mapping used by the native views.
@main enum ProjectionChecks {
    static func main() throws {
        for stacked in [false, true] {
            for scale in [1, 2] {
                let w = (stacked ? 960 : 1920) * scale
                let h = (stacked ? 1080 : 540) * scale
                let bar = 32 * scale
                for reverse in [false, true] {
                    let rw = stacked ? w : w / 2
                    let rh = stacked ? h / 2 : h
                    let x = !stacked && reverse ? rw : 0
                    let y = stacked && reverse ? rh : 0
                    let rect = CGRect(x: x, y: y, width: rw, height: rh)
                    let view = ProjectionSurface(pixels: rect, width: w, height: h, titlePixels: bar)!
                    precondition(view.crop == CGRect(x: x, y: bar + h - y - rh, width: rw, height: rh))
                    let source = SourceGeometry(width: w, height: h,
                        workspace: WorkspacePixels(x: x, y: y, width: rw, height: rh),
                        left: -1920, top: -150, scale: Double(scale), titlePixels: Double(bar))
                    // Wide and tall viewports produce side bars and top/bottom bars respectively.
                    for bounds in [CGRect(x: 11, y: 7, width: 1200, height: 400),
                                   CGRect(x: 17, y: 31, width: 450, height: 680)] {
                        let fit = view.fitted(in: bounds)
                        precondition(abs(fit.midX - bounds.midX) < 0.00001 && abs(fit.midY - bounds.midY) < 0.00001)
                        for (px, py) in [(0, 0), (rw-1, 0), (0, rh-1), (rw-1, rh-1), (rw/3, rh/2)] {
                            let click = CGPoint(x: fit.minX + (CGFloat(px) + 0.5) * fit.width / CGFloat(rw),
                                                y: fit.minY + (CGFloat(py) + 0.5) * fit.height / CGFloat(rh))
                            let pixel = view.pixel(at: click, in: bounds)!
                            precondition(pixel.x == x + px && pixel.y == y + py)
                            let quartz = try source.point(x: pixel.x, y: pixel.y)
                            precondition(quartz.x == -1920 + (Double(x + px) + 0.5) / Double(scale))
                            precondition(quartz.y == -150 + (Double(bar + h - y - py) - 0.5) / Double(scale))
                            let anyHalf = try source.canvasPoint(x: pixel.x, y: pixel.y)
                            precondition(anyHalf == quartz)
                        }
                        for outside in [CGPoint(x: fit.minX - 1, y: fit.midY), CGPoint(x: fit.maxX, y: fit.midY),
                                        CGPoint(x: fit.midX, y: fit.minY - 1), CGPoint(x: fit.midX, y: fit.maxY)] {
                            precondition(view.pixel(at: outside, in: bounds) == nil)
                        }
                    }
                    let mainX = !stacked && !reverse ? rw : 0
                    let mainY = stacked && !reverse ? rh : 0
                    let mainPoint = try source.canvasPoint(x: mainX, y: mainY)
                    precondition(mainPoint.x == -1920 + (Double(mainX) + 0.5) / Double(scale))
                    precondition(mainPoint.y == -150 + (Double(bar + h - mainY) - 0.5) / Double(scale))
                    for invalid in [(-1, 0), (w, 0), (0, -1), (0, h)] {
                        do { _ = try source.canvasPoint(x: invalid.0, y: invalid.1); preconditionFailure("Out-of-bounds canvas point accepted") }
                        catch {}
                    }
                    precondition(view.pixel(at: .zero, in: .zero) == nil)
                }
            }
        }
        for rect in [CGRect.zero, CGRect(x: 5, y: 5, width: -2, height: 2), CGRect(x: 0, y: 0, width: 11, height: 6),
                     CGRect(x: -1, y: 0, width: 5, height: 5), CGRect(x: 0.5, y: 0, width: 5, height: 5)] {
            precondition(ProjectionSurface(pixels: rect, width: 10, height: 10, titlePixels: 32) == nil)
        }
        var frames = ProjectionFrames()
        var gesture = InputGesture()
        let old = frames.begin(at: 0)
        precondition(!frames.allowsInput(at: 0) && frames.timedOut(at: 15.1))
        frames.stop()
        precondition(!frames.presented(for: old, at: 16))
        let new = frames.begin(at: 20)
        precondition(!frames.presented(for: old, at: 21) && !frames.allowsInput(at: 21))
        precondition(frames.presented(for: new, at: 22) && frames.allowsInput(at: 22.9))
        var events: [String] = []
        let p = CGPoint(x: 4, y: 5)
        try gesture.handle(.down, point: p) { phase, _, _, _ in events.append(phase.rawValue) }
        try gesture.handle(.drag, point: CGPoint(x: 6, y: 7)) { phase, _, _, _ in events.append(phase.rawValue) }
        precondition(!frames.allowsInput(at: 23.1) && frames.timedOut(at: 24.1))
        frames.stop()
        gesture.cancel { _, _ in events.append("release") }
        gesture.cancel { _, _ in events.append("extra release") }
        precondition(events == ["down", "drag", "release"] && !frames.presented(for: new, at: 25))
        print("PASS: first frame, stalled capture, late frames after restart and one release for an interrupted drag")
        print("PASS: 16 native projection layouts/viewports, bitmap crops, four corners, interior clicks, Retina and letterbox exclusion")
    }
}
