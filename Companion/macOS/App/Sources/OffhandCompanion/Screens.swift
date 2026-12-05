import AppKit
import ColorSync
import OffhandCore

/// The Mac's displays, as OffhandCore's Display values.
enum Screens {
    static func read() -> [Display] {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        var out: [Display] = []
        for (index, screen) in NSScreen.screens.enumerated() {
            let reportedID = (screen.deviceDescription[key] as? NSNumber)?.uint32Value
            let id = reportedID ?? UInt32(index + 1)
            let uuid = reportedID.flatMap { CGDisplayCreateUUIDFromDisplayID($0)?.takeRetainedValue() }
            let persistentID = uuid.map { CFUUIDCreateString(nil, $0) as String }
            let f = screen.frame
            out.append(Display(
                number: index + 1, id: id, name: screen.localizedName,
                frame: ScreenRect(x: Double(f.origin.x), y: Double(f.origin.y), width: Double(f.size.width), height: Double(f.size.height)),
                scale: Double(screen.backingScaleFactor),
                isPrimary: f.origin.x == 0 && f.origin.y == 0, persistentID: persistentID))
        }
        return out
    }

    /// Sample color only when the player copies a report. Match to the layout displays by CGDirectDisplayID.
    static func colorDiagnostics() -> [UInt32: String] {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        var result: [UInt32: String] = [:]
        for screen in NSScreen.screens {
            guard let id = (screen.deviceDescription[key] as? NSNumber)?.uint32Value else { continue }
            result[id] = Display.colorDiagnostics(current: Double(screen.maximumExtendedDynamicRangeColorComponentValue),
                                                  potential: Double(screen.maximumPotentialExtendedDynamicRangeColorComponentValue),
                                                  colorSpace: screen.colorSpace?.localizedName)
        }
        return result
    }

    /// The primary display's height: Accessibility measures from its top-left
    static var primaryHeight: Double {
        let screens = NSScreen.screens
        let primary = screens.first(where: { $0.frame.origin.x == 0 && $0.frame.origin.y == 0 }) ?? screens.first
        return Double(primary?.frame.size.height ?? 0)
    }

    /// The part of a display not under the menu bar or the Dock, in points (Cocoa)
    static func visibleFrame(of id: UInt32) -> ScreenRect? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        for screen in NSScreen.screens where (screen.deviceDescription[key] as? NSNumber)?.uint32Value == id {
            let f = screen.visibleFrame
            return ScreenRect(x: Double(f.origin.x), y: Double(f.origin.y), width: Double(f.size.width), height: Double(f.size.height))
        }
        return nil
    }

    /// "Displays have separate Spaces": while on, no window can cover two displays
    static var separateSpaces: Bool { NSScreen.screensHaveSeparateSpaces }
}
