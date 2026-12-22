import Testing
@testable import PulseDeckCore

@Suite("Link speeds per connection type")
struct LinkSpeedTests {
    @Test func usb2() {
        #expect(USBSpeed(linkBitsPerSecond: 480_000_000, connectionSpeed: 3, deviceSpeed: 2) == .high)
        #expect(USBSpeed(linkBitsPerSecond: nil, connectionSpeed: 3, deviceSpeed: nil) == .high)
        #expect(USBSpeed(linkBitsPerSecond: nil, connectionSpeed: nil, deviceSpeed: 2) == .high)
        #expect(USBSpeed(linkBitsPerSecond: nil, connectionSpeed: 1, deviceSpeed: nil) == .full)
        #expect(USBSpeed(linkBitsPerSecond: nil, connectionSpeed: 2, deviceSpeed: nil) == .low)
    }

    /// The values the 10 Gbit/s LAN adapter of the reference Mac reports: `USBSpeed` = 5
    /// (`tIOUSBHostConnectionSpeed`), `Device Speed` = 4. Reading `USBSpeed` as `USBDeviceSpeed`
    /// showed it as 20 Gbit/s.
    @Test func usb3() {
        #expect(USBSpeed(linkBitsPerSecond: 10_000_000_000, connectionSpeed: 5, deviceSpeed: 4) == .superSpeedPlus)
        #expect(USBSpeed(linkBitsPerSecond: nil, connectionSpeed: 4, deviceSpeed: nil) == .superSpeed)
        #expect(USBSpeed(linkBitsPerSecond: nil, connectionSpeed: 5, deviceSpeed: nil) == .superSpeedPlus)
        #expect(USBSpeed(linkBitsPerSecond: nil, connectionSpeed: 6, deviceSpeed: nil) == .superSpeedPlusBy2)
        #expect(USBSpeed(linkBitsPerSecond: nil, connectionSpeed: 0, deviceSpeed: nil) == nil)
        #expect(USBSpeed(linkBitsPerSecond: nil, connectionSpeed: 7, deviceSpeed: nil) == nil)
    }

    /// `Current Link Speed` 4 (20 Gbit/s per lane) × 2 lanes, as for the ASMedia 246x enclosure
    /// that System Information lists as USB4, 40 Gb/s.
    @Test func usb4() {
        #expect(USBSpeed(thunderboltLinkSpeed: 4, width: 2) == .usb4Gbps40)
        #expect(USBSpeed(thunderboltLinkSpeed: 8, width: 2) == .usb4Gbps20)
        #expect(USBSpeed.usb4Gbps40.bitsPerSecond == 40_000_000_000)
        #expect(USBSpeed.usb4Gbps40 > .superSpeedPlusBy2)
    }

    @Test func thunderbolt() {
        #expect(USBSpeed(thunderboltLinkSpeed: 2, width: 2) == .usb4Gbps80)
        #expect(USBSpeed(thunderboltLinkSpeed: 2, width: 4) == .usb4Gbps120)
        #expect(USBSpeed(thunderboltLinkSpeed: 0, width: 0) == nil)
        #expect(USBSpeed.maximum(thunderboltSupportedSpeeds: 14) == .usb4Gbps120)
        #expect(USBSpeed.maximum(thunderboltSupportedSpeeds: 12) == .usb4Gbps40)
        #expect(ThunderboltGeneration(version: 3) == .thunderbolt3)
        #expect(ThunderboltGeneration(version: 32) == .usb4)
    }
}

@Suite("Thunderbolt tree")
struct ThunderboltTreeTests {
    private let enclosure = ThunderboltDeviceRecord(id: 20, name: "246x", vendor: "ASMedia", version: 32, link: .usb4Gbps40)
    private let drive = TunneledDeviceRecord(id: 30, bus: 1, name: "Samsung SSD 970 EVO 500GB", classCode: 0x010802, bsdName: "disk6", pcieGeneration: 3, pcieLanes: 4)

    private func ports(_ devices: [ThunderboltDeviceRecord]) -> [ThunderboltPortRecord] {
        [
            ThunderboltPortRecord(id: 11, bus: 1, receptacle: 2, maximum: .usb4Gbps120, devices: devices),
            ThunderboltPortRecord(id: 10, bus: 0, receptacle: 1, maximum: .usb4Gbps120, devices: []),
        ]
    }

    @Test func tunneledDriveSitsUnderItsEnclosureOnTheUSB4Port() throws {
        let nodes = ThunderboltTree.nodes(ports: ports([enclosure]), devices: [drive], controllers: [])
        #expect(nodes.map(\.receptacle) == [1, 2])
        #expect(nodes[0].children.isEmpty)
        #expect(nodes[1].kind == .port)
        #expect(nodes[1].speed == nil)
        let box = try #require(nodes[1].children.first)
        #expect(box.kind == .thunderboltDevice)
        #expect(box.speed == .usb4Gbps40)
        #expect(box.thunderboltGeneration == .usb4)
        let disk = try #require(box.children.first)
        #expect(disk.kind == .pcieDevice)
        #expect(disk.bsdName == "disk6")
        #expect(disk.isNVMe)
        // Enclosure counts as a device, the drive inside it does not count twice.
        #expect(nodes[1].deviceCount == 1)
    }

    @Test func tunneledUSBControllerMovesUnderTheDock() throws {
        let stick = USBNode(id: 41, kind: .device, name: "Stick", speed: .superSpeed)
        let controller = USBNode(id: 40, kind: .controller, name: "XHCI", children: [stick])
        let nodes = ThunderboltTree.nodes(ports: ports([enclosure]), devices: [], controllers: [(bus: 1, node: controller)])
        #expect(nodes[1].children.first?.children.map(\.id) == [40])
    }

    /// With several devices on one bus the tunnel cannot be attributed; nothing is guessed.
    @Test func ambiguousTunnelStaysOnThePort() {
        var dock = ThunderboltDeviceRecord(id: 21, name: "Dock", vendor: nil, version: 3, link: .usb4Gbps40)
        dock.devices = [enclosure]
        let nodes = ThunderboltTree.nodes(ports: ports([dock]), devices: [drive], controllers: [])
        #expect(nodes[1].children.map(\.id) == [21, 30])
    }
}
