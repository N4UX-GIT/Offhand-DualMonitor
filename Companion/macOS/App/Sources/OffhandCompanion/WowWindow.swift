import AppKit
import ApplicationServices
import OffhandCore

/// The Accessibility permission, which moving another app's window needs.
enum Accessibility {
    static func isTrusted(prompt: Bool = false) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: prompt] as CFDictionary)
    }

    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// WoW's window, reached through Accessibility. Frames here are Accessibility's: top-left origin, y down.
struct WowWindow {
    let app: NSRunningApplication
    let element: AXUIElement

    static func isWoW(_ app: NSRunningApplication) -> Bool {
        let name = (app.localizedName ?? "").lowercased()
        let bundle = (app.bundleIdentifier ?? "").lowercased()
        let executable = app.executableURL?.lastPathComponent.lowercased() ?? ""
        let labels = [name, bundle, executable]
        if labels.contains(where: { label in
            ["battle.net", "battlenet", "launcher", "updater", "helper", "crash reporter"].contains(where: label.contains)
        }) { return false }
        if MacWoWProcesses.isGameExecutable(executable) { return true }
        return name.contains("world of warcraft") || bundle.contains("worldofwarcraft") || name == "wow"
    }

    static func runningApp() -> NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first(where: { isWoW($0) })
    }

    /// WoW's main window, else its first
    static func find(app: NSRunningApplication, readTimeout: Float? = nil) -> WowWindow? {
        guard !app.isTerminated else { return nil }
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        if let readTimeout { AXUIElementSetMessagingTimeout(axApp, readTimeout) }
        var value: CFTypeRef?
        if AXUIElementCopyAttributeValue(axApp, kAXMainWindowAttribute as CFString, &value) == .success,
           let v = value, CFGetTypeID(v) == AXUIElementGetTypeID() {
            return WowWindow(app: app, element: v as! AXUIElement)
        }
        value = nil
        if AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &value) == .success,
           let list = value as? [AXUIElement], let first = list.first {
            return WowWindow(app: app, element: first)
        }
        return nil
    }

    /// A partial Accessibility inventory cannot rule out another game window on the source.
    static func visibleWindowFrames(app: NSRunningApplication) -> [CGRect]? {
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(ax, kAXWindowsAttribute as CFString, &value) == .success,
              let elements = value as? [AXUIElement], !elements.isEmpty else { return nil }
        var frames: [CGRect] = []
        for element in elements {
            let window = WowWindow(app: app, element: element)
            guard window.isVisibleStandardWindow, let frame = window.frame else { return nil }
            frames.append(CGRect(x: frame.x, y: frame.y, width: frame.width, height: frame.height))
        }
        return frames
    }

    func isSame(as other: WowWindow?) -> Bool {
        guard let other = other else { return false }
        return app == other.app && CFEqual(element, other.element)
    }

    enum RecoveryLookup {
        case found(WowWindow), waiting, gone
    }

    static func recoverableWindow(app: NSRunningApplication, id: CGWindowID) -> RecoveryLookup {
        guard let inventory = WindowIdentity(ownerPID: app.processIdentifier) else { return .waiting }
        guard inventory.contains(id) else { return .gone }
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(ax, kAXWindowsAttribute as CFString, &value) == .success,
              let elements = value as? [AXUIElement] else { return .waiting }
        let windows = elements.map { WowWindow(app: app, element: $0) }
        guard let window = inventory.matchingWindow(id, in: windows, frame: { $0.frame }), window.canMove
        else { return .waiting }
        return .found(window)
    }

    /// WindowServer IDs survive a Companion restart. Associate the AX element
    /// only when its owner and frame identify one visible normal-layer window.
    var serverID: CGWindowID? {
        frame.flatMap { WindowIdentity.visibleID(ownerPID: app.processIdentifier, frame: $0) }
    }

    var isVisibleStandardWindow: Bool {
        var role: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &role) == .success,
              role as? String == kAXStandardWindowSubrole as String else { return false }
        for flag in [kAXMinimizedAttribute as String, "AXFullScreen"] {
            var value: CFTypeRef?
            let result = AXUIElementCopyAttributeValue(element, flag as CFString, &value)
            if result == .attributeUnsupported && flag == "AXFullScreen" { continue }
            guard result == .success, (value as? Bool) == false else { return false }
        }
        return true
    }

    var canMove: Bool {
        guard isVisibleStandardWindow else { return false }
        for attribute in [kAXPositionAttribute, kAXSizeAttribute] {
            var writable: DarwinBoolean = false
            guard AXUIElementIsAttributeSettable(element, attribute as CFString, &writable) == .success,
                  writable.boolValue else { return false }
        }
        return true
    }

    /// A standard window's title bar, in points (what a windowed game keeps)
    static var standardTitleBar: Double {
        let content = NSRect(x: 0, y: 0, width: 400, height: 400)
        let frame = NSWindow.frameRect(forContentRect: content, styleMask: [.titled])
        return max(0, Double(frame.size.height - content.size.height))
    }

    var titleBarHeight: Double {
        guard hasTitleBar else { return 0 }
        return TitleBarHeight.forBundle(app.bundleURL, systemStandard: Self.standardTitleBar, assumeCompatibilityWhenUnknown: true)
    }

    /// Where the window is (Accessibility coordinates)
    var frame: ScreenRect? {
        guard let p = pointValue(kAXPositionAttribute), let s = sizeValue(kAXSizeAttribute) else { return nil }
        let rect = ScreenRect(x: Double(p.x), y: Double(p.y), width: Double(s.width), height: Double(s.height))
        return rect.isUsable ? rect : nil
    }

    /// A window with a close button has a title bar; a borderless one has neither
    var hasTitleBar: Bool { observedTitleBar ?? false }

    var observedTitleBar: Bool? {
        var value: CFTypeRef?
        switch AXUIElementCopyAttributeValue(element, kAXCloseButtonAttribute as CFString, &value) {
        case .success: return value != nil
        case .attributeUnsupported, .noValue: return false
        default: return nil
        }
    }

    /// Moves and sizes the window (position, size, then position again: macOS can shift it while resizing)
    @discardableResult
    func setFrame(_ r: ScreenRect) -> Bool {
        setFrameReporting(r).succeeded
    }

    func setFrameReporting(_ r: ScreenRect) -> FrameWriteResult {
        var origin = CGPoint(x: r.x, y: r.y)
        var size = CGSize(width: r.width, height: r.height)
        guard let pv = AXValueCreate(.cgPoint, &origin), let sv = AXValueCreate(.cgSize, &size) else { return .invalidValues }
        let a = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, pv)
        let b = AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sv)
        let c = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, pv)
        return .sent(position: a, size: b, finalPosition: c)
    }

    private func pointValue(_ attribute: String) -> CGPoint? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let v = value, CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        var p = CGPoint.zero
        return AXValueGetValue(v as! AXValue, .cgPoint, &p) ? p : nil
    }

    private func sizeValue(_ attribute: String) -> CGSize? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let v = value, CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        var s = CGSize.zero
        return AXValueGetValue(v as! AXValue, .cgSize, &s) ? s : nil
    }
}
