import AppKit
import SwiftUI

/// `OffhandCompanion --render-screens <folder>`: draws the app's real screens, with a fixed example state, into
/// PNG files and exits. The GitHub build uses it to show what the code looks like without a Mac at hand.
enum Screenshots {
    static func runIfAsked() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--render-screens"), i + 1 < args.count else { return }
        let folder = URL(fileURLWithPath: args[i + 1], isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
        NSApp.appearance = NSAppearance(named: .darkAqua)

        let ready = AppModel(demo: false)
        let firstRun = AppModel(demo: true)
        var failures = 0
        func save(_ name: String, _ view: AnyView, _ size: NSSize, fit: Bool = true) {
            if !render(view, size: size, fit: fit, to: folder.appendingPathComponent(name + ".png")) {
                failures += 1
                print("Could not render \(name)")
            }
        }
        save("1-dashboard-ready", AnyView(ContentView(fullHeight: true).environmentObject(ready)), NSSize(width: 548, height: 824))
        save("2-dashboard-first-launch", AnyView(ContentView(statusExpanded: true, fullHeight: true).environmentObject(firstRun)), NSSize(width: 548, height: 824))
        save("3-dashboard-advanced", AnyView(ContentView(advanced: true, fullHeight: true).environmentObject(ready)), NSSize(width: 548, height: 824))
        save("4-help", AnyView(HelpView().environmentObject(ready)), NSSize(width: 460, height: 520))
        save("5-identify-mainhand", AnyView(IdentifyView(number: 2, role: "Mainhand (game)", details: "2560 x 1440") {}),
             NSSize(width: 1280, height: 720), fit: false)
        let multi = AppModel(demo: false)
        multi.configureMultiWorkspaceDemo()
        if let plan = multi.preview, plan.regions.count >= 2 {
            save("6-multiple-workspaces", AnyView(ContentView(fullHeight: true).environmentObject(multi)),
                 NSSize(width: 548, height: 1050))
        } else {
            failures += 1
            print("Could not plan the example multi-workspace layout.")
        }
        print("Rendered screens into \(folder.path)")
        exit(failures == 0 ? 0 : 1)
    }

    /// draws the view in an off-screen window, so AppKit-backed controls (checkboxes, pickers, steppers) draw too
    private static func render(_ view: AnyView, size: NSSize, fit: Bool, to url: URL) -> Bool {
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -10000, y: -10000), size: size),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        let host = NSHostingView(rootView: view.preferredColorScheme(.dark))
        host.frame = NSRect(origin: .zero, size: size)
        window.contentView = host
        window.orderFrontRegardless()
        for _ in 0..<5 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        }
        // views that size themselves (the dashboard) are drawn at their own height
        let fitting = host.fittingSize
        if fit, fitting.height > 0, fitting.width > 0, fitting != size {
            window.setContentSize(fitting)
            host.frame = NSRect(origin: .zero, size: fitting)
            for _ in 0..<3 {
                host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            }
        }
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return false }
        host.cacheDisplay(in: host.bounds, to: rep)
        window.orderOut(nil)
        guard let png = rep.representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: url)) != nil
    }
}
