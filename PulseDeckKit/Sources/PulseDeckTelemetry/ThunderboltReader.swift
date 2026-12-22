#if os(macOS)
import Foundation
import IOKit
import PulseDeckCore

/// USB4 / Thunderbolt ports, the routers attached to them and the PCIe devices tunneled to them,
/// from the `IOService` plane. The property names are undocumented (TECHNICAL_LIMITATIONS.md
/// L‑15); missing ones leave the value out instead of guessing.
///
/// A host router (`Depth` 0) sits below `acio<n>`, the PCIe root complex of its tunnels is
/// `apciec<n>`: the shared number pairs ports with tunneled devices.
enum ThunderboltReader {
    private static let switchClass = "IOThunderboltSwitch"
    /// `Adapter Type` of a lane adapter (a physical Thunderbolt port).
    private static let laneAdapterType = 1
    /// PCI base class of bridges: the tunnel's own plumbing, not a device.
    private static let bridgeBaseClass = 0x06
    private static let storageBaseClass = 0x01

    static func ports() -> [ThunderboltPortRecord] {
        var records: [ThunderboltPortRecord] = []
        forEachService(of: switchClass) { router in
            guard number(router, "Depth") == 0, let bus = ancestorIndex(of: router, prefix: "acio") else { return }
            var seen: Set<Int> = []
            forEachChild(of: router) { port in
                // Both lanes of a receptacle carry its `Socket ID`; the first one has the link.
                guard number(port, "Adapter Type") == laneAdapterType,
                      let receptacle = (property(port, "Socket ID") as? String).flatMap(Int.init),
                      seen.insert(receptacle).inserted else { return }
                records.append(ThunderboltPortRecord(
                    id: registryID(port),
                    bus: bus,
                    receptacle: receptacle,
                    maximum: number(port, "Supported Link Speed").flatMap(USBSpeed.maximum(thunderboltSupportedSpeeds:)),
                    devices: devices(below: port, link: link(of: port))
                ))
            }
        }
        return records
    }

    /// Routers below a lane adapter. `link` is the host side adapter's negotiated rate.
    private static func devices(below entry: io_registry_entry_t, link upstream: USBSpeed?) -> [ThunderboltDeviceRecord] {
        var records: [ThunderboltDeviceRecord] = []
        forEachChild(of: entry) { child in
            if IOObjectConformsTo(child, switchClass) != 0 {
                var nested: [ThunderboltDeviceRecord] = []
                forEachChild(of: child) { port in
                    nested += devices(below: port, link: link(of: port))
                }
                records.append(ThunderboltDeviceRecord(
                    id: registryID(child),
                    name: property(child, "Device Model Name") as? String ?? "Thunderbolt device",
                    vendor: property(child, "Device Vendor Name") as? String,
                    version: number(child, "Thunderbolt Version") ?? 0,
                    link: upstream,
                    devices: nested
                ))
            } else {
                records += devices(below: child, link: upstream)
            }
        }
        return records
    }

    private static func link(of port: io_registry_entry_t) -> USBSpeed? {
        guard let speed = number(port, "Current Link Speed"), let width = number(port, "Current Link Width") else { return nil }
        return USBSpeed(thunderboltLinkSpeed: speed, width: width)
    }

    // MARK: - Tunneled PCIe

    /// The bus number if `entry` sits behind a tunnel's PCIe root complex.
    static func tunnelBus(of entry: io_registry_entry_t) -> Int? {
        ancestorIndex(of: entry, prefix: "apciec")
    }

    static func tunneledDevices() -> [TunneledDeviceRecord] {
        var records: [TunneledDeviceRecord] = []
        forEachService(of: "IOPCIDevice") { device in
            guard property(device, "IOPCITunnelled") as? Bool == true,
                  let classCode = classCode(of: device), classCode >> 16 != bridgeBaseClass,
                  let bus = tunnelBus(of: device) else { return }
            // PCI class 0x0c03 is a USB controller: it appears with its devices via the USB plane.
            guard classCode >> 8 != 0x0c03 else { return }
            let isStorage = classCode >> 16 == storageBaseClass
            // PCIe Link Status register: speed in bits 0–3, width in bits 4–9.
            let status = number(device, "IOPCIExpressLinkStatus")
            records.append(TunneledDeviceRecord(
                id: registryID(device),
                bus: bus,
                name: descendant(device, "Model Number") as? String ?? (property(device, "model") as? Data).map(text) ?? name(of: device),
                classCode: classCode,
                bsdName: isStorage ? descendant(device, "BSD Name") as? String : nil,
                pcieGeneration: status.map { $0 & 0xF },
                pcieLanes: status.map { ($0 >> 4) & 0x3F }
            ))
        }
        return records
    }

    /// `class-code` is 4 bytes, little endian: base class, subclass, programming interface.
    private static func classCode(of entry: io_registry_entry_t) -> Int? {
        guard let data = property(entry, "class-code") as? Data, data.count >= 3 else { return nil }
        let bytes = [UInt8](data)
        return Int(bytes[2]) << 16 | Int(bytes[1]) << 8 | Int(bytes[0])
    }

    // MARK: - IORegistry helpers

    private static func forEachService(of className: String, _ body: (io_registry_entry_t) -> Void) {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(className), &iterator) == KERN_SUCCESS else { return }
        drain(iterator, body)
    }

    private static func forEachChild(of entry: io_registry_entry_t, _ body: (io_registry_entry_t) -> Void) {
        var iterator: io_iterator_t = 0
        guard IORegistryEntryGetChildIterator(entry, kIOServicePlane, &iterator) == KERN_SUCCESS else { return }
        drain(iterator, body)
    }

    private static func drain(_ iterator: io_iterator_t, _ body: (io_registry_entry_t) -> Void) {
        defer { IOObjectRelease(iterator) }
        while true {
            let entry = IOIteratorNext(iterator)
            guard entry != 0 else { break }
            body(entry)
            IOObjectRelease(entry)
        }
    }

    /// `<n>` of the closest `IOService` ancestor (or the entry itself) named `<prefix><n>`.
    private static func ancestorIndex(of entry: io_registry_entry_t, prefix: String) -> Int? {
        var current = entry
        IOObjectRetain(current)
        while current != 0 {
            let name = name(of: current)
            if name.hasPrefix(prefix), let index = Int(name.dropFirst(prefix.count)) {
                IOObjectRelease(current)
                return index
            }
            var parent: io_registry_entry_t = 0
            let result = IORegistryEntryGetParentEntry(current, kIOServicePlane, &parent)
            IOObjectRelease(current)
            current = result == KERN_SUCCESS ? parent : 0
        }
        return nil
    }

    private static func registryID(_ entry: io_registry_entry_t) -> UInt64 {
        var id: UInt64 = 0
        IORegistryEntryGetRegistryEntryID(entry, &id)
        return id
    }

    private static func name(of entry: io_registry_entry_t) -> String {
        var buffer = [CChar](repeating: 0, count: MemoryLayout<io_name_t>.size)
        guard IORegistryEntryGetName(entry, &buffer) == KERN_SUCCESS else { return "" }
        return text(Data(buffer.map { UInt8(bitPattern: $0) }))
    }

    private static func text(_ data: Data) -> String {
        String(decoding: data.prefix { $0 != 0 }, as: UTF8.self)
    }

    private static func property(_ entry: io_registry_entry_t, _ key: String) -> Any? {
        IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    private static func descendant(_ entry: io_registry_entry_t, _ key: String) -> Any? {
        IORegistryEntrySearchCFProperty(entry, kIOServicePlane, key as CFString, kCFAllocatorDefault, IOOptionBits(kIORegistryIterateRecursively))
    }

    private static func number(_ entry: io_registry_entry_t, _ key: String) -> Int? {
        (property(entry, key) as? NSNumber)?.intValue
    }
}
#endif
