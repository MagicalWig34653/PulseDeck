/// A receptacle of this Mac's own Thunderbolt router. `bus` pairs it with the PCIe root complex
/// that carries its tunnels (`acio<n>` ↔ `apciec<n>`).
public struct ThunderboltPortRecord: Hashable, Sendable {
    public var id: UInt64
    public var bus: Int
    public var receptacle: Int
    public var maximum: USBSpeed?
    public var devices: [ThunderboltDeviceRecord]

    public init(id: UInt64, bus: Int, receptacle: Int, maximum: USBSpeed?, devices: [ThunderboltDeviceRecord]) {
        self.id = id
        self.bus = bus
        self.receptacle = receptacle
        self.maximum = maximum
        self.devices = devices
    }
}

/// An external router: enclosure, dock or display. `link` is the rate of its upstream link.
public struct ThunderboltDeviceRecord: Hashable, Sendable {
    public var id: UInt64
    public var name: String
    public var vendor: String?
    public var version: Int
    public var link: USBSpeed?
    public var devices: [ThunderboltDeviceRecord]

    public init(id: UInt64, name: String, vendor: String?, version: Int, link: USBSpeed?, devices: [ThunderboltDeviceRecord] = []) {
        self.id = id
        self.name = name
        self.vendor = vendor
        self.version = version
        self.link = link
        self.devices = devices
    }
}

/// A PCIe endpoint behind a tunnel.
public struct TunneledDeviceRecord: Hashable, Sendable {
    public var id: UInt64
    public var bus: Int
    public var name: String
    public var classCode: Int
    public var bsdName: String?
    public var pcieGeneration: Int?
    public var pcieLanes: Int?

    public init(id: UInt64, bus: Int, name: String, classCode: Int, bsdName: String? = nil, pcieGeneration: Int? = nil, pcieLanes: Int? = nil) {
        self.id = id
        self.bus = bus
        self.name = name
        self.classCode = classCode
        self.bsdName = bsdName
        self.pcieGeneration = pcieGeneration
        self.pcieLanes = pcieLanes
    }
}

public enum ThunderboltTree {
    /// Port nodes in receptacle order. Tunneled PCIe devices and USB controllers hang below the
    /// bus's device when it has exactly one; with several (a chain) or none, the registry does
    /// not say which of them they belong to, so they stay on the port.
    public static func nodes(ports: [ThunderboltPortRecord], devices: [TunneledDeviceRecord], controllers: [(bus: Int, node: USBNode)]) -> [USBNode] {
        ports.sorted { $0.receptacle < $1.receptacle }.map { port in
            var tunneled = controllers.filter { $0.bus == port.bus }.map(\.node)
            tunneled += devices.filter { $0.bus == port.bus }.map(node(for:))
            var children = port.devices.map(node(for:))
            if children.count == 1, port.devices[0].devices.isEmpty {
                children[0].children += tunneled
            } else {
                children += tunneled
            }
            var result = USBNode(id: port.id, kind: .port, name: "", children: children)
            result.receptacle = port.receptacle
            result.maximumSpeed = port.maximum
            return result
        }
    }

    private static func node(for device: ThunderboltDeviceRecord) -> USBNode {
        var result = USBNode(id: device.id, kind: .thunderboltDevice, name: device.name, vendor: device.vendor, speed: device.link, children: device.devices.map(node(for:)))
        result.thunderboltGeneration = ThunderboltGeneration(version: device.version)
        return result
    }

    private static func node(for device: TunneledDeviceRecord) -> USBNode {
        var result = USBNode(id: device.id, kind: .pcieDevice, name: device.name)
        result.classCode = device.classCode
        result.bsdName = device.bsdName
        result.pcieGeneration = device.pcieGeneration
        result.pcieLanes = device.pcieLanes
        return result
    }
}
