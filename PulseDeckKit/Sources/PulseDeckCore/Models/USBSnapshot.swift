/// Negotiated link rate. The USB cases use `USBDeviceSpeed` as raw value (low = 0 …
/// super-plus-by-2 = 5); the `usb4` cases are the rates only USB4 / Thunderbolt links reach.
public enum USBSpeed: Int, Hashable, Sendable, Comparable {
    case low = 0
    case full = 1
    case high = 2
    case superSpeed = 3
    case superSpeedPlus = 4
    case superSpeedPlusBy2 = 5
    case usb4Gbps20 = 100
    case usb4Gbps40 = 101
    case usb4Gbps80 = 102
    case usb4Gbps120 = 103

    /// From the IORegistry keys of an `IOUSBHostDevice`, most direct first: `UsbLinkSpeed`
    /// (bit/s), `USBSpeed` (`tIOUSBHostConnectionSpeed`: none 0, full 1, low 2, high 3 … by-2 6,
    /// which is *not* the `USBDeviceSpeed` numbering), `Device Speed` (`USBDeviceSpeed`).
    public init?(linkBitsPerSecond: Int?, connectionSpeed: Int?, deviceSpeed: Int?) {
        let usbRates: [USBSpeed] = [.low, .full, .high, .superSpeed, .superSpeedPlus, .superSpeedPlusBy2]
        let connectionSpeeds: [Int: USBSpeed] = [1: .full, 2: .low, 3: .high, 4: .superSpeed, 5: .superSpeedPlus, 6: .superSpeedPlusBy2]
        if let linkBitsPerSecond, let match = usbRates.first(where: { $0.bitsPerSecond == UInt64(clamping: linkBitsPerSecond) }) {
            self = match
        } else if let connectionSpeed, let match = connectionSpeeds[connectionSpeed] {
            self = match
        } else if let deviceSpeed, let match = USBSpeed(rawValue: deviceSpeed), usbRates.contains(match) {
            self = match
        } else {
            return nil
        }
    }

    /// From a Thunderbolt lane adapter's `Current Link Speed` and `Current Link Width`, which use
    /// the USB4 lane adapter encoding: speed 8 / 4 / 2 = 10 / 20 / 40 Gbit/s per lane; width
    /// 1 = one lane, 2 = two, 4 = three transmit lanes, 8 = three receive lanes (asymmetric).
    public init?(thunderboltLinkSpeed speed: Int, width: Int) {
        let perLane = [8: 10, 4: 20, 2: 40]
        let lanes = [1: 1, 2: 2, 4: 3, 8: 3]
        guard let gigabits = perLane[speed], let count = lanes[width] else { return nil }
        switch gigabits * count {
        case ...20: self = .usb4Gbps20
        case ...40: self = .usb4Gbps40
        case ...80: self = .usb4Gbps80
        default: self = .usb4Gbps120
        }
    }

    /// Fastest rate of a port from its `Supported Link Speed` bit mask, as System Information
    /// states it ("Up to 120 Gb/s" for 40 Gbit/s lanes, which can run asymmetric).
    public static func maximum(thunderboltSupportedSpeeds mask: Int) -> USBSpeed? {
        if mask & 2 != 0 { return .usb4Gbps120 }
        if mask & 4 != 0 { return .usb4Gbps40 }
        if mask & 8 != 0 { return .usb4Gbps20 }
        return nil
    }

    /// Signalling rate of the link.
    public var bitsPerSecond: UInt64 {
        switch self {
        case .low: 1_500_000
        case .full: 12_000_000
        case .high: 480_000_000
        case .superSpeed: 5_000_000_000
        case .superSpeedPlus: 10_000_000_000
        case .superSpeedPlusBy2, .usb4Gbps20: 20_000_000_000
        case .usb4Gbps40: 40_000_000_000
        case .usb4Gbps80: 80_000_000_000
        case .usb4Gbps120: 120_000_000_000
        }
    }

    /// "USB 2.0 High Speed", "USB 3.2 Gen 2" …
    public var name: String {
        switch self {
        case .low: "USB 1.1 Low Speed"
        case .full: "USB 1.1 Full Speed"
        case .high: "USB 2.0 High Speed"
        case .superSpeed: "USB 3.2 Gen 1"
        case .superSpeedPlus: "USB 3.2 Gen 2"
        case .superSpeedPlusBy2: "USB 3.2 Gen 2×2"
        case .usb4Gbps20, .usb4Gbps40, .usb4Gbps80, .usb4Gbps120: "USB4 / Thunderbolt"
        }
    }

    public static func < (lhs: USBSpeed, rhs: USBSpeed) -> Bool {
        (lhs.bitsPerSecond, lhs.rawValue) < (rhs.bitsPerSecond, rhs.rawValue)
    }
}

/// Which protocol an attached Thunderbolt-plane device speaks, from its `Thunderbolt Version`.
public enum ThunderboltGeneration: Hashable, Sendable {
    case thunderbolt3
    case usb4

    public init(version: Int) {
        // USB4 routers report the USB4 version byte (0x20 = 1.0, 0x40 = 2.0).
        self = version >= 0x20 ? .usb4 : .thunderbolt3
    }
}

/// One node of the USB tree: a host controller (bus), a hub or a device.
public struct USBNode: Hashable, Sendable, Identifiable {
    public enum Kind: Hashable, Sendable {
        case controller
        case hub
        case device
        /// A USB4 / Thunderbolt receptacle of this Mac.
        case port
        /// A device on the Thunderbolt plane (enclosure, dock, display).
        case thunderboltDevice
        /// A PCIe function tunneled over USB4 / Thunderbolt (NVMe drive, network chip …).
        case pcieDevice
    }

    /// IORegistry entry ID.
    public var id: UInt64
    public var kind: Kind
    public var name: String
    public var vendor: String?
    public var vendorID: Int?
    public var productID: Int?
    /// `locationID`, identifies bus and port path.
    public var locationID: UInt32?
    /// Negotiated link speed of this device's upstream link — the most it can transfer. For a
    /// hub, its children share this bandwidth.
    public var speed: USBSpeed?
    /// Power the device requested and was granted, in milliamps at 5 V (IORegistry; undocumented;
    /// allocated, not measured — L‑12).
    public var allocatedMilliamps: Int?
    /// Current the port can supply, in milliamps (IORegistry port limit; undocumented).
    public var portCurrentLimitMilliamps: Int?
    public var children: [USBNode]
    /// Ports: the receptacle number System Information shows, and the port's fastest rate.
    public var receptacle: Int?
    public var maximumSpeed: USBSpeed?
    public var thunderboltGeneration: ThunderboltGeneration?
    /// Tunneled PCIe devices: PCI class code, disk and PCIe link.
    public var classCode: Int?
    public var bsdName: String?
    public var pcieGeneration: Int?
    public var pcieLanes: Int?

    /// PCI class 01 (mass storage), subclass 08 (non-volatile memory).
    public var isNVMe: Bool { classCode.map { $0 >> 8 == 0x0108 } ?? false }

    public init(id: UInt64, kind: Kind, name: String, vendor: String? = nil, vendorID: Int? = nil, productID: Int? = nil, locationID: UInt32? = nil, speed: USBSpeed? = nil, allocatedMilliamps: Int? = nil, portCurrentLimitMilliamps: Int? = nil, children: [USBNode] = []) {
        self.id = id
        self.kind = kind
        self.name = name
        self.vendor = vendor
        self.vendorID = vendorID
        self.productID = productID
        self.locationID = locationID
        self.speed = speed
        self.allocatedMilliamps = allocatedMilliamps
        self.portCurrentLimitMilliamps = portCurrentLimitMilliamps
        self.children = children
    }

    /// USB bus voltage, used to express allocated current as power.
    public static let busVoltage = 5.0

    /// Allocated power in watts (`allocatedMilliamps` × 5 V).
    public var allocatedWatts: Double? {
        allocatedMilliamps.map { Double($0) / 1_000 * Self.busVoltage }
    }

    /// Sum of allocated power of this node and everything below it.
    public var totalAllocatedMilliamps: Int? {
        let own = allocatedMilliamps
        let below = children.compactMap(\.totalAllocatedMilliamps)
        if own == nil && below.isEmpty { return nil }
        return (own ?? 0) + below.reduce(0, +)
    }

    /// Fastest link among this node's devices (for a controller: the bus's fastest port in use).
    public var fastestSpeed: USBSpeed? {
        ([speed] + children.map(\.fastestSpeed)).compactMap { $0 }.max()
    }

    /// Number of attached devices (not hubs, controllers, ports or functions inside a box) in this subtree.
    public var deviceCount: Int {
        (kind == .device || kind == .thunderboltDevice ? 1 : 0) + children.reduce(0) { $0 + $1.deviceCount }
    }
}

public struct USBSnapshot: Hashable, Sendable {
    /// Host controllers (buses) with their hubs and devices.
    public var controllers: [USBNode]
    /// USB4 / Thunderbolt receptacles with what is attached to them.
    public var thunderboltPorts: [USBNode]

    public init(controllers: [USBNode], thunderboltPorts: [USBNode] = []) {
        self.controllers = controllers
        self.thunderboltPorts = thunderboltPorts
    }
}
