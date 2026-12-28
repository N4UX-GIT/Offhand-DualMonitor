import AppKit
import IOKit

/// Virtual displays can have a vendor, product, serial and a persistent UUID.
/// Require a built-in panel or corroborating monitor data from a display driver.
struct CursorMonitor: Hashable {
    let vendor, product, serial: UInt32

    init?(vendor: UInt32, product: UInt32, serial: UInt32) {
        guard vendor != 0, vendor != .max, product != 0, product != .max, serial != .max else { return nil }
        self.vendor = vendor
        self.product = product
        self.serial = serial
    }

    init?(attributes: [String: Any]) {
        guard let vendor = attributes["LegacyManufacturerID"] as? NSNumber,
              let product = attributes["ProductID"] as? NSNumber else { return nil }
        self.init(vendor: vendor.uint32Value, product: product.uint32Value,
                  serial: (attributes["SerialNumber"] as? NSNumber)?.uint32Value ?? 0)
    }

    struct Model: Hashable {
        let vendor, product: UInt32
    }

    var model: Model { Model(vendor: vendor, product: product) }

    // Different driver classes can expose the same panel. A service count
    // is never a monitor count. Text serials cannot be joined to a Quartz ID.
    struct Registry {
        var keys = Set<CursorMonitor>()
        var scans: [String] = []
        private(set) var textSerials: [Model: Set<String>] = [:]

        mutating func add(_ key: CursorMonitor, text: String? = nil) {
            keys.insert(key)
            if let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                textSerials[key.model, default: []].insert(value)
            }
        }
    }

    private static func read(_ service: io_service_t, diagnostics: Bool, into records: inout Registry) -> Bool {
        func property(_ key: String) -> Any? {
            IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }
        if let display = property("DisplayAttributes") as? [String: Any],
           let product = display["ProductAttributes"] as? [String: Any] {
            guard let key = Self(attributes: product) else { return false }
            records.add(key, text: diagnostics ? product["AlphanumericSerialNumber"] as? String : nil)
            return true
        }
        guard let vendor = property("DisplayVendorID") as? NSNumber,
              let product = property("DisplayProductID") as? NSNumber,
              let key = Self(vendor: vendor.uint32Value, product: product.uint32Value,
                             serial: (property("DisplaySerialNumber") as? NSNumber)?.uint32Value ?? 0)
        else { return false }
        records.add(key)
        return true
    }

    // Only on confirmed loss or an explicit diagnostic copy, never on a timer.
    private static func connected(diagnostics: Bool) -> Registry {
        var records = Registry()
        for name in ["AppleCLCD2", "IOMobileFramebufferShim", "IODisplay"] {
            var iterator: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(name), &iterator) == KERN_SUCCESS
            else {
                if diagnostics { records.scans.append("\(name)=unavailable") }
                continue
            }
            defer { IOObjectRelease(iterator) }
            var seen = 0, parsed = 0
            while true {
                let service = IOIteratorNext(iterator)
                if service == 0 { break }
                defer { IOObjectRelease(service) }
                seen += 1
                if read(service, diagnostics: diagnostics, into: &records) { parsed += 1 }
            }
            if diagnostics { records.scans.append("\(name)=\(parsed)/\(seen)") }
        }
        return records
    }

    struct Inventory {
        let keys: [CGDirectDisplayID: CursorMonitor]
        let builtIn: Set<CGDirectDisplayID>
        let registry: Registry

        var physicalIDs: Set<CGDirectDisplayID> {
            builtIn.union(CursorMonitor.matching(keys, records: registry.keys))
        }
    }

    static func inventory(_ ids: Set<CGDirectDisplayID>, diagnostics: Bool = false) -> Inventory {
        let records = connected(diagnostics: diagnostics)
        let pairs = ids.compactMap { id -> (CGDirectDisplayID, Self)? in
            guard let key = Self(vendor: CGDisplayVendorNumber(id), product: CGDisplayModelNumber(id),
                                 serial: CGDisplaySerialNumber(id)) else { return nil }
            return (id, key)
        }
        let builtIn = ids.filter { CGDisplayIsBuiltin($0) != 0 }
        return Inventory(keys: Dictionary(uniqueKeysWithValues: pairs), builtIn: builtIn, registry: records)
    }

    static func physicalIDs(_ ids: Set<CGDirectDisplayID>) -> Set<CGDirectDisplayID> {
        inventory(ids).physicalIDs
    }

    static func matching(_ keys: [CGDirectDisplayID: Self], records: Set<Self>) -> Set<CGDirectDisplayID> {
        // Unknown serial numbers are common. Never guess between duplicates.
        Set(keys.compactMap { id, key in
            guard records.contains(key), !keys.contains(where: { $0.key != id && $0.value == key })
            else { return nil }
            return id
        })
    }
}
