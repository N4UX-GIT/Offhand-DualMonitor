import AppKit
import Foundation
import ObjectiveC.runtime
import OffhandCore

/// Runtime wrapper around CoreGraphics' CGVirtualDisplay classes (macOS 11+), requiring no private headers
/// or external provider app. Runs serially under VirtualSourceController's directory lock.
final class NativeVirtualDisplay: @unchecked Sendable {
    let displayName: String
    private let serial: UInt32

    // Test display fixtures need distinct identities when several are online.
    init(displayName: String = "Offhand Virtual Display", serial: UInt32 = 1) {
        self.displayName = displayName
        self.serial = serial
    }
    private var displayObject: AnyObject?
    private var displayQueue: DispatchQueue?
    private(set) var currentDisplayID: CGDirectDisplayID?
    private(set) var currentMode: SourceDisplayMode?

    static var isAvailable: Bool {
        NSClassFromString("CGVirtualDisplayDescriptor") != nil &&
        NSClassFromString("CGVirtualDisplayMode") != nil &&
        NSClassFromString("CGVirtualDisplaySettings") != nil &&
        NSClassFromString("CGVirtualDisplay") != nil
    }

    private static func allocInstance(_ className: String) throws -> Unmanaged<AnyObject> {
        guard let cls = NSClassFromString(className) else {
            throw SourceDisplayError("macOS Native virtual display support is unavailable on this macOS version.")
        }
        let allocSel = NSSelectorFromString("alloc")
        guard let method = class_getClassMethod(cls, allocSel) else {
            throw SourceDisplayError("Cannot allocate macOS Native virtual display class \(className).")
        }
        typealias AllocFn = @convention(c) (AnyClass, Selector) -> Unmanaged<AnyObject>?
        let imp = unsafeBitCast(method_getImplementation(method), to: AllocFn.self)
        guard let allocated = imp(cls, allocSel) else {
            throw SourceDisplayError("Failed to allocate \(className).")
        }
        return allocated
    }

    private static func initPlain(_ className: String) throws -> AnyObject {
        let allocated = try allocInstance(className)
        let cls: AnyClass = NSClassFromString(className)!
        let initSel = NSSelectorFromString("init")
        guard let method = class_getInstanceMethod(cls, initSel) else {
            _ = allocated.takeRetainedValue()
            throw SourceDisplayError("Missing init on \(className).")
        }
        typealias InitFn = @convention(c) (Unmanaged<AnyObject>, Selector) -> Unmanaged<AnyObject>?
        let imp = unsafeBitCast(method_getImplementation(method), to: InitFn.self)
        guard let initialized = imp(allocated, initSel)?.takeRetainedValue() else {
            throw SourceDisplayError("Failed to initialize \(className).")
        }
        return initialized
    }

    private static func initWithObject(_ className: String, selector name: String, argument: AnyObject) throws -> AnyObject {
        let allocated = try allocInstance(className)
        let cls: AnyClass = NSClassFromString(className)!
        let sel = NSSelectorFromString(name)
        guard let method = class_getInstanceMethod(cls, sel) else {
            _ = allocated.takeRetainedValue()
            throw SourceDisplayError("Missing \(name) on \(className).")
        }
        typealias InitFn = @convention(c) (Unmanaged<AnyObject>, Selector, AnyObject) -> Unmanaged<AnyObject>?
        let imp = unsafeBitCast(method_getImplementation(method), to: InitFn.self)
        guard let initialized = imp(allocated, sel, argument)?.takeRetainedValue() else {
            throw SourceDisplayError("Failed to create \(className).")
        }
        return initialized
    }

    private static func initMode(width: UInt32, height: UInt32, refreshRate: Double) throws -> AnyObject {
        let allocated = try allocInstance("CGVirtualDisplayMode")
        let cls: AnyClass = NSClassFromString("CGVirtualDisplayMode")!
        let sel = NSSelectorFromString("initWithWidth:height:refreshRate:")
        guard let method = class_getInstanceMethod(cls, sel) else {
            _ = allocated.takeRetainedValue()
            throw SourceDisplayError("Missing CGVirtualDisplayMode initializer.")
        }
        typealias InitFn = @convention(c) (Unmanaged<AnyObject>, Selector, UInt32, UInt32, Double) -> Unmanaged<AnyObject>?
        let imp = unsafeBitCast(method_getImplementation(method), to: InitFn.self)
        guard let initialized = imp(allocated, sel, width, height, refreshRate)?.takeRetainedValue() else {
            throw SourceDisplayError("Failed to create CGVirtualDisplayMode.")
        }
        return initialized
    }

    private static func callVoidObject(_ target: AnyObject, _ selectorName: String, _ arg: AnyObject) throws {
        let sel = NSSelectorFromString(selectorName)
        guard let cls = object_getClass(target), let method = class_getInstanceMethod(cls, sel) else {
            throw SourceDisplayError("Missing selector \(selectorName).")
        }
        typealias Fn = @convention(c) (AnyObject, Selector, AnyObject) -> Void
        unsafeBitCast(method_getImplementation(method), to: Fn.self)(target, sel, arg)
    }

    private static func callVoidUInt32(_ target: AnyObject, _ selectorName: String, _ value: UInt32) throws {
        let sel = NSSelectorFromString(selectorName)
        guard let cls = object_getClass(target), let method = class_getInstanceMethod(cls, sel) else {
            throw SourceDisplayError("Missing selector \(selectorName).")
        }
        typealias Fn = @convention(c) (AnyObject, Selector, UInt32) -> Void
        unsafeBitCast(method_getImplementation(method), to: Fn.self)(target, sel, value)
    }

    private static func callVoidUInt(_ target: AnyObject, _ selectorName: String, _ value: UInt) throws {
        let sel = NSSelectorFromString(selectorName)
        guard let cls = object_getClass(target), let method = class_getInstanceMethod(cls, sel) else {
            throw SourceDisplayError("Missing selector \(selectorName).")
        }
        typealias Fn = @convention(c) (AnyObject, Selector, UInt) -> Void
        unsafeBitCast(method_getImplementation(method), to: Fn.self)(target, sel, value)
    }

    private static func callVoidCGSize(_ target: AnyObject, _ selectorName: String, _ size: CGSize) throws {
        let sel = NSSelectorFromString(selectorName)
        guard let cls = object_getClass(target), let method = class_getInstanceMethod(cls, sel) else {
            throw SourceDisplayError("Missing selector \(selectorName).")
        }
        typealias Fn = @convention(c) (AnyObject, Selector, CGSize) -> Void
        unsafeBitCast(method_getImplementation(method), to: Fn.self)(target, sel, size)
    }

    private static func callVoidCGPoint(_ target: AnyObject, _ selectorName: String, _ point: CGPoint) {
        let sel = NSSelectorFromString(selectorName)
        guard let cls = object_getClass(target), let method = class_getInstanceMethod(cls, sel) else { return }
        typealias Fn = @convention(c) (AnyObject, Selector, CGPoint) -> Void
        unsafeBitCast(method_getImplementation(method), to: Fn.self)(target, sel, point)
    }

    private static func setOptionalObject(_ target: AnyObject, _ selectorName: String, _ arg: AnyObject) -> Bool {
        let sel = NSSelectorFromString(selectorName)
        guard let cls = object_getClass(target), let method = class_getInstanceMethod(cls, sel) else { return false }
        typealias Fn = @convention(c) (AnyObject, Selector, AnyObject) -> Void
        unsafeBitCast(method_getImplementation(method), to: Fn.self)(target, sel, arg)
        return true
    }

    private static func callBoolObject(_ target: AnyObject, _ selectorName: String, _ arg: AnyObject) throws -> Bool {
        let sel = NSSelectorFromString(selectorName)
        guard let cls = object_getClass(target), let method = class_getInstanceMethod(cls, sel) else {
            throw SourceDisplayError("Missing selector \(selectorName).")
        }
        typealias Fn = @convention(c) (AnyObject, Selector, AnyObject) -> ObjCBool
        return unsafeBitCast(method_getImplementation(method), to: Fn.self)(target, sel, arg).boolValue
    }

    private static func getUInt32(_ target: AnyObject, _ selectorName: String) throws -> UInt32 {
        let sel = NSSelectorFromString(selectorName)
        guard let cls = object_getClass(target), let method = class_getInstanceMethod(cls, sel) else {
            throw SourceDisplayError("Missing selector \(selectorName).")
        }
        typealias Fn = @convention(c) (AnyObject, Selector) -> UInt32
        return unsafeBitCast(method_getImplementation(method), to: Fn.self)(target, sel)
    }

    func connect(_ mode: SourceDisplayMode,
                 ready: (UInt32, SourceDisplayMode) -> Bool,
                 configureDisplay: (UInt32, SourceDisplayMode) -> Void,
                 inspect: (UInt32) -> String,
                 pause: () -> Void) throws -> UInt32 {
        if currentDisplayID != nil && displayObject == nil {
            throw SourceDisplayError("Retry Disconnect Source to confirm removal of the previous virtual display.")
        }
        if let id = currentDisplayID, let currentMode, displayObject != nil {
            guard currentMode.width == mode.width, currentMode.height == mode.height else {
                throw SourceDisplayError("Disconnect the active macOS Native virtual display before changing its size.")
            }
            if ready(id, mode) { return id }
        }
        guard Self.isAvailable else {
            throw SourceDisplayError("macOS Native virtual display support is unavailable on this macOS version. Switch source provider to BetterDisplay.")
        }

        let descriptor = try Self.initPlain("CGVirtualDisplayDescriptor")
        try Self.callVoidObject(descriptor, "setName:", displayName as NSString)
        try Self.callVoidUInt32(descriptor, "setMaxPixelsWide:", UInt32(mode.width))
        try Self.callVoidUInt32(descriptor, "setMaxPixelsHigh:", UInt32(mode.height))
        try Self.callVoidCGSize(descriptor, "setSizeInMillimeters:", CGSize(width: Double(mode.width) * 0.28, height: Double(mode.height) * 0.28))
        Self.callVoidCGPoint(descriptor, "setRedPrimary:", CGPoint(x: 0.6400, y: 0.3300))
        Self.callVoidCGPoint(descriptor, "setGreenPrimary:", CGPoint(x: 0.3000, y: 0.6000))
        Self.callVoidCGPoint(descriptor, "setBluePrimary:", CGPoint(x: 0.1500, y: 0.0600))
        Self.callVoidCGPoint(descriptor, "setWhitePoint:", CGPoint(x: 0.3127, y: 0.3290))
        try Self.callVoidUInt32(descriptor, "setVendorID:", 0x4E34)
        try Self.callVoidUInt32(descriptor, "setProductID:", 0x0F4D)
        try Self.callVoidUInt32(descriptor, "setSerialNum:", serial)
        // Newer descriptors expose a second serial field. Both identify this same managed display.
        let modernSerial = class_getInstanceMethod(object_getClass(descriptor), NSSelectorFromString("setSerialNumber:")) != nil
        if modernSerial { try Self.callVoidUInt32(descriptor, "setSerialNumber:", serial) }
        let queue = DispatchQueue(label: "offhand.virtual-display")
        if !Self.setOptionalObject(descriptor, "setDispatchQueue:", queue as AnyObject) {
            _ = Self.setOptionalObject(descriptor, "setQueue:", queue as AnyObject)
        }

        let display = try Self.initWithObject("CGVirtualDisplay", selector: "initWithDescriptor:", argument: descriptor)
        let cgMode = try Self.initMode(width: UInt32(mode.width), height: UInt32(mode.height), refreshRate: 60.0)
        let settings = try Self.initPlain("CGVirtualDisplaySettings")
        try Self.callVoidUInt32(settings, "setHiDPI:", 0)
        // Apply the wide mode separately after WindowServer has processed
        // a conventional startup mode. Only ready(id, mode) may confirm the final source.
        if mode.width > 1920 && mode.height >= 1080 {
            let initial = try Self.initMode(width: 1920, height: 1080, refreshRate: 60)
            try Self.callVoidObject(settings, "setModes:", [initial] as NSArray)
            guard try Self.callBoolObject(display, "applySettings:", settings) else {
                throw SourceDisplayError("macOS declined the temporary 1920x1080 startup mode.")
            }
            // The production controller runs this on its serialised background operation.
            for _ in 0..<6 { pause() }
        }
        try Self.callVoidObject(settings, "setModes:", [cgMode] as NSArray)

        let applied = try Self.callBoolObject(display, "applySettings:", settings)
        let id = try Self.getUInt32(display, "displayID")
        guard applied, id != 0 else {
            throw SourceDisplayError("macOS could not apply the macOS Native virtual display settings (\(mode.resolution)).")
        }

        self.displayObject = display
        self.displayQueue = queue
        self.currentDisplayID = id
        self.currentMode = mode

        let started = ProcessInfo.processInfo.systemUptime
        var observation = NativeDisplayConfirmation()
        if observation.wait(ready: { ready(id, mode) }, online: { CGDisplayIsOnline(id) != 0 },
                            configure: { configureDisplay(id, mode) },
                            uptime: { ProcessInfo.processInfo.systemUptime }, pause: pause) { return id }

        let elapsed = Int((ProcessInfo.processInfo.systemUptime - started) * 1000)
        let snapshot = inspect(id) + " polls=\(observation.polls) waitedMs=\(elapsed) sawOnline=\(observation.sawOnline) modernSerial=\(modernSerial)"
        self.displayObject = nil
        self.displayQueue = nil
        self.currentDisplayID = nil
        self.currentMode = nil
        throw SourceDisplayError("macOS did not confirm the macOS Native virtual display at \(mode.resolution) (1x). [\(snapshot)]")
    }

    func disconnect(checkRemoval: (UInt32) throws -> Void,
                    online: (UInt32) -> Bool,
                    pause: () -> Void) throws {
        guard let id = currentDisplayID else { return }
        if displayObject != nil {
            try checkRemoval(id)
            displayObject = nil
            displayQueue = nil
        }

        let deadline = ProcessInfo.processInfo.systemUptime + 6
        for attempt in 0..<12 {
            if !online(id) {
                currentDisplayID = nil
                currentMode = nil
                return
            }
            if ProcessInfo.processInfo.systemUptime >= deadline { break }
            if attempt < 11 { pause() }
        }
        throw SourceDisplayError("macOS still lists the macOS Native virtual display. Wait a moment and retry Disconnect.")
    }
}
