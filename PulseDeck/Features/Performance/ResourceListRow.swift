import PulseDeckCore
import SwiftUI

/// One row of the Performance list: icon, name, compact live preview and a sparkline of the
/// last 60 seconds (SPEC §10). Disks and network interfaces each have their own row; those rows
/// offer "Hide in Sidebar" (restore in Settings → Sidebar).
struct PerformanceItemRow: View {
    @Environment(AppState.self) private var appState
    let item: PerformanceItem

    var body: some View {
        HStack(spacing: 8) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    // Device names wrap instead of losing their middle in a narrow sidebar.
                    Text(verbatim: title)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    ViewThatFits(in: .horizontal) {
                        MetricStateText(state: preview)
                        MetricStateText(state: shortPreview)
                    }
                    .font(.caption)
                    .lineLimit(1)
                    // Long rates shrink a little before they lose their end.
                    .minimumScaleFactor(0.85)
                }
            } icon: {
                Image(systemName: systemImage)
            }
            Spacer(minLength: 4)
            ResourceSparkline(item: item)
                .frame(width: 56, height: 26)
        }
        .accessibilityElement(children: .combine)
        .contextMenu {
            if isDevice {
                Button("Hide in Sidebar") {
                    appState.hide(item)
                }
            }
        }
    }

    private var isDevice: Bool {
        switch item {
        case .category: false
        case .disk, .networkInterface: true
        }
    }

    private var disk: DiskSnapshot? {
        guard case .disk(let id) = item else { return nil }
        return appState.latestSnapshot?.disks.value?.first { $0.id == id }
    }

    private var interface: NetworkInterfaceSnapshot? {
        guard case .networkInterface(let id) = item else { return nil }
        return appState.latestSnapshot?.network.value?.interfaces.first { $0.id == id }
    }

    private var title: String {
        switch item {
        case .category(let category): String(localized: category.title)
        case .disk(let id): disk?.name ?? id
        case .networkInterface(let id): interface?.title ?? id
        }
    }

    private var systemImage: String {
        switch item {
        case .category(let category): category.systemImage
        case .disk: disk?.connection.systemImage ?? ResourceCategory.disks.systemImage
        case .networkInterface: interface?.kind.systemImage ?? ResourceCategory.network.systemImage
        }
    }

    /// The preview without the device identifier, for a sidebar too narrow for both.
    private var shortPreview: MetricState<String>? {
        let prefix: String
        switch item {
        case .category: return preview
        case .disk(let id), .networkInterface(let id): prefix = "\(id) · "
        }
        return preview?.map { $0.hasPrefix(prefix) ? String($0.dropFirst(prefix.count)) : $0 }
    }

    /// "disk0 · R 1.2 MB/s · W 0 kB/s", "en0 · ↓ 12 kB/s ↑ 3 kB/s".
    private var preview: MetricState<String>? {
        switch item {
        case .category(.thermals):
            // Read only while the Thermals page is open; show the last known values.
            return .available(appState.latestThermals?.summary ?? String(localized: "Temperatures and fans"))
        case .category(let category):
            return appState.latestSnapshot?.preview(for: category)
        case .disk(let id):
            guard let disk else { return .unavailable(.sourceRemoved) }
            return disk.readBytesPerSecond.flatMap { read in
                disk.writeBytesPerSecond.map { written in
                    String(localized: "\(id) · R \(Format.rate(read)) · W \(Format.rate(written))")
                }
            }
        case .networkInterface(let id):
            guard let interface else { return .unavailable(.sourceRemoved) }
            return interface.receivedBytesPerSecond.flatMap { received in
                interface.sentBytesPerSecond.map { sent in "\(id) · ↓ \(Format.rate(received)) ↑ \(Format.rate(sent))" }
            }
        }
    }
}
