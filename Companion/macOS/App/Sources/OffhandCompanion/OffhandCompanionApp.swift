import AppKit
import SwiftUI

/// Offhand Companion for macOS. Offhand and Offhand Companion are designed and made by N4UX; this is the
/// macOS edition of his Companion, following its design.
@main
struct OffhandCompanionApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    init() {
        // `--render-screens <folder>`: draw the screens to PNG files and quit (used by the GitHub build)
        Screenshots.runIfAsked()
    }

    var body: some Scene {
        Window("Offhand Companion v\(AppModel.version)", id: "main") {
            ContentView()
                .environmentObject(model)
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Offhand Companion") { model.showAbout() }
            }
        }

        // the Windows Companion's tray icon: stays running so automatic spanning works with the window closed
        MenuBarExtra {
            MenuContent().environmentObject(model)
        } label: {
            if let icon = Theme.menuBarIcon {
                Image(nsImage: icon)
            } else {
                Image(systemName: "rectangle.split.2x1")
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    // closing the window leaves the app in the menu bar (auto-span keeps working)
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

/// The Windows Companion's tray menu
struct MenuContent: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Open Dashboard") { openDashboard() }
        Button("Help / Setup Guide") { openDashboard(); model.showHelp = true }
        Button("Mac Test Builds") { model.open(AppModel.Link.macBuilds) }
        if model.graphicsRecoveryAvailable {
            Button("Reapply Confirmed Span") { model.recoverGraphicsReset() }
        }
        Divider()
        if model.trialPending {
            Button("Keep Span") { model.keepTrial() }
            Button("Undo Span") { model.undoTrial() }
        } else {
            Button("Span WoW Now") { model.span() }
            Button("Test WoW Span") { openDashboard(); model.reviewSpan() }
                .disabled(model.planProblem != nil)
            Button("Restore Window") { model.restore() }
        }
        Toggle("Automatically Span on Launch", isOn: $model.autoSpan)
        Button(model.monitoringPaused ? "Resume Background Monitoring" : "Pause Background Monitoring") {
            model.toggleMonitoring()
        }
        Divider()
        Button("Exit") { NSApp.terminate(nil) }
    }

    private func openDashboard() {
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}
