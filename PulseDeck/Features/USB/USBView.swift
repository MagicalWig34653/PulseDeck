import PulseDeckCore
import SwiftUI

/// USB section: the USB tree as a diagram — this Mac, its USB4 / Thunderbolt ports, its buses (host controllers), hubs and
/// devices — with each link's negotiated speed (the most that device can transfer; devices
/// behind a hub share its link) and the bus power each device was allocated. macOS does not
/// measure per-port power (TECHNICAL_LIMITATIONS.md L‑12), so the section shows allocations and
/// says so. The tree is read only while the section is visible.
struct USBView: View {
    @Environment(AppState.self) private var appState

    private var state: MetricState<USBSnapshot>? { appState.latestSnapshot?.usb }
    /// The live tree, or the last one while the first sample of this visit is pending.
    private var snapshot: USBSnapshot? { state?.value ?? appState.latestUSB }

    var body: some View {
        Group {
            switch PagePhase.usb(state, hasSnapshot: snapshot != nil) {
            case .unavailable(let reason):
                ContentUnavailableView {
                    Label("USB", systemImage: AppSection.usb.systemImage)
                } description: {
                    Group {
                        Text("Not Available")
                        Text(reason.explanation)
                    }
                    .foregroundStyle(.readableSecondary)
                }
            case .content, .empty:
                if let snapshot {
                    content(snapshot)
                }
            case .loading:
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(Text(AppSection.usb.title))
    }

    private func content(_ snapshot: USBSnapshot) -> some View {
        // Vertical page; only the diagram scrolls sideways when it is wider than the window. (A
        // two-axis scroll view centres content smaller than the viewport.)
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 20) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 28) {
                        deviceTotals(snapshot)
                        linkTotals(snapshot)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 28) { deviceTotals(snapshot) }
                        HStack(spacing: 28) { linkTotals(snapshot) }
                    }
                }

                ScrollView(.horizontal) {
                    USBTreeDiagram(snapshot: snapshot)
                        .padding(.vertical, 4)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)

                SpeedLegend()

                SourceNote(text: "Power is the bus power each device requested and was allocated at 5 V (undocumented IORegistry value “UsbPowerSinkAllocation”) — not a measurement. Devices with their own power supply and USB‑C Power Delivery beyond 5 V are not included. Link speed is the negotiated maximum, not current traffic. USB4 / Thunderbolt ports and the devices tunneled through them are read from undocumented IORegistry values.")
                    .frame(maxWidth: 720, alignment: .leading)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func deviceTotals(_ snapshot: USBSnapshot) -> some View {
        summary("Devices", snapshot.devicesDescription)
        summary("Buses", "\(snapshot.controllers.count)")
    }

    @ViewBuilder
    private func linkTotals(_ snapshot: USBSnapshot) -> some View {
        summary("Allocated Power", Self.allocatedPower(snapshot) ?? AppState.placeholder,
                help: "Bus power the Mac granted to all USB devices together.")
        summary("Fastest Link", (snapshot.thunderboltPorts + snapshot.controllers).compactMap(\.fastestSpeed).max()?.summaryName ?? AppState.placeholder)
    }

    private func summary(_ label: LocalizedStringResource, _ value: String, help: LocalizedStringResource? = nil) -> some View {
        StatisticView(label: label, value: .available(value), help: help)
            .fixedSize()
    }

    private static func allocatedPower(_ snapshot: USBSnapshot) -> String? {
        let milliamps = snapshot.controllers.compactMap(\.totalAllocatedMilliamps)
        guard !milliamps.isEmpty else { return nil }
        return USBNode(id: 0, kind: .device, name: "", allocatedMilliamps: milliamps.reduce(0, +)).allocatedPowerText
    }
}

/// The tree drawn left to right with `TreeLayout`: cards for nodes, curved connectors coloured
/// by link speed, and the speed written on each device's link.
private struct USBTreeDiagram: View {
    let snapshot: USBSnapshot

    private static let cardSize = CGSize(width: 210, height: 62)
    private static let columnGap: CGFloat = 76
    private static let rowGap: CGFloat = 18
    private static let dash: [CGFloat] = [7, 4]

    /// The diagram's root: this Mac, with the buses as children.
    private struct Item {
        enum Kind {
            case mac
            case bus(number: Int)
            case node
        }

        let id: UInt64
        let kind: Kind
        let node: USBNode?
        let children: [Item]
        /// For tunneled PCIe devices: the protocol of the device they sit in.
        var tunnel: ThunderboltGeneration? = nil
    }

    private var root: Item {
        let ports = snapshot.thunderboltPorts.map { Self.item($0) }
        let buses = snapshot.controllers.enumerated().map { index, controller in
            Item(id: controller.id, kind: .bus(number: index + 1), node: controller, children: controller.children.map { Self.item($0) })
        }
        return Item(id: .max, kind: .mac, node: nil, children: ports + buses)
    }

    private static func item(_ node: USBNode, tunnel: ThunderboltGeneration? = nil) -> Item {
        let inner = node.thunderboltGeneration ?? tunnel
        return Item(id: node.id, kind: .node, node: node, children: node.children.map { item($0, tunnel: inner) }, tunnel: tunnel)
    }

    private static func flatten(_ item: Item) -> [Item] {
        [item] + item.children.flatMap(flatten)
    }

    var body: some View {
        let root = root
        let layout = TreeLayout(roots: [root], id: \.id, children: \.children)
        let items = Self.flatten(root)
        let size = CGSize(
            width: CGFloat(layout.columnCount) * (Self.cardSize.width + Self.columnGap) - Self.columnGap,
            height: CGFloat(layout.rowCount) * (Self.cardSize.height + Self.rowGap) - Self.rowGap
        )
        func center(_ id: UInt64) -> CGPoint {
            guard let position = layout.positions[id] else { return .zero }
            return CGPoint(
                x: CGFloat(position.column) * (Self.cardSize.width + Self.columnGap) + Self.cardSize.width / 2,
                y: CGFloat(position.row) * (Self.cardSize.height + Self.rowGap) + Self.cardSize.height / 2
            )
        }

        return ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                for parent in items {
                    let start = center(parent.id)
                    for child in parent.children {
                        let end = center(child.id)
                        let from = CGPoint(x: start.x + Self.cardSize.width / 2, y: start.y)
                        let to = CGPoint(x: end.x - Self.cardSize.width / 2, y: end.y)
                        let middle = (from.x + to.x) / 2
                        var path = Path()
                        path.move(to: from)
                        path.addCurve(to: to, control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: to.y))
                        let speed = child.node?.speed
                        context.stroke(path, with: .color((speed?.color ?? .secondary).opacity(0.75)),
                                       style: StrokeStyle(lineWidth: speed.map(Self.lineWidth) ?? 1.5,
                                                          lineCap: speed?.linkStyle.isDashed == true ? .butt : .round,
                                                          dash: speed?.linkStyle.isDashed == true ? Self.dash : []))
                    }
                }
            }
            .frame(width: size.width, height: size.height)

            // Speed labels sit on the last stretch of each link, just before the device card.
            ForEach(items.filter { $0.node?.speed != nil && $0.node?.kind != .controller }, id: \.id) { item in
                if let speed = item.node?.speed {
                    SpeedBadge(speed: speed)
                        .position(x: center(item.id).x - Self.cardSize.width / 2 - Self.columnGap / 2 + 4, y: center(item.id).y)
                }
            }

            ForEach(items, id: \.id) { item in
                card(for: item)
                    .frame(width: Self.cardSize.width, height: Self.cardSize.height)
                    .position(center(item.id))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("USB device tree"))
    }

    /// 1.5 pt for USB 1 up to 5 pt for 120 Gbit/s, on a logarithmic scale.
    private static func lineWidth(_ speed: USBSpeed) -> CGFloat {
        let minimum = 1.5, maximum = 5.0
        let lowest = log10(Double(USBSpeed.low.bitsPerSecond)), highest = log10(Double(USBSpeed.usb4Gbps120.bitsPerSecond))
        let fraction = (log10(Double(speed.bitsPerSecond)) - lowest) / (highest - lowest)
        return minimum + (maximum - minimum) * min(max(fraction, 0), 1)
    }

    @ViewBuilder
    private func card(for item: Item) -> some View {
        switch item.kind {
        case .mac:
            NodeCard(
                systemImage: "laptopcomputer",
                title: String(localized: "This Mac"),
                subtitle: snapshot.devicesDescription,
                trailing: nil,
                emphasis: true
            )
        case .bus(let number):
            let controller = item.node
            NodeCard(
                systemImage: "point.3.filled.connected.trianglepath.dotted",
                title: String(localized: "Bus \(number)"),
                subtitle: [controller?.name, controller.map { USBSnapshot.devicesDescription(count: $0.deviceCount) }]
                    .compactMap { $0 }.joined(separator: " · "),
                trailing: controller?.totalAllocatedMilliamps.map { _ in controller?.totalPowerText ?? "" },
                emphasis: false
            )
        case .node:
            if let node = item.node {
                NodeCard(
                    systemImage: node.systemImage,
                    title: node.cardTitle,
                    subtitle: node.cardSubtitle(tunnel: item.tunnel),
                    trailing: node.allocatedWatts.map(Format.watts),
                    emphasis: false
                )
                .help(Text(verbatim: node.helpText))
            }
        }
    }
}

/// One box of the diagram.
private struct NodeCard: View {
    let systemImage: String
    let title: String
    let subtitle: String
    /// Power, top right.
    let trailing: String?
    let emphasis: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(emphasis ? Color.accentColor : .secondary)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: title)
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 4)
                    if let trailing {
                        Text(verbatim: trailing)
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(.readablePower)
                    }
                }
                Text(verbatim: subtitle)
                    .font(.caption)
                    .foregroundStyle(.readableSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.background, in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(emphasis ? AnyShapeStyle(Color.accentColor.opacity(0.6)) : AnyShapeStyle(SeparatorShapeStyle())))
        .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
        .accessibilityElement(children: .combine)
    }
}

/// Link speed on a connector, in the generation's colour.
private struct SpeedBadge: View {
    let speed: USBSpeed

    var body: some View {
        Text(verbatim: Format.bitRate(Double(speed.bitsPerSecond)))
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.background, in: .capsule)
            .overlay(Capsule().strokeBorder(speed.color.opacity(0.7),
                                            style: StrokeStyle(lineWidth: 1, dash: speed.linkStyle.isDashed ? [4, 2] : [])))
            // Text in the label colour: the hues alone are too faint to read.
            .foregroundStyle(.primary)
            .fixedSize()
            .help(Text(verbatim: speed.name))
            .accessibilityLabel(Text(verbatim: speed.name))
    }
}

/// The legend's piece of a link, drawn like the link itself (dashed or solid).
private struct LinkSwatch: View {
    let speed: USBSpeed

    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 2))
            path.addLine(to: CGPoint(x: 26, y: 2))
        }
        .stroke(speed.color, style: StrokeStyle(lineWidth: 4, dash: speed.linkStyle.isDashed ? [7, 4] : []))
        .frame(width: 26, height: 4)
    }
}

private struct SpeedLegend: View {
    private static let entries: [USBSpeed] = [.full, .high, .superSpeed, .superSpeedPlus, .superSpeedPlusBy2, .usb4Gbps40]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), alignment: .leading)], alignment: .leading, spacing: 6) {
            ForEach(Self.entries, id: \.self) { speed in
                HStack(spacing: 5) {
                    LinkSwatch(speed: speed)
                    Text(verbatim: speed == .usb4Gbps40 ? "\(speed.name) · 20–120 Gbit/s" : "\(speed.name) · \(Format.bitRate(Double(speed.bitsPerSecond)))")
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.readableSecondary)
        .accessibilityElement(children: .combine)
    }
}

extension USBSpeed {
    /// The protocol name, or the rate for USB4 / Thunderbolt links.
    @MainActor
    var summaryName: String {
        rawValue >= USBSpeed.usb4Gbps20.rawValue ? Format.bitRate(Double(bitsPerSecond)) : name
    }

    /// USB 1 grey, USB 2 blue, USB 3 Gen 1 teal, Gen 2 and faster green (×2 dashed), USB4 / Thunderbolt purple.
    var color: Color {
        switch linkStyle.hue {
        case .gray: .gray
        case .blue: .blue
        case .teal: .teal
        case .green: .green
        case .purple: .purple
        }
    }
}

@MainActor
extension USBNode {
    var systemImage: String {
        switch kind {
        case .port: "bolt.horizontal"
        case .thunderboltDevice: "externaldrive.connected.to.line.below"
        case .pcieDevice: isNVMe ? "internaldrive" : "memorychip"
        case .hub: "rectangle.connected.to.line.below"
        case .controller, .device: "cable.connector.horizontal"
        }
    }

    var cardTitle: String {
        guard let receptacle else { return name }
        return String(localized: "USB4 Port \(receptacle)")
    }

    /// "Apple Inc. · 05ac:12a8" (and "Hub"), "ASMedia · USB4", "NVMe over USB4 · disk6".
    func cardSubtitle(tunnel: ThunderboltGeneration?) -> String {
        switch kind {
        case .port:
            let maximum = maximumSpeed.map { String(localized: "up to \(Format.bitRate(Double($0.bitsPerSecond)))") }
            let empty = children.isEmpty ? String(localized: "Empty") : nil
            return [empty, maximum].compactMap { $0 }.joined(separator: " · ")
        case .thunderboltDevice:
            return [vendor, thunderboltGeneration?.label].compactMap { $0 }.joined(separator: " · ")
        case .pcieDevice:
            let bus = tunnel?.label ?? "USB4 / Thunderbolt"
            let what = isNVMe ? String(localized: "NVMe over \(bus)") : String(localized: "PCIe over \(bus)")
            return [what, bsdName].compactMap { $0 }.joined(separator: " · ")
        case .controller, .hub, .device:
            break
        }
        var parts: [String] = []
        if kind == .hub { parts.append(String(localized: "Hub")) }
        if let vendor { parts.append(vendor) }
        if let vendorID, let productID {
            parts.append(String(format: "%04x:%04x", vendorID, productID))
        }
        return parts.isEmpty ? AppState.placeholder : parts.joined(separator: " · ")
    }

    /// "500 mA · 2.5 W".
    var allocatedPowerText: String {
        guard let milliamps = allocatedMilliamps, let watts = allocatedWatts else { return AppState.placeholder }
        return "\(milliamps) mA · \(Format.watts(watts))"
    }

    var totalPowerText: String {
        guard let total = totalAllocatedMilliamps else { return AppState.placeholder }
        return Format.watts(Double(total) / 1_000 * Self.busVoltage)
    }

    /// Tooltip: speed, allocation and port limit spelled out.
    var helpText: String {
        var lines = [cardTitle]
        if let pcieGeneration, let pcieLanes { lines.append(String(localized: "PCIe \(pcieGeneration).0 ×\(pcieLanes)")) }
        if let speed { lines.append(String(localized: "Link: \(speed.name) (\(Format.bitRate(Double(speed.bitsPerSecond))))")) }
        if allocatedMilliamps != nil { lines.append(String(localized: "Allocated bus power: \(allocatedPowerText)")) }
        if let limit = portCurrentLimitMilliamps { lines.append(String(localized: "Port limit: \(limit) mA")) }
        return lines.joined(separator: "\n")
    }
}

extension ThunderboltGeneration {
    var label: String {
        switch self {
        case .thunderbolt3: "Thunderbolt 3"
        case .usb4: "USB4"
        }
    }
}
