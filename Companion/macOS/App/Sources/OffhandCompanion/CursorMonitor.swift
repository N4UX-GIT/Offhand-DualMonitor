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

    private static func read(_ service: io_service_t) -> Self? {
        func property(_ key: String) -> Any? {
            IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }
        if let display = property("DisplayAttributes") as? [String: Any],
           let product = display["ProductAttributes"] as? [String: Any] {
            return Self(attributes: product)
        }
        guard let vendor = property("DisplayVendorID") as? NSNumber,
              let product = property("DisplayProductID") as? NSNumber else { return nil }
        return Self(vendor: vendor.uint32Value, product: product.uint32Value,
                    serial: (property("DisplaySerialNumber") as? NSNumber)?.uint32Value ?? 0)
    }

    // Read only for a confirmed loss, never on the projection or input hot path.
    private static func connected() -> Set<Self> {
        var records = Set<Self>()
        for name in ["AppleCLCD2", "IOMobileFramebufferShim", "IODisplay"] {
            var iterator: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(name), &iterator) == KERN_SUCCESS
            else { continue }
            defer { IOObjectRelease(iterator) }
            while true {
                let service = IOIteratorNext(iterator)
                if service == 0 { break }
                defer { IOObjectRelease(service) }
                if let record = read(service) { records.insert(record) }
            }
        }
        return records
    }

    static func physicalIDs(_ ids: Set<CGDirectDisplayID>) -> Set<CGDirectDisplayID> {
        let records = connected()
        let pairs = ids.compactMap { id -> (CGDirectDisplayID, Self)? in
            guard let key = Self(vendor: CGDisplayVendorNumber(id), product: CGDisplayModelNumber(id),
                                 serial: CGDisplaySerialNumber(id)) else { return nil }
            return (id, key)
        }
        let builtIn = ids.filter { CGDisplayIsBuiltin($0) != 0 }
        return builtIn.union(matching(Dictionary(uniqueKeysWithValues: pairs), records: records))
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
